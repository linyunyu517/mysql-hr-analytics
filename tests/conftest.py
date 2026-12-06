import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "src"))

from hr_analytics.config_util import load_db_config  # noqa: E402
from hr_analytics.db import Database  # noqa: E402


@pytest.fixture(scope="session")
def cfg():
    return load_db_config()


@pytest.fixture(scope="session")
def db(cfg):
    database = Database(cfg)
    try:
        database.connect()
        database.scalar("SELECT 1")
    except Exception as exc:  # noqa: BLE001
        pytest.skip(f"数据库不可用：{exc}")
    yield database
    database.close()
