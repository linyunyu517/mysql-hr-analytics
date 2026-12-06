-- ============================================================
-- ODS 数据画像：为"为什么需要清洗"提供证据
-- 输出的每一行都会进入报告的《数据质量》章节
-- ============================================================

-- 1) 各表行数
SELECT 'employees' AS tbl, COUNT(*) AS rows_cnt FROM employees
UNION ALL SELECT 'departments', COUNT(*) FROM departments
UNION ALL SELECT 'dept_emp', COUNT(*) FROM dept_emp
UNION ALL SELECT 'dept_manager', COUNT(*) FROM dept_manager
UNION ALL SELECT 'titles', COUNT(*) FROM titles
UNION ALL SELECT 'salaries', COUNT(*) FROM salaries;

-- 2) 主键/唯一约束体检：是否有重复
SELECT 'dup_emp' AS check_item,
       (SELECT COUNT(*) FROM (SELECT emp_no FROM employees GROUP BY emp_no HAVING COUNT(*) > 1) t) AS bad_rows
UNION ALL
SELECT 'dup_salary_key',
       (SELECT COUNT(*) FROM (SELECT emp_no, from_date FROM salaries GROUP BY emp_no, from_date HAVING COUNT(*) > 1) t)
UNION ALL
SELECT 'dup_dept_emp_key',
       (SELECT COUNT(*) FROM (SELECT emp_no, dept_no FROM dept_emp GROUP BY emp_no, dept_no HAVING COUNT(*) > 1) t);

-- 3) 时间倒挂（to_date < from_date 属于脏数据）
SELECT 'salary_date_reverse' AS check_item, COUNT(*) AS bad_rows
FROM salaries WHERE to_date < from_date
UNION ALL
SELECT 'dept_emp_date_reverse', COUNT(*) FROM dept_emp WHERE to_date < from_date
UNION ALL
SELECT 'title_date_reverse', COUNT(*) FROM titles WHERE to_date IS NOT NULL AND to_date < from_date;

-- 4) 孤儿记录（外键缺失）
SELECT 'salary_without_employee' AS check_item, COUNT(*) AS bad_rows
FROM salaries s LEFT JOIN employees e ON e.emp_no = s.emp_no WHERE e.emp_no IS NULL
UNION ALL
SELECT 'dept_emp_without_employee', COUNT(*)
FROM dept_emp d LEFT JOIN employees e ON e.emp_no = d.emp_no WHERE e.emp_no IS NULL;

-- 5) 哨兵值分布：to_date = '9999-01-01' 表示至今在职
SELECT '9999_dept_emp' AS check_item, COUNT(*) AS cnt FROM dept_emp WHERE to_date = '9999-01-01'
UNION ALL
SELECT '9999_salary', COUNT(*) FROM salaries WHERE to_date = '9999-01-01'
UNION ALL
SELECT '9999_title', COUNT(*) FROM titles WHERE to_date = '9999-01-01' OR to_date IS NULL;

-- 6) 薪资异常值
SELECT 'salary_zero_or_negative' AS check_item, COUNT(*) AS cnt FROM salaries WHERE salary <= 0
UNION ALL
SELECT 'salary_over_200k', COUNT(*) FROM salaries WHERE salary > 200000;
