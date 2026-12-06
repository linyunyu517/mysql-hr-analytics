"""不依赖数据库的纯函数测试：配置、SQL 元信息解析、报表渲染。"""

from pathlib import Path

import pandas as pd

from hr_analytics.analysis import parse_meta, strip_comments
from hr_analytics.config_util import SQL_DIR, load_db_config
from hr_analytics.report import _md_table, _table


def test_config_loaded():
    cfg = load_db_config()
    assert cfg.host and cfg.port and cfg.database
    assert cfg.runtime.get("repeat", 0) >= 1


def test_analysis_meta_parsing():
    text = "-- @title: 部门薪酬\n-- @desc: 说明文字\nSELECT 1;"
    title, desc = parse_meta(text, "fallback")
    assert title == "部门薪酬"
    assert desc == "说明文字"


def test_strip_comments():
    text = "-- comment\nSELECT 1 AS a;\n"
    assert strip_comments(text) == "SELECT 1 AS a"


def test_all_analysis_files_have_title():
    files = sorted((SQL_DIR / "40_analysis").glob("*.sql"))
    assert len(files) >= 20
    for f in files:
        text = f.read_text(encoding="utf-8")
        title, _ = parse_meta(text, "")
        assert title, f"{f.name} 缺少 @title 元信息"


def test_html_table_rendering():
    df = pd.DataFrame({"部门": ["Sales"], "人数": [37701], "人均": [88852.97]})
    html = _table(df)
    assert "<table>" in html and "Sales" in html
    md = _md_table(df)
    assert "部门" in md and "|" in md


def test_sql_layers_exist():
    for sub in ("00_init", "10_dwd", "20_dws", "30_ads", "40_analysis", "50_optimize", "60_routines", "70_test"):
        assert (SQL_DIR / sub).is_dir(), f"缺少目录 {sub}"
        assert list((SQL_DIR / sub).glob("*.sql")), f"{sub} 为空"
