-- @title: 晋升分析（职位变更次数与间隔）
-- @desc: 用窗口函数 LAG 取上一次职位与起始日，相邻两条之间的间隔即"晋升间隔"；
--        注意只统计 prev_title 非空的记录，否则第一次任职会被误算成晋升
WITH t AS (
    SELECT emp_no, title, from_date,
           LAG(title)     OVER (PARTITION BY emp_no ORDER BY from_date) AS prev_title,
           LAG(from_date) OVER (PARTITION BY emp_no ORDER BY from_date) AS prev_from
    FROM dwd_title
)
SELECT COUNT(DISTINCT CASE WHEN prev_title IS NOT NULL THEN emp_no END) AS 有晋升记录员工数,
       COUNT(CASE WHEN prev_title IS NOT NULL THEN 1 END) AS 晋升事件数,
       ROUND(AVG(CASE WHEN prev_title IS NOT NULL
                      THEN TIMESTAMPDIFF(MONTH, prev_from, from_date) END), 1) AS 平均晋升间隔_月,
       MIN(CASE WHEN prev_title IS NOT NULL
                THEN TIMESTAMPDIFF(MONTH, prev_from, from_date) END) AS 最短间隔_月,
       MAX(CASE WHEN prev_title IS NOT NULL
                THEN TIMESTAMPDIFF(MONTH, prev_from, from_date) END) AS 最长间隔_月,
       ROUND(AVG(CASE WHEN prev_title IS NOT NULL THEN 1.0 ELSE 0 END) * 100, 1) AS 晋升记录覆盖率_pct
FROM t;
