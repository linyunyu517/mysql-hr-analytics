"""命令行入口：init / etl / analysis / perf / quality / report / all。"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

import pandas as pd

from . import report as report_mod
from . import viz
from .analysis import run_analysis
from .config_util import OUTPUT_DIR, RESULT_DIR, ensure_dirs, load_db_config
from .db import Database, ensure_database
from .etl import run_etl
from .perf import run_perf
from .quality import run_quality


def _log(msg: str) -> None:
    print(msg)


def cmd_init(config: str | None) -> None:
    cfg = load_db_config(config)
    ensure_database(cfg)
    _log(f"数据库 {cfg.database} 就绪（{cfg.host}:{cfg.port}）")
    _log("下一步：把 test_db 的 dump 导入 ODS（见 docs/05-复现指南.md）")


def cmd_etl(config: str | None) -> None:
    df = run_etl(config, logger=_log)
    failed = df[df["状态"] != "ok"]
    _log(f"\nETL 完成：{len(df)} 个步骤，失败 {len(failed)} 个")
    if not failed.empty:
        _log(failed.to_string(index=False))


def cmd_analysis(config: str | None) -> list:
    return run_analysis(config, logger=_log)


def cmd_perf(config: str | None) -> pd.DataFrame:
    return run_perf(config, logger=_log)


def cmd_quality(config: str | None) -> list:
    return run_quality(config, logger=_log)


def _load_result(name: str) -> pd.DataFrame:
    p = RESULT_DIR / name
    return pd.read_csv(p, encoding="utf-8-sig") if p.exists() else pd.DataFrame()


def cmd_report(config: str | None) -> None:
    cfg = load_db_config(config)
    db = Database(cfg)
    viz.setup_style()
    fig_dir = OUTPUT_DIR / "figures"
    try:
        stats = pd.DataFrame(db.table_stats()).sort_values("行数", ascending=False)
        kpi = pd.DataFrame(db.query(
            "SELECT metric_code, metric_name, metric_value, unit, definition FROM ads_kpi ORDER BY metric_code"),
            columns=["metric_code", "metric_name", "metric_value", "unit", "definition"])
        dept = pd.DataFrame(db.query(
            "SELECT dept_name, headcount, avg_salary FROM ads_dept_snapshot ORDER BY avg_salary DESC"),
            columns=["dept_name", "headcount", "avg_salary"])
        trend = pd.DataFrame(db.query(
            "SELECT year_no, hires, cumulative_hires FROM ads_hire_trend ORDER BY year_no"),
            columns=["year_no", "hires", "cumulative_hires"])
        salaries = pd.DataFrame(db.query(
            "SELECT salary FROM dwd_employee WHERE salary IS NOT NULL AND is_active = 1"),
            columns=["salary"])
    finally:
        db.close()

    manifest = _load_result("analysis_manifest.csv")
    analyses = []
    for p in sorted(RESULT_DIR.glob("*.csv")):
        if p.stem in ("analysis_manifest", "perf_benchmark", "quality_checks", "etl_steps"):
            continue
        df = pd.read_csv(p, encoding="utf-8-sig")
        title, desc, elapsed = p.stem, "", 0.0
        if not manifest.empty:
            row = manifest[manifest["文件"] == p.stem + ".sql"]
            if not row.empty:
                title = str(row.iloc[0]["标题"])
                desc = str(row.iloc[0]["说明"]) if "说明" in row.columns else ""
                elapsed = float(row.iloc[0]["耗时_ms"])
        analyses.append({"title": title, "desc": desc, "elapsed_ms": elapsed,
                         "rows": len(df), "df": df, "error": ""})

    quality = _load_result("quality_checks.csv")
    perf = _load_result("perf_benchmark.csv")

    figures: dict[str, str] = {}
    if not dept.empty:
        figures["各部门在职人数与人均年薪"] = viz.plot_dept_salary(dept, fig_dir / "01_dept_salary.png")
    if not salaries.empty:
        figures["现任年薪分布（右偏→看中位数）"] = viz.plot_salary_hist(salaries, fig_dir / "02_salary_hist.png")
    if not trend.empty:
        figures["年度招聘与累计人数"] = viz.plot_hire_trend(trend, fig_dir / "03_hire_trend.png")
    if not perf.empty and "优化前_ms" in perf.columns:
        figures["性能优化前后对比"] = viz.plot_perf(perf, fig_dir / "04_perf.png")

    ctx = report_mod.build_context(stats, quality, kpi, analyses, perf, figures)
    paths = report_mod.write_report(ctx)
    _log(f"报告已生成：{paths['html']}")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="hr-analytics", description="MySQL 人力资源数据分析流水线")
    parser.add_argument("command", nargs="?", default="all",
                        choices=["init", "etl", "analysis", "perf", "quality", "report", "all"])
    parser.add_argument("--config", default=None)
    args = parser.parse_args(argv)
    ensure_dirs()

    if args.command == "init":
        cmd_init(args.config)
    elif args.command == "etl":
        cmd_etl(args.config)
    elif args.command == "analysis":
        cmd_analysis(args.config)
    elif args.command == "perf":
        cmd_perf(args.config)
    elif args.command == "quality":
        cmd_quality(args.config)
    elif args.command == "report":
        cmd_report(args.config)
    else:
        cmd_init(args.config)
        cmd_etl(args.config)
        cmd_analysis(args.config)
        cmd_perf(args.config)
        cmd_quality(args.config)
        cmd_report(args.config)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
