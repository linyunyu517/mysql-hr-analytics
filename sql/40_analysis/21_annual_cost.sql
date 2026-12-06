-- @title: 年度人力成本趋势（累计）
-- @desc: 薪酬总额的年度变化 + 累计值，用于预算类汇报
SELECT year_no AS 年份,
       SUM(headcount_eoy) AS 年末在职,
       SUM(total_salary) AS 年度薪酬总额,
       ROUND(SUM(total_salary) / NULLIF(SUM(headcount_eoy), 0), 0) AS 人均年薪,
       ROUND(SUM(SUM(total_salary)) OVER (ORDER BY year_no), 0) AS 累计薪酬总额
FROM dws_dept_year
GROUP BY year_no
ORDER BY 年份;
