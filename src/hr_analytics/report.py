"""报告生成：把 ETL / 分析 / 性能 / 质量四类结果合成一份可直接看的 HTML + Markdown。"""

from __future__ import annotations

import json
from datetime import datetime
from pathlib import Path
from typing import Any

import pandas as pd
from tabulate import tabulate

from .config_util import OUTPUT_DIR, REPORT_DIR, RESULT_DIR, ensure_dirs

CSS = """
:root { --ink:#1f2933; --muted:#6b7280; --line:#e5e7eb; --accent:#2e5eaa; --ok:#137333; --bad:#b3261e; }
body { max-width:1120px; margin:32px auto; padding:0 20px; color:var(--ink); line-height:1.7;
       font-family:"Microsoft YaHei","PingFang SC",system-ui,sans-serif; }
h1 { font-size:27px; border-bottom:3px solid var(--accent); padding-bottom:10px; }
h2 { margin-top:36px; font-size:20px; color:var(--accent); }
h3 { margin-top:22px; font-size:16px; }
table { border-collapse:collapse; width:100%; margin:12px 0; font-size:13px; }
th,td { border:1px solid var(--line); padding:5px 8px; text-align:left; vertical-align:top; }
th { background:#f3f6fb; }
tbody tr:nth-child(even) td { background:#fafbfc; }
.kpi { display:flex; flex-wrap:wrap; gap:10px; margin:14px 0; }
.kpi div { flex:1 1 150px; border:1px solid var(--line); border-left:4px solid var(--accent);
           border-radius:6px; padding:10px 12px; background:#fbfcfe; }
.kpi b { display:block; font-size:19px; color:var(--accent); }
.kpi span { color:var(--muted); font-size:12.5px; }
.pass { color:var(--ok); font-weight:600; }
.fail { color:var(--bad); font-weight:600; }
figure { margin:16px 0; } img { width:100%; border:1px solid var(--line); border-radius:6px; }
figcaption { color:var(--muted); font-size:12.5px; text-align:center; margin-top:5px; }
blockquote { border-left:4px solid var(--accent); background:#f7f9fc; margin:12px 0; padding:8px 14px; }
code { background:#eef1f6; padding:1px 5px; border-radius:3px; font-size:12.5px; }
pre { background:#1f2933; color:#e6edf3; padding:14px; border-radius:6px; overflow-x:auto; }
.muted { color:var(--muted); font-size:13px; }
"""


def _table(df: pd.DataFrame, max_rows: int = 20) -> str:
    if df is None or df.empty:
        return "<p class='muted'>（无数据）</p>"
    head = df.head(max_rows).copy()
    for col in head.columns:                      # 金额/行数统一千分位，避免 2844047.0 这种写法
        if pd.api.types.is_float_dtype(head[col]) or pd.api.types.is_integer_dtype(head[col]):
            head[col] = head[col].map(lambda v: f"{v:,.2f}".rstrip("0").rstrip(".") if pd.notna(v) else "")
    return tabulate(head, headers="keys", tablefmt="html", showindex=False, disable_numparse=True)


def _md_table(df: pd.DataFrame, max_rows: int = 20) -> str:
    if df is None or df.empty:
        return "（无数据）"
    return tabulate(df.head(max_rows), headers="keys", tablefmt="github", showindex=False, disable_numparse=True)


def build_context(db_stats: pd.DataFrame, quality: pd.DataFrame, kpi: pd.DataFrame,
                  analyses: list[dict[str, Any]], perf: pd.DataFrame, figures: dict[str, str]) -> dict[str, Any]:
    return {
        "generated_at": datetime.now().strftime("%Y-%m-%d %H:%M"),
        "tables": db_stats,
        "quality": quality,
        "kpi": kpi,
        "analyses": analyses,
        "perf": perf,
        "figures": figures,
    }


