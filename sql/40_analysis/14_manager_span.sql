-- @title: 管理层分析（经理任期与管理跨度）
-- @desc: 跨度 = 部门在职人数 / 经理数；任期过短往往意味着管理不稳定
SELECT d.dept_name AS 部门,
       COUNT(DISTINCT dm.emp_no) AS 历史经理数,
       SUM(dm.to_date = '9999-01-01') AS 现任经理数,
       ROUND(AVG(TIMESTAMPDIFF(MONTH, dm.from_date,
             CASE WHEN dm.to_date = '9999-01-01' THEN (SELECT snapshot_date FROM dim_snapshot) ELSE dm.to_date END)), 1) AS 平均任期_月,
       (SELECT headcount FROM ads_dept_snapshot s WHERE s.dept_no = d.dept_no) AS 在职人数,
       ROUND((SELECT headcount FROM ads_dept_snapshot s WHERE s.dept_no = d.dept_no)
             / NULLIF(SUM(dm.to_date = '9999-01-01'), 0), 2) AS 管理跨度
FROM dept_manager dm
JOIN departments d ON d.dept_no = dm.dept_no
GROUP BY d.dept_no, d.dept_name
ORDER BY 管理跨度 DESC;
