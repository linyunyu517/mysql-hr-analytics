-- @title: 薪酬倒挂清单（入职即高于部门中位数）
-- @desc: 用部门中位数做基准，找出"新人比一半老人还贵"的个体，供 HR 复盘定薪策略
WITH dept_med AS (
    SELECT dept_no, AVG(salary) AS med_salary
    FROM (
        SELECT de.dept_no, s.salary,
               PERCENT_RANK() OVER (PARTITION BY de.dept_no ORDER BY s.salary) AS pct
        FROM dwd_employee e
        JOIN dwd_dept_emp de ON de.emp_no = e.emp_no AND de.is_current = 1
        JOIN dwd_salary s    ON s.emp_no = e.emp_no AND s.is_current = 1
        WHERE e.is_active = 1
    ) x
    WHERE pct BETWEEN 0.49 AND 0.51
    GROUP BY dept_no
)
SELECT e.emp_no AS 员工编号,
       e.dept_name AS 部门,
       e.title AS 职位,
       e.tenure_years AS 司龄,
       e.salary AS 年薪,
       ROUND(dm.med_salary, 0) AS 部门中位,
       ROUND(e.salary / dm.med_salary - 1, 3) AS 高于中位比例
FROM dwd_employee e
JOIN dept_med dm ON dm.dept_no = e.dept_no
WHERE e.is_active = 1 AND e.salary IS NOT NULL AND e.tenure_years <= 3
  AND e.salary > dm.med_salary * 1.2
ORDER BY 高于中位比例 DESC
LIMIT 30;
