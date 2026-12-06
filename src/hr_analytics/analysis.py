"""分析层：执行 sql/40_analysis 下的主题查询，导出结果与耗时。

每个分析文件约定：
    -- @title: 中文标题
    -- @desc:  一句话口径说明
    SELECT ...
"""

from __future__ import annotations

import re
import time
from dataclasses import dataclass, field
from pathlib import Path

import pandas as pd

from .config_util import RESULT_DIR, ensure_dirs, load_db_config, sql_files
from .db import Database

META_RE = re.compile(r"^--\s*@(title|desc|chart)\s*:\s*(.+)$", re.MULTILINE)


@dataclass
class AnalysisResult:
    file: str
    title: str
    desc: str
    sql: str
    elapsed_ms: float
    rows: list[dict] = field(default_factory=list)
    columns: list[str] = field(default_factory=list)
    error: str = ""

    @property
    def df(self) -> pd.DataFrame:
        return pd.DataFrame(self.rows, columns=self.columns) if self.rows else pd.DataFrame(columns=self.columns)


def parse_meta(sql_text: str, fallback: str) -> tuple[str, str]:
    meta = dict(META_RE.findall(sql_text))
    return meta.get("title", fallback), meta.get("desc", "")


def strip_comments(sql_text: str) -> str:
    lines = [ln for ln in sql_text.splitlines() if not ln.strip().startswith("--")]
    return "\n".join(lines).strip().rstrip(";")


def run_analysis(config_path: str | Path | None = None, logger=print, save: bool = True) -> list[AnalysisResult]:
    cfg = load_db_config(config_path)
    db = Database(cfg)
    ensure_dirs()
    results: list[AnalysisResult] = []
    try:
        for path in sql_files("40_analysis"):
            text = path.read_text(encoding="utf-8")
            title, desc = parse_meta(text, path.stem)
            sql = strip_comments(text)
            t0 = time.perf_counter()
            try:
                res = db.execute(sql)
                elapsed = (time.perf_counter() - t0) * 1000
                item = AnalysisResult(path.name, title, desc, sql, elapsed, res.as_dicts(), res.columns)
            except Exception as exc:  # noqa: BLE001
                elapsed = (time.perf_counter() - t0) * 1000
                item = AnalysisResult(path.name, title, desc, sql, elapsed, error=str(exc)[:300])
            results.append(item)
            status = "OK " if not item.error else "ERR"
            logger(f"[{status}] {path.name} | {title} | {item.elapsed_ms:.0f} ms | {len(item.rows)} 行"
                   + (f" | {item.error}" if item.error else ""))
            if save and not item.error:
                item.df.to_csv(RESULT_DIR / f"{path.stem}.csv", index=False, encoding="utf-8-sig")
        if save:
            pd.DataFrame([{"文件": r.file, "标题": r.title, "说明": r.desc,
                           "耗时_ms": round(r.elapsed_ms, 1), "行数": len(r.rows),
                           "状态": "ok" if not r.error else "error"}
                          for r in results]).to_csv(RESULT_DIR / "analysis_manifest.csv",
                                                    index=False, encoding="utf-8-sig")
    finally:
        db.close()
    return results
