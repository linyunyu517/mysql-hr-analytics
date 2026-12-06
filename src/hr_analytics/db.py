"""数据库连接与执行封装。

设计要点
--------
* 连接用 PyMySQL，autocommit 显式控制：建表脚本需要 DDL 立即生效
* 所有执行都返回耗时（毫秒），性能结论只认实测数字
* 大结果集用 SSCursor 流式读取，避免 2.8M 行把内存打满
"""

from __future__ import annotations

import time
from contextlib import contextmanager
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Iterable, Sequence

import pymysql
import pymysql.cursors
import yaml


@dataclass
class QueryResult:
    columns: list[str]
    rows: list[tuple]
    elapsed_ms: float
    rowcount: int = 0
    statement: str = ""

    def as_dicts(self) -> list[dict[str, Any]]:
        return [dict(zip(self.columns, r)) for r in self.rows]

    def first(self) -> dict[str, Any] | None:
        return self.as_dicts()[0] if self.rows else None


@dataclass
class DBConfig:
    host: str = "127.0.0.1"
    port: int = 3306
    user: str = "root"
    password: str = ""
    database: str = "hr_analytics"
    charset: str = "utf8mb4"
    runtime: dict[str, Any] = field(default_factory=dict)


def load_config(path: str | Path) -> DBConfig:
    data = yaml.safe_load(Path(path).read_text(encoding="utf-8")) or {}
    return DBConfig(
        host=data.get("host", "127.0.0.1"),
        port=int(data.get("port", 3306)),
        user=data.get("user", "root"),
        password=str(data.get("password", "")),
        database=data.get("database", "hr_analytics"),
        charset=data.get("charset", "utf8mb4"),
        runtime=data.get("runtime", {}) or {},
    )


class Database:
    """薄封装：一条连接 + 计时 + 便捷查询。"""

    def __init__(self, cfg: DBConfig, database: str | None = None):
        self.cfg = cfg
        self.database = database if database is not None else cfg.database
        self._conn: pymysql.connections.Connection | None = None

    # ---- 连接 -------------------------------------------------------
    def connect(self, autocommit: bool = True) -> pymysql.connections.Connection:
        if self._conn is None or not self._conn.open:
            self._conn = pymysql.connect(
                host=self.cfg.host,
                port=self.cfg.port,
                user=self.cfg.user,
                password=self.cfg.password,
                database=self.database or None,
                charset=self.cfg.charset,
                autocommit=autocommit,
                local_infile=True,
                client_flag=pymysql.constants.CLIENT.MULTI_STATEMENTS,
            )
        return self._conn

    def close(self) -> None:
        if self._conn and self._conn.open:
            self._conn.close()
        self._conn = None

    @contextmanager
    def cursor(self, streaming: bool = False):
        conn = self.connect()
        cur = conn.cursor(pymysql.cursors.SSCursor if streaming else pymysql.cursors.Cursor)
        try:
            yield cur
        finally:
            cur.close()

    # ---- 执行 -------------------------------------------------------
    def execute(self, sql: str) -> QueryResult:
        """执行单条语句，返回列/行/耗时（毫秒）。多语句脚本请用 execute_script。"""
        t0 = time.perf_counter()
        with self.cursor() as cur:
            cur.execute(sql)
            elapsed = (time.perf_counter() - t0) * 1000
            if cur.description:
                columns = [d[0] for d in cur.description]
                rows = cur.fetchall()
            else:
                columns, rows = [], []
            return QueryResult(columns=columns, rows=list(rows), elapsed_ms=elapsed,
                               rowcount=cur.rowcount, statement=sql.strip()[:200])

    def execute_script(self, sql_text: str) -> int:
        """执行包含多条语句的脚本（建表/存储过程），返回影响的语句数。"""
        conn = self.connect()
        n = 0
        with conn.cursor() as cur:
            cur.execute(sql_text)
            while True:
                n += 1
                if cur.nextset() is None:
                    break
        return n

    def execute_file(self, path: str | Path) -> int:
        return self.execute_script(Path(path).read_text(encoding="utf-8"))

    def query(self, sql: str, params: Sequence[Any] | None = None) -> list[tuple]:
        """执行查询。params 为 None 时不做 % 参数化（SQL 里可能含 % 字面量，如 '10%+'）。"""
        with self.cursor() as cur:
            if params is None:
                cur.execute(sql)
            else:
                cur.execute(sql, params)
            return list(cur.fetchall())

    def scalar(self, sql: str, params: Sequence[Any] | None = None) -> Any:
        rows = self.query(sql, params)
        return rows[0][0] if rows else None

    def query_with_time(self, sql: str, repeat: int = 1) -> QueryResult:
        """重复执行取中位数耗时（用于性能对比）。"""
        timings: list[float] = []
        result: QueryResult | None = None
        for _ in range(max(1, repeat)):
            result = self.execute(sql)
            timings.append(result.elapsed_ms)
        timings.sort()
        assert result is not None
        result.elapsed_ms = timings[len(timings) // 2]
        return result

    def explain(self, sql: str) -> list[dict[str, Any]]:
        """EXPLAIN 结果 → 结构化，用于报告里对比执行计划。"""
        rows = self.query("EXPLAIN " + sql)
        cols = ["id", "select_type", "table", "partitions", "type", "possible_keys",
                "key", "key_len", "ref", "rows", "filtered", "Extra"]
        return [dict(zip(cols, r)) for r in rows]

    # ---- 元信息 -----------------------------------------------------
    def table_stats(self) -> list[dict[str, Any]]:
        """表规模：容量取 information_schema（估算即可），行数用 COUNT(*) 精确统计。

        为什么行数不用 table_rows：InnoDB 的统计信息是采样估算值，
        样例库里 300,024 行的表会被报成 299,202 行，放进报告会显得不严谨。
        """
        sql = ("SELECT table_name, ROUND(data_length/1024/1024, 1) AS data_mb, "
               "ROUND(index_length/1024/1024, 1) AS index_mb, engine "
               "FROM information_schema.tables WHERE table_schema = DATABASE() "
               "ORDER BY data_length DESC")
        rows = []
        for name, data_mb, index_mb, engine in self.query(sql):
            try:
                exact = int(self.scalar(f"SELECT COUNT(*) FROM {name}") or 0)
            except Exception:  # noqa: BLE001 — 视图等无法计数时降级
                exact = None
            rows.append({"表": name, "行数": exact, "数据_MB": float(data_mb or 0),
                         "索引_MB": float(index_mb or 0), "引擎": engine})
        return rows

    def index_stats(self, table: str) -> list[dict[str, Any]]:
        sql = ("SELECT index_name, GROUP_CONCAT(column_name ORDER BY seq_in_index) AS cols, "
               "non_unique, cardinality FROM information_schema.statistics "
               "WHERE table_schema = DATABASE() AND table_name = %s "
               "GROUP BY index_name, non_unique, cardinality ORDER BY index_name")
        return [dict(zip(["index", "columns", "non_unique", "cardinality"], r))
                for r in self.query(sql, (table,))]


def ensure_database(cfg: DBConfig) -> None:
    """创建目标库（utf8mb4 + 排序规则），不做破坏性操作。"""
    conn = pymysql.connect(host=cfg.host, port=cfg.port, user=cfg.user,
                           password=cfg.password, charset=cfg.charset, autocommit=True)
    try:
        with conn.cursor() as cur:
            cur.execute(
                f"CREATE DATABASE IF NOT EXISTS {cfg.database} "
                "DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci"
            )
    finally:
        conn.close()
