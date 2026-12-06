-- ============================================================
-- 视图：把常用口径封装成视图，下游直接查视图，避免各写一遍 join
-- 注意：视图不等于性能优化（MySQL 会把视图展开成子查询），
--   高频且重的聚合应做成物化的 ADS 表。
-- ============================================================

CREATE OR REPLACE VIEW v_employee_current AS
SELECT e.emp_no,
       e.gender,
       e.age_years,
       e.hire_date,
       e.hire_year,
       e.tenure_years,
       e.dept_no,
       e.dept_name,
       e.title,
       e.salary
FROM dwd_employee e
WHERE e.is_active = 1;

CREATE OR REPLACE VIEW v_dept_salary AS
SELECT d.dept_no,
       d.dept_name,
       COUNT(DISTINCT e.emp_no) AS headcount,
       ROUND(AVG(e.salary), 2)  AS avg_salary,
       SUM(e.salary)            AS total_salary
FROM dwd_employee e
JOIN dwd_dept_emp de ON de.emp_no = e.emp_no AND de.is_current = 1
JOIN departments d   ON d.dept_no = de.dept_no
WHERE e.is_active = 1
GROUP BY d.dept_no, d.dept_name;

SELECT 'views_created' AS info, COUNT(*) AS cnt
FROM information_schema.views WHERE table_schema = DATABASE();
