"""项目路径与配置定位：任何脚本都能从任意工作目录找到项目根。"""

from __future__ import annotations

from pathlib import Path

from .db import DBConfig, load_config

PROJECT_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_CONFIG = PROJECT_ROOT / "config" / "db.yaml"
SQL_DIR = PROJECT_ROOT / "sql"
OUTPUT_DIR = PROJECT_ROOT / "outputs"
RESULT_DIR = OUTPUT_DIR / "results"
REPORT_DIR = OUTPUT_DIR / "reports"
DOC_DIR = PROJECT_ROOT / "docs"


def load_db_config(path: str | Path | None = None) -> DBConfig:
    return load_config(path or DEFAULT_CONFIG)


def sql_files(subdir: str) -> list[Path]:
    """按文件名排序返回某个 SQL 目录下的全部 .sql。"""
    d = SQL_DIR / subdir
    return sorted(p for p in d.glob("*.sql"))


def ensure_dirs() -> None:
    for d in (RESULT_DIR, REPORT_DIR, OUTPUT_DIR / "figures"):
        d.mkdir(parents=True, exist_ok=True)
