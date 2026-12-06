"""数据库层测试：表结构、数据量、口径一致性。

这些用例需要一个已导入 test_db 数据的本地实例；
没有数据库时整组跳过（conftest 负责 skip），保证 CI 里不会误报。
"""

import pytest

EXPECTED_ROWS = {
    "employees": 300_024,
    "salaries": 2_844_047,
    "dept_emp": 331_603,
    "titles": 443_308,
    "departments": 9,
    "dept_manager": 24,
}


@pytest.mark.parametrize("table,expected", EXPECTED_ROWS.items())
def test_ods_row_counts(db, table, expected):
    assert db.scalar(f"SELECT COUNT(*) FROM {table}") == expected


def test_snapshot_date_is_latest_fact_date(db):
    snap = db.scalar("SELECT snapshot_date FROM dim_snapshot")
    max_from = db.scalar("SELECT MAX(from_date) FROM salaries")
    assert snap == max_from


def test_dwd_employee_matches_ods(db):
    assert db.scalar("SELECT COUNT(*) FROM dwd_employee") == db.scalar("SELECT COUNT(*) FROM employees")


def test_current_salary_unique(db):
    dup = db.scalar("SELECT COUNT(*) FROM (SELECT emp_no FROM dwd_salary WHERE is_current = 1 "
                    "GROUP BY emp_no HAVING COUNT(*) > 1) t")
    assert dup == 0


def test_ads_matches_live_aggregation(db):
    diff = db.scalar("""
        SELECT COUNT(*) FROM ads_dept_snapshot a
        JOIN (SELECT de.dept_no, COUNT(DISTINCT e.emp_no) hc
              FROM dwd_employee e
              JOIN dwd_dept_emp de ON de.emp_no = e.emp_no AND de.is_current = 1
              WHERE e.is_active = 1 GROUP BY de.dept_no) l ON l.dept_no = a.dept_no
        WHERE a.headcount <> l.hc""")
    assert diff == 0


def test_indexes_exist(db):
    names = {row[0] for row in db.query(
        "SELECT DISTINCT index_name FROM information_schema.statistics "
        "WHERE table_schema = DATABASE() AND table_name IN ('dwd_salary', 'dwd_dept_emp')")}
    assert {"idx_salary", "idx_year"} <= names
