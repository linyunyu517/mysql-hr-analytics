-- @title: 部门薪酬排名（人均 / 总额 / 中位）
-- @desc: 人均与总额分开看——总额高可能只是人多，人均高才是真贵
SELECT dept_name AS 部门,
       headcount AS 人数,
       avg_salary AS 人均年薪,
       salary_p50 AS 中位年薪,
       total_salary AS 薪酬总额,
       ROUND(avg_salary / SUM(avg_salary) OVER () * 100, 2) AS 人均占比_pct,
       RANK() OVER (ORDER BY avg_salary DESC) AS 人均排名,
       RANK() OVER (ORDER BY total_salary DESC) AS 总额排名
FROM ads_dept_snapshot
ORDER BY 人均排名;
