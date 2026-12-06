"""性能优化实验：同一业务问题，优化前 vs 优化后的真实耗时对比。

方法论（面试会被追问的部分）
--------------------------
1. 同一份数据、同一个业务问题，只改一处（索引 / 冗余列 / 复合索引 / 分区 / 预聚合）
2. 每个查询预热 1 次（排除首次读盘），再跑 3 次取中位数
3. 同时抓 EXPLAIN，用 type / key / rows / Extra 说明"为什么快"
4. 优化手段以幂等 DDL 固化在 sql/50_optimize 里，可重复验证
"""

from __future__ import annotations

import json
import time
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

import pandas as pd

from .config_util import RESULT_DIR, ensure_dirs, load_db_config
from .db import Database

WARMUP = 1
REPEAT = 3


@dataclass
class Scenario:
    key: str
    title: str
    question: str
    optimization: str
    before_sql: str
    after_sql: str
    prepare_sql: list[str] = field(default_factory=list)
    repeat: int = REPEAT          # 慢查询（>10s）只跑 1 次，避免测试本身变成负担
    warmup: int = WARMUP


SCENARIOS: list[Scenario] = [
    Scenario(
        key="topn",
        title="Top-N 高薪查询",
        question="找出薪资最高的 20 名员工",
        optimization="新增 salary 索引（B-Tree），把全表排序变成反向索引扫描",
        before_sql="SELECT emp_no, salary FROM salaries ORDER BY salary DESC LIMIT 20",
        after_sql="SELECT emp_no, salary FROM dwd_salary ORDER BY salary DESC LIMIT 20",
    ),
    Scenario(
        key="func_column",
        title="按年份筛选取薪",
        question="统计 1997 年生效的薪资记录条数",
        optimization="列被函数包裹导致索引失效 → 在 ETL 中物化 salary_year 并建索引",
        before_sql="SELECT COUNT(*) AS cnt FROM salaries WHERE YEAR(from_date) = 1997",
        after_sql="SELECT COUNT(*) AS cnt FROM dwd_salary WHERE salary_year = 1997",
    ),
    Scenario(
        key="salary_range",
        title="薪资区间筛选（低选择性过滤）",
        question="统计年薪在 9-9.1 万之间的员工数",
        optimization="salary 索引把全表扫描（2.84M 行）变成范围扫描（几千行）",
        before_sql="SELECT COUNT(*) AS cnt FROM salaries WHERE salary BETWEEN 90000 AND 91000",
        after_sql="SELECT COUNT(*) AS cnt FROM dwd_salary WHERE salary BETWEEN 90000 AND 91000",
    ),
    Scenario(
        key="partition",
        title="按年份扫描大表",
        question="统计 1997 年全年的薪资总额与人数",
        optimization="RANGE(YEAR(from_date)) 分区 + 分区裁剪，只扫 1/18 的数据",
        before_sql=("SELECT COUNT(*) AS cnt, ROUND(AVG(salary), 0) AS avg_salary FROM salaries "
                    "WHERE from_date >= '1997-01-01' AND from_date < '1998-01-01'"),
        after_sql=("SELECT COUNT(*) AS cnt, ROUND(AVG(salary), 0) AS avg_salary FROM salaries_part "
                   "WHERE from_date >= '1997-01-01' AND from_date < '1998-01-01'"),
    ),
    Scenario(
        key="summary",
        title="部门薪酬排名（实时聚合 vs 预聚合）",
        question="各部门人数与人均薪资排名",
        optimization="把 3 表 join + 聚合的结果固化成 ADS 宽表，查询退化为单表扫描",
        before_sql=("SELECT d.dept_name, COUNT(DISTINCT e.emp_no) AS hc, ROUND(AVG(s.salary), 2) AS avg_salary "
                    "FROM employees e "
                    "JOIN dept_emp de ON de.emp_no = e.emp_no AND de.to_date = '9999-01-01' "
                    "JOIN departments d ON d.dept_no = de.dept_no "
                    "JOIN salaries s ON s.emp_no = e.emp_no AND s.to_date = '9999-01-01' "
                    "GROUP BY d.dept_name ORDER BY avg_salary DESC"),
        after_sql="SELECT dept_name, headcount AS hc, avg_salary FROM ads_dept_snapshot ORDER BY avg_salary DESC",
    ),
    Scenario(
        key="window_materialize",
        title="窗口函数实时计算 vs 物化",
        question="统计每次调薪的涨幅分布（需要对 2.84M 行做 LAG 取上一次薪资）",
        optimization="把 LAG 结果物化成 DWS 表，分析侧退化为简单 GROUP BY",
        before_sql=("SELECT CASE WHEN raise_pct < 0 THEN '降薪' WHEN raise_pct < 0.03 THEN '0-3%' "
                    "WHEN raise_pct < 0.06 THEN '3-6%' WHEN raise_pct < 0.10 THEN '6-10%' ELSE '10%+' END AS bucket, "
                    "COUNT(*) AS cnt FROM (SELECT (salary - prev_salary) / prev_salary AS raise_pct FROM ("
                    "  SELECT salary, LAG(salary) OVER (PARTITION BY emp_no ORDER BY from_date) AS prev_salary "
                    "  FROM dwd_salary) x WHERE prev_salary IS NOT NULL AND prev_salary > 0) y GROUP BY bucket"),
        after_sql=("SELECT CASE WHEN raise_pct < 0 THEN '降薪' WHEN raise_pct < 0.03 THEN '0-3%' "
                   "WHEN raise_pct < 0.06 THEN '3-6%' WHEN raise_pct < 0.10 THEN '6-10%' ELSE '10%+' END AS bucket, "
                   "COUNT(*) AS cnt FROM dws_salary_raise "
                   "WHERE prev_salary IS NOT NULL AND prev_salary > 0 AND raise_pct IS NOT NULL GROUP BY bucket"),
        repeat=1,
        warmup=0,
    ),
    Scenario(
        key="udf",
        title="自定义函数 vs 内联 CASE",
        question="统计处于 L4 薪资档的员工数",
        optimization="UDF 每行调用一次（2.84M 次）→ 内联 CASE WHEN 不产生函数调用开销",
        before_sql="SELECT SUM(fn_salary_level(salary) = 'L4') AS cnt FROM salaries",
        after_sql="SELECT SUM(CASE WHEN salary >= 90000 AND salary < 110000 THEN 1 ELSE 0 END) AS cnt FROM salaries",
    ),
]


