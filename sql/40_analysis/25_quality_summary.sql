-- @title: 口径自检（DWD 与 ODS 对账）
-- @desc: 每个指标都要能对账，否则"数字好看"就是运气
SELECT 'ODS salaries 行数' AS 检查项, COUNT(*) AS 值 FROM salaries
UNION ALL SELECT 'DWD dwd_salary 行数', COUNT(*) FROM dwd_salary
UNION ALL SELECT '薪资为当前在册的行数', COUNT(*) FROM salaries WHERE to_date = '9999-01-01'
UNION ALL SELECT 'DWD 当前薪资行数', COUNT(*) FROM dwd_salary WHERE is_current = 1
UNION ALL SELECT 'ODS employees 行数', COUNT(*) FROM employees
UNION ALL SELECT 'DWD dwd_employee 行数', COUNT(*) FROM dwd_employee
UNION ALL SELECT 'DWD 在职人数', SUM(is_active) FROM dwd_employee
UNION ALL SELECT '缺薪资的在职员工', COUNT(*) FROM dwd_employee WHERE is_active = 1 AND salary IS NULL;
