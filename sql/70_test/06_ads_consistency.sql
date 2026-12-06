-- @expect_empty: true
-- @title: ADS 与实时聚合对账（偏差 > 1 元即视为口径漂移）
WITH live AS (
    SELECT de.dept_no, COUNT(DISTINCT e.emp_no) AS hc, AVG(e.salary) AS avg_sal
    FROM dwd_employee e
    JOIN dwd_dept_emp de ON de.emp_no = e.emp_no AND de.is_current = 1
    WHERE e.is_active = 1
    GROUP BY de.dept_no
)
SELECT a.dept_no, a.headcount, l.hc, a.avg_salary, l.avg_sal
FROM ads_dept_snapshot a
JOIN live l ON l.dept_no = a.dept_no
WHERE a.headcount <> l.hc
   OR ABS(a.avg_salary - l.avg_sal) > 1
   OR ABS(a.total_salary - a.headcount * a.avg_salary) > a.headcount * 1;
