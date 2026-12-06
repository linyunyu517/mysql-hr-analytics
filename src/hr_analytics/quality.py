"""数据质量断言：把"口径正确"写成可执行的测试。

约定
----
* -- @expect_empty: true   文件返回 0 行 = 通过（查违规）
* -- @expect_empty: false  文件返回的每一行都要 passed = 1（对账）
"""

from __future__ import annotations

import re
from dataclasses import dataclass
from pathlib import Path

import pandas as pd

from .config_util import RESULT_DIR, ensure_dirs, load_db_config, sql_files
from .db import Database

EXPECT_RE = re.compile(r"^--\s*@expect_empty\s*:\s*(true|false)", re.MULTILINE)
TITLE_RE = re.compile(r"^--\s*@title\s*:\s*(.+)$", re.MULTILINE)


@dataclass
class CheckResult:
    file: str
    title: str
    passed: bool
    detail: str

    def to_dict(self) -> dict:
        return {"检查项": self.title, "文件": self.file,
                "结果": "PASS" if self.passed else "FAIL", "说明": self.detail}


def run_quality(config_path: str | Path | None = None, logger=print) -> list[CheckResult]:
    cfg = load_db_config(config_path)
    db = Database(cfg)
    ensure_dirs()
    results: list[CheckResult] = []
    try:
        for path in sql_files("70_test"):
            text = path.read_text(encoding="utf-8")
            expect_empty = bool(EXPECT_RE.search(text)) and EXPECT_RE.search(text).group(1) == "true"
            title = TITLE_RE.search(text).group(1).strip() if TITLE_RE.search(text) else path.stem
            sql = "\n".join(ln for ln in text.splitlines() if not ln.strip().startswith("--")).strip().rstrip(";")
            try:
                res = db.execute(sql)
                rows = res.as_dicts()
                if expect_empty:
                    ok = len(rows) == 0
                    detail = "无违规记录" if ok else f"发现 {len(rows)} 条违规"
                else:
                    ok = bool(rows) and all(str(r.get("passed")).lower() in ("1", "true") for r in rows)
                    bad = [r.get("check_item") for r in rows if str(r.get("passed")).lower() not in ("1", "true")]
                    detail = "全部对账通过" if ok else f"不通过：{bad}"
            except Exception as exc:  # noqa: BLE001
                ok, detail = False, str(exc)[:200]
            results.append(CheckResult(path.name, title, ok, detail))
            logger(f"[{'PASS' if ok else 'FAIL'}] {path.name} | {title} | {detail}")
        pd.DataFrame([r.to_dict() for r in results]).to_csv(
            RESULT_DIR / "quality_checks.csv", index=False, encoding="utf-8-sig")
    finally:
        db.close()
    return results
