-- @expect_empty: false
-- @title: 行数对账：DWD 必须与 ODS 完全一致（除显式过滤的脏数据）
-- 说明：本文件返回"实际值 / 期望值 / 是否通过"三列，runner 断言 passed 全为 1
SELECT 'dwd_employee == employees' AS check_item,
       (SELECT COUNT(*) FROM dwd_employee) AS actual,
       (SELECT COUNT(*) FROM employees)    AS expected,
       (SELECT COUNT(*) FROM dwd_employee) = (SELECT COUNT(*) FROM employees) AS passed
UNION ALL
SELECT 'dwd_salary <= salaries',
       (SELECT COUNT(*) FROM dwd_salary),
       (SELECT COUNT(*) FROM salaries),
       (SELECT COUNT(*) FROM dwd_salary) <= (SELECT COUNT(*) FROM salaries)
UNION ALL
SELECT 'dwd_dept_emp == dept_emp',
       (SELECT COUNT(*) FROM dwd_dept_emp),
       (SELECT COUNT(*) FROM dept_emp),
       (SELECT COUNT(*) FROM dwd_dept_emp) = (SELECT COUNT(*) FROM dept_emp)
UNION ALL
SELECT 'dwd_title == titles',
       (SELECT COUNT(*) FROM dwd_title),
       (SELECT COUNT(*) FROM titles),
       (SELECT COUNT(*) FROM dwd_title) = (SELECT COUNT(*) FROM titles);
