-- @expect_empty: true
-- @title: 引用完整性：事实表不能有孤儿记录
SELECT 'salary_without_employee' AS check_item, s.emp_no
FROM dwd_salary s LEFT JOIN dwd_employee e ON e.emp_no = s.emp_no
WHERE e.emp_no IS NULL
UNION ALL
SELECT 'dept_emp_without_dept', de.emp_no
FROM dwd_dept_emp de LEFT JOIN departments d ON d.dept_no = de.dept_no
WHERE d.dept_no IS NULL;