def render_html(ctx: dict[str, Any]) -> str:
    kpi = ctx["kpi"]
    quality = ctx["quality"]
    perf = ctx["perf"]
    passed = int((quality["结果"] == "PASS").sum()) if not quality.empty else 0
    total_checks = len(quality)

    kpi_cards = "".join(
        f"<div><b>{row['metric_value']:,.2f}</b><span>{row['metric_name']}"
        + (f"（{row['unit']}）" if pd.notna(row.get('unit')) else "") + "</span></div>"
        for _, row in kpi.iterrows()
    ) if not kpi.empty else ""

    perf_rows = ""
    if not perf.empty and "优化前_ms" in perf.columns:
        ok = perf[perf.get("状态") == "ok"]
        for _, r in ok.iterrows():
            perf_rows += (f"<tr><td>{r['场景']}</td><td>{r['业务问题']}</td><td>{r['优化手段']}</td>"
                          f"<td align='right'>{r['优化前_ms']:,.0f}</td><td align='right'>{r['优化后_ms']:,.0f}</td>"
                          f"<td align='right'><b>{r['提速倍数']}x</b></td></tr>")
        perf_table = ("<table><thead><tr><th>场景</th><th>业务问题</th><th>优化手段</th>"
                      "<th>优化前(ms)</th><th>优化后(ms)</th><th>提速</th></tr></thead><tbody>"
                      + perf_rows + "</tbody></table>")
        plan_table = "<table><thead><tr><th>场景</th><th>优化前执行计划</th><th>优化后执行计划</th></tr></thead><tbody>" + "".join(
            f"<tr><td>{r['场景']}</td><td><code>{r['执行计划_优化前']}</code></td>"
            f"<td><code>{r['执行计划_优化后']}</code></td></tr>"
            for _, r in ok.iterrows()) + "</tbody></table>"
    else:
        perf_table, plan_table = "<p class='muted'>（未运行性能实验）</p>", ""

    analysis_html = ""
    for a in ctx["analyses"]:
        if a.get("error"):
            analysis_html += f"<h3>{a['title']}</h3><p class='fail'>执行失败：{a['error']}</p>"
            continue
        analysis_html += (f"<h3>{a['title']}</h3><p class='muted'>{a['desc']}"
                          f"　｜　耗时 {a['elapsed_ms']:.0f} ms　｜　{a['rows']} 行</p>"
                          + _table(a["df"]))

    figures = ctx["figures"]
    fig_html = "".join(
        f"<figure><img src='figures/{Path(src).name}' alt='{name}'><figcaption>{name}</figcaption></figure>"
        for name, src in figures.items()
    )

    return f"""<!DOCTYPE html>
<html lang="zh-CN"><head><meta charset="utf-8"><title>MySQL 人力资源数据分析报告</title>
<style>{CSS}</style></head><body>
<h1>MySQL 人力资源数据分析（HR Analytics）</h1>
<p class="muted">生成时间：{ctx['generated_at']}　｜　数据源：datacharmer/test_db（employees 样例库，300,024 名员工）</p>

<h2>一、数据库概览</h2>
{_table(ctx['tables'])}

<h2>二、核心指标</h2>
<div class="kpi">{kpi_cards}</div>

<h2>三、数据质量</h2>
<p>断言通过 <span class="{'pass' if passed == total_checks else 'fail'}">{passed}/{total_checks}</span>　
<span class="muted">（把口径写成可执行测试，任何一次 ETL 改动都会立刻暴露问题）</span></p>
{_table(quality)}

<h2>四、分析结果</h2>
{analysis_html}

<h2>五、可视化</h2>
{fig_html}

<h2>六、性能优化实验</h2>
<blockquote>同一份数据、同一个业务问题，只改一处（索引 / 冗余列 / 复合索引 / 分区 / 预聚合 / UDF 内联），
每个查询预热 1 次后跑 3 次取中位数。</blockquote>
{perf_table}
<h3>执行计划对比</h3>
{plan_table}

<h2>七、分层结构</h2>
<pre>
ODS   原始 6 表（300k 员工 / 2.84M 薪资流水 / 331k 任职 / 443k 职位）
 ├─ DWD  dwd_employee / dwd_salary / dwd_dept_emp / dwd_title   （清洗 + 冗余 + 索引）
 ├─ DWS  dws_dept_year / dws_title_band / dws_gender_gap        （主题聚合）
 └─ ADS  ads_kpi / ads_dept_snapshot / ads_hire_trend           （应用指标）
</pre>
<p class="muted">本项目所有 SQL 均为 MySQL 8 语法；本地以 MariaDB 11.4 验证（窗口函数、CTE、分区、窗口聚合行为一致）。</p>
</body></html>"""


def render_markdown(ctx: dict[str, Any]) -> str:
    lines = ["# MySQL 人力资源数据分析（HR Analytics）", "",
             f"> 生成时间：{ctx['generated_at']}　｜　数据源：datacharmer/test_db", "",
             "## 一、数据库概览", "", _md_table(ctx["tables"]), "",
             "## 二、核心指标", "", _md_table(ctx["kpi"]), "",
             "## 三、数据质量", "", _md_table(ctx["quality"]), ""]
    lines += ["## 四、性能优化实验", "", _md_table(ctx["perf"]), ""]
    lines += ["## 五、分析结果", ""]
    for a in ctx["analyses"]:
        lines += [f"### {a['title']}", "", f"> {a['desc']}（耗时 {a['elapsed_ms']:.0f} ms）", ""]
        lines += [_md_table(a["df"], 12), ""]
    return "\n".join(lines)


def write_report(ctx: dict[str, Any]) -> dict[str, str]:
    ensure_dirs()
    html = render_html(ctx)
    md = render_markdown(ctx)
    (OUTPUT_DIR / "report.html").write_text(html, encoding="utf-8")
    (REPORT_DIR / "report.md").write_text(md, encoding="utf-8")
    (OUTPUT_DIR / "report.md").write_text(md, encoding="utf-8")
    return {"html": str(OUTPUT_DIR / "report.html"), "markdown": str(OUTPUT_DIR / "report.md")}
