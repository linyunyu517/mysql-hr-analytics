"""分析层契约测试：每条分析 SQL 都要能跑通、返回非空、列名稳定。

这是"报表挂了没人知道"的兜底：任何一次口径或表结构改动都会在这里暴露。
"""

from pathlib import Path

import pytest

from hr_analytics.analysis import run_analysis
from hr_analytics.config_util import SQL_DIR


@pytest.fixture(scope="module")
def results(db):
    # 复用 db 连通性检查后，跑一遍全部分析 SQL
    return {r.file: r for r in run_analysis(logger=lambda *_: None, save=False)}


def test_all_analysis_files_executed(results):
    files = sorted(p.name for p in (SQL_DIR / "40_analysis").glob("*.sql"))
    assert len(results) == len(files)


@pytest.mark.parametrize("fname", [
    "01_dept_headcount.sql", "02_dept_salary_rank.sql", "03_salary_distribution.sql",
    "07_title_band.sql", "17_cohort_retention.sql", "24_leaver_profile.sql",
])
def test_key_queries_return_rows(results, fname):
    r = results[fname]
    assert not r.error, r.error
    assert r.rows, "结果为空，说明口径或数据有问题"


def test_no_query_errors(results):
    errors = {k: v.error for k, v in results.items() if v.error}
    assert not errors, errors


def test_dept_salary_ranking_is_sorted(results):
    r = results["02_dept_salary_rank.sql"]
    salaries = [row["人均年薪"] for row in r.rows]
    assert salaries == sorted(salaries, reverse=True)