def _median_time(db: Database, sql: str, warmup: int = WARMUP, repeat: int = REPEAT) -> tuple[float, int]:
    for _ in range(warmup):
        db.execute(sql)
    times: list[float] = []
    rows = 0
    for _ in range(repeat):
        t0 = time.perf_counter()
        res = db.execute(sql)
        times.append((time.perf_counter() - t0) * 1000)
        rows = len(res.rows)
    times.sort()
    return times[len(times) // 2], rows


def _explain_summary(explain_rows: list[dict[str, Any]]) -> str:
    if not explain_rows:
        return ""
    key = explain_rows[0].get("key") or "NULL"
    typ = explain_rows[0].get("type")
    parts = explain_rows[0].get("partitions")
    extra = explain_rows[0].get("Extra") or ""
    rows = explain_rows[0].get("rows")
    text = f"type={typ}, key={key}, rows≈{rows}"
    if parts:
        text += f", partitions={parts}"
    if "Using filesort" in extra:
        text += ", Using filesort"
    if "Using temporary" in extra:
        text += ", Using temporary"
    return text


def prepare_partition_table(db: Database, logger=print) -> None:
    """分区表只建一次（2.84M 行搬运约 1 分钟），已存在则跳过。"""
    exists = db.scalar(
        "SELECT COUNT(*) FROM information_schema.tables "
        "WHERE table_schema = DATABASE() AND table_name = 'salaries_part'")
    if exists:
        return
    logger("构建分区表 salaries_part（约 1 分钟）...")
    sql = (Path(__file__).resolve().parents[2] / "sql" / "50_optimize" / "04_partition.sql").read_text(encoding="utf-8")
    db.execute_script(sql)


def run_perf(config_path: str | Path | None = None, logger=print, scenarios: list[Scenario] | None = None) -> pd.DataFrame:
    cfg = load_db_config(config_path)
    db = Database(cfg)
    ensure_dirs()
    records: list[dict[str, Any]] = []
    try:
        prepare_partition_table(db, logger=logger)
        for sc in (scenarios or SCENARIOS):
            try:
                before_ms, before_rows = _median_time(db, sc.before_sql, warmup=sc.warmup, repeat=sc.repeat)
                after_ms, after_rows = _median_time(db, sc.after_sql, warmup=sc.warmup, repeat=sc.repeat)
                explain_before = _explain_summary(db.explain(sc.before_sql))
                explain_after = _explain_summary(db.explain(sc.after_sql))
            except Exception as exc:  # noqa: BLE001
                logger(f"[ERR ] {sc.title}: {exc}")
                records.append({"场景": sc.title, "优化手段": sc.optimization, "状态": f"失败: {str(exc)[:120]}"})
                continue
            speedup = before_ms / after_ms if after_ms > 0 else float("inf")
            records.append({
                "场景": sc.title,
                "业务问题": sc.question,
                "优化手段": sc.optimization,
                "优化前_ms": round(before_ms, 2),
                "优化后_ms": round(after_ms, 2),
                "提速倍数": round(speedup, 1),
                "执行计划_优化前": explain_before,
                "执行计划_优化后": explain_after,
                "状态": "ok",
            })
            logger(f"[PERF] {sc.title}: {before_ms:,.2f} ms → {after_ms:,.2f} ms  ({speedup:.1f}x)")
    finally:
        db.close()

    df = pd.DataFrame(records)
    df.to_csv(RESULT_DIR / "perf_benchmark.csv", index=False, encoding="utf-8-sig")
    (RESULT_DIR / "perf_benchmark.json").write_text(
        json.dumps(records, ensure_ascii=False, indent=2), encoding="utf-8")
    return df
