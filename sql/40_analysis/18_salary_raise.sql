-- @title: 调薪幅度分布（相邻两次薪资变化）
-- @desc: 用 DWS 预计算好的调薪序列做分箱，避免每次都对 2.84M 行重算窗口函数（33s → 0.2s）
SELECT CASE
         WHEN raise_pct < 0     THEN '降薪'
         WHEN raise_pct < 0.03  THEN '0-3%'
         WHEN raise_pct < 0.06  THEN '3-6%'
         WHEN raise_pct < 0.10  THEN '6-10%'
         ELSE '10%+'
       END AS 涨幅区间,
       COUNT(*) AS 调薪次数,
       ROUND(COUNT(*) / SUM(COUNT(*)) OVER () * 100, 2) AS 占比_pct,
       ROUND(AVG(raise_pct) * 100, 2) AS 组内平均涨幅_pct
FROM dws_salary_raise
WHERE prev_salary IS NOT NULL AND prev_salary > 0 AND raise_pct IS NOT NULL
GROUP BY 涨幅区间
ORDER BY 占比_pct DESC;
