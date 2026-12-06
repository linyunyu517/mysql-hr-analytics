-- @title: 部门流失率排名（含最近三年趋势）
-- @desc: 离职率分母用"年末在职 + 当年离职"，避免用期初人数导致的口径争议
SELECT dept_name AS 部门,
       SUM(leavers) AS 累计离职,
       SUM(headcount_eoy) AS 累计年末在职,
       ROUND(SUM(leavers) / NULLIF(SUM(leavers) + SUM(headcount_eoy), 0) * 100, 2) AS 累计流失率_pct,
       ROUND(AVG(CASE WHEN year_no >= (SELECT MAX(year_no) - 2 FROM dim_year) THEN turnover_rate END) * 100, 2) AS 近三年平均流失率_pct,
       RANK() OVER (ORDER BY SUM(leavers) / NULLIF(SUM(leavers) + SUM(headcount_eoy), 0) DESC) AS 流失率排名
FROM dws_dept_year
GROUP BY dept_name
ORDER BY 累计流失率_pct DESC;
