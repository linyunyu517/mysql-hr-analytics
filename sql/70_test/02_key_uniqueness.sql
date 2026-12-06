-- @expect_empty: true
-- @title: 主键唯一性：维度表不能有一人多行
SELECT 'dwd_employee' AS tbl, emp_no, COUNT(*) AS cnt
FROM dwd_employee GROUP BY emp_no HAVING COUNT(*) > 1;
