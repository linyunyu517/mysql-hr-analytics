"""报告图表：4 张业务图 + 1 张性能对比图（matplotlib，中文字体自动探测）。"""

from __future__ import annotations

from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
from matplotlib import font_manager

CJK = ("Microsoft YaHei", "SimHei", "Noto Sans CJK SC", "Source Han Sans SC", "WenQuanYi Micro Hei")
PALETTE = ["#2E5EAA", "#4C9F70", "#E4B363", "#C1554B", "#7B6D8D"]


def setup_style() -> str:
    installed = {f.name for f in font_manager.fontManager.ttflist}
    chosen = next((n for n in CJK if n in installed), None)
    if chosen:
        plt.rcParams["font.sans-serif"] = [chosen, "DejaVu Sans"]
    plt.rcParams.update({"axes.unicode_minus": False, "axes.titlesize": 12, "axes.titleweight": "bold",
                         "axes.grid": True, "grid.alpha": 0.25, "savefig.dpi": 150, "savefig.bbox": "tight"})
    return chosen or "DejaVu Sans"


def _save(fig, path) -> str:
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    fig.tight_layout()
    fig.savefig(path)
    plt.close(fig)
    return str(path)


def plot_dept_salary(df: pd.DataFrame, path) -> str:
    fig, ax = plt.subplots(figsize=(9, 4.6))
    d = df.sort_values("avg_salary")
    ax.barh(d["dept_name"], d["avg_salary"], color=PALETTE[0], alpha=0.88)
    for i, (v, hc) in enumerate(zip(d["avg_salary"], d["headcount"])):
        ax.text(v, i, f" {v:,.0f} ({hc}人)", va="center", fontsize=8.5)
    ax.set_xlabel("人均年薪（美元）")
    ax.set_title("部门人均年薪：销售与研发显著高于财务/人力")
    return _save(fig, path)


def plot_salary_hist(df: pd.DataFrame, path) -> str:
    fig, ax = plt.subplots(figsize=(8.5, 4.2))
    ax.hist(df["salary"] / 1000, bins=50, color=PALETTE[2], alpha=0.9)
    ax.axvline(df["salary"].mean() / 1000, color=PALETTE[3], ls="--", label=f"均值 {df['salary'].mean()/1000:,.1f}k")
    ax.axvline(df["salary"].median() / 1000, color=PALETTE[1], ls="--", label=f"中位 {df['salary'].median()/1000:,.1f}k")
    ax.set_xlabel("年薪（千美元）"); ax.set_ylabel("人数")
    ax.set_title("现任年薪分布：右偏，均值高于中位数"); ax.legend(fontsize=8)
    return _save(fig, path)


def plot_hire_trend(df: pd.DataFrame, path) -> str:
    fig, ax1 = plt.subplots(figsize=(9, 4.2))
    ax1.bar(df["year_no"], df["hires"], color=PALETTE[0], alpha=0.6, label="招聘人数")
    ax1.set_xlabel("年份"); ax1.set_ylabel("招聘人数")
    ax2 = ax1.twinx()
    ax2.plot(df["year_no"], df["cumulative_hires"], color=PALETTE[3], marker="o", ms=3, lw=1.6, label="累计")
    ax2.set_ylabel("累计招聘"); ax2.grid(False)
    ax1.set_title("年度招聘与累计人数：1985-1986 建库期后趋于平稳")
    lines = ax1.get_legend_handles_labels()[0] + ax2.get_legend_handles_labels()[0]
    labels = ax1.get_legend_handles_labels()[1] + ax2.get_legend_handles_labels()[1]
    ax1.legend(lines, labels, loc="upper right", fontsize=8)
    return _save(fig, path)


def plot_perf(df: pd.DataFrame, path) -> str:
    d = df[df.get("状态") == "ok"] if "状态" in df.columns else df
    if d.empty:
        fig, ax = plt.subplots(figsize=(6, 3)); ax.text(0.5, 0.5, "no data"); return _save(fig, path)
    fig, ax = plt.subplots(figsize=(9.5, 4.4))
    y = np.arange(len(d))
    ax.barh(y - 0.2, d["优化前_ms"], height=0.38, color=PALETTE[3], alpha=0.85, label="优化前")
    ax.barh(y + 0.2, d["优化后_ms"], height=0.38, color=PALETTE[1], alpha=0.9, label="优化后")
    ax.set_yticks(y); ax.set_yticklabels(d["场景"], fontsize=9)
    ax.set_xscale("log"); ax.set_xlabel("耗时（ms，对数轴）")
    for i, (b, a, s) in enumerate(zip(d["优化前_ms"], d["优化后_ms"], d["提速倍数"])):
        ax.text(b, i - 0.2, f" {b:,.0f}ms", va="center", fontsize=8)
        ax.text(a, i + 0.2, f" {a:,.0f}ms  {s}x", va="center", fontsize=8, color=PALETTE[1])
    ax.set_title("性能优化前后对比（同一数据、同一业务问题）")
    ax.legend(fontsize=8)
    return _save(fig, path)
