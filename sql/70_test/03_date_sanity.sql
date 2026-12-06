-- @expect_empty: true
-- @title: 时间合理性：不允许 to_date < from_date 或未来日期
SELECT 'dwd_salary' AS tbl, emp_no, from_date, to_date
FROM dwd_salary WHERE to_date < from_date
UNION ALL
SELECT 'dwd_dept_emp', emp_no, from_date, to_date
FROM dwd_dept_emp WHERE to_date < from_date
UNION ALL
SELECT 'dwd_title', emp_no, from_date, to_date
FROM dwd_title WHERE to_date < from_date
UNION ALL
SELECT 'future_date', emp_no, from_date, to_date
FROM dwd_salary WHERE from_date > (SELECT snapshot_date FROM dim_snapshot);
