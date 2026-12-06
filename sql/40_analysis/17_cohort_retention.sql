-- @title: 入职年份 cohort 留存（同期入职者当前在职率）
-- @desc: cohort 分析是留存分析的基础视角：哪一年的招聘"活下来"最多
SELECT hire_year AS 入职年份,
       COUNT(*) AS 入职人数,
       SUM(is_active) AS 当前在职,
       ROUND(SUM(is_active) / COUNT(*) * 100, 2) AS 留存率_pct,
       ROUND(AVG(salary), 0) AS 当前平均年薪,
       ROUND(AVG(tenure_years), 1) AS 平均司龄
FROM dwd_employee
GROUP BY hire_year
ORDER BY 入职年份;
