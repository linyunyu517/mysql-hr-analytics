-- @expect_empty: true
-- @title: 现任记录唯一性：每个员工最多一条当前薪资 / 当前部门
SELECT 'multi_current_salary' AS check_item, emp_no, COUNT(*) AS cnt
FROM dwd_salary WHERE is_current = 1 GROUP BY emp_no HAVING COUNT(*) > 1
UNION ALL
SELECT 'multi_current_dept', emp_no, COUNT(*)
FROM dwd_dept_emp WHERE is_current = 1 GROUP BY emp_no HAVING COUNT(*) > 1;
