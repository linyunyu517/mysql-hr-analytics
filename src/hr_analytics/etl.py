"""ETL：按顺序执行建模 SQL（DWD → DWS → ADS → 例程）。

设计要点
--------
* 每个文件是幂等的（DROP + CREATE 或 CREATE OR REPLACE），可以反复执行
* 逐文件计时，最终汇总成"构建耗时表"，进报告
* 中间结果（SELECT 出来的校验行）落盘到 outputs/results/etl/，便于事后对账
"""

from __future__ import annotations

import time
from dataclasses import dataclass, field
from pathlib import Path

import pandas as pd

from .config_util import RESULT_DIR, ensure_dirs, load_db_config, sql_files
from .db import Database

LAYERS = [
    ("00_init", "ODS 维度与体检"),
    ("10_dwd", "DWD 明细层"),
    ("20_dws", "DWS 主题层"),
    ("30_ads", "ADS 应用层"),
    ("60_routines", "视图 / 函数 / 存储过程"),
]


@dataclass
class StepResult:
    layer: str
    file: str
    seconds: float
    status: str = "ok"
    message: str = ""
    rows: list[dict] = field(default_factory=list)

    def to_dict(self) -> dict:
        return {"层": self.layer, "文件": self.file,
                "耗时_s": round(self.seconds, 2), "状态": self.status, "备注": self.message}


class ETLRunner:
    def __init__(self, db: Database, logger=print):
        self.db = db
        self.log = logger
        self.steps: list[StepResult] = []

    def run_file(self, layer: str, path: Path) -> StepResult:
        sql = path.read_text(encoding="utf-8")
        t0 = time.perf_counter()
        step = StepResult(layer=layer, file=path.name, seconds=0.0)
        try:
            self.db.execute_script(sql)
            step.seconds = time.perf_counter() - t0
            # 把文件里最后一条 SELECT 的结果留存（对账用）
            try:
                res = self.db.execute(self._last_select(sql))
                if res.columns:
                    step.rows = res.as_dicts()[:50]
                    step.message = f"返回 {len(res.rows)} 行"
            except Exception:
                pass
        except Exception as exc:  # noqa: BLE001
            step.seconds = time.perf_counter() - t0
            step.status = "failed"
            step.message = str(exc)[:200]
        self.steps.append(step)
        self.log(f"[{step.status}] {layer}/{path.name}  {step.seconds:.2f}s  {step.message}")
        return step

    @staticmethod
    def _last_select(sql: str) -> str:
        """取出文件里最后一条 SELECT 语句（用于回读校验结果）。"""
        cache: list[str] = []
        for stmt in [s.strip() for s in sql.split(";") if s.strip()]:
            if stmt.upper().startswith("SELECT"):
                cache.append(stmt)
        return cache[-1] if cache else "SELECT 1 AS ok"

    def run_layer(self, subdir: str, title: str) -> list[StepResult]:
        self.log("")
        self.log(f"=== {title} ({subdir}) ===")
        out = []
        for path in sql_files(subdir):
            out.append(self.run_file(subdir, path))
        return out

    def run_all(self, layers: list[tuple[str, str]] | None = None) -> pd.DataFrame:
        ensure_dirs()
        for subdir, title in (layers or LAYERS):
            self.run_layer(subdir, title)
        df = pd.DataFrame([s.to_dict() for s in self.steps])
        out_dir = RESULT_DIR / "etl"
        out_dir.mkdir(parents=True, exist_ok=True)
        df.to_csv(out_dir / "etl_steps.csv", index=False, encoding="utf-8-sig")
        return df


def run_etl(config_path: str | Path | None = None, logger=print) -> pd.DataFrame:
    cfg = load_db_config(config_path)
    db = Database(cfg)
    try:
        return ETLRunner(db, logger=logger).run_all()
    finally:
        db.close()
