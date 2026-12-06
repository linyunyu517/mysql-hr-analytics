-- @title: 职位薪酬带宽（P25 / P50 / P75 / P90）
-- @desc: 带宽是定薪的基础设施：同一职位 P25 以下是"低于市场"，P90 以上要单独说明
SELECT title AS 职位,
       headcount AS 人数,
       p25 AS P25,
       p50 AS P50,
       p75 AS P75,
       p90 AS P90,
       ROUND(p75 - p25, 0) AS 带宽,
       ROUND((p75 - p25) / NULLIF(p50, 0), 3) AS 带宽系数,
       avg_salary AS 均值
FROM dws_title_band
ORDER BY p50 DESC;
