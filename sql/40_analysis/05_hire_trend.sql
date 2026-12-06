-- @title: 年度招聘趋势与同比增长
-- @desc: LAG 求同比、窗口 SUM 求累计，是"时间序列类指标"的标准做法
SELECT year_no AS 年份,
       hires AS 招聘人数,
       cumulative_hires AS 累计招聘,
       CONCAT(ROUND(COALESCE(yoy_rate, 0) * 100, 1), '%') AS 同比,
       avg_salary AS 当年入职者当前年薪均值
FROM ads_hire_trend
ORDER BY 年份;
