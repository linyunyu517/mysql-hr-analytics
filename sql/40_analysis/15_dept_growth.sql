-- @title: 部门规模变化（首末年对比）
-- @desc: 用窗口函数取每部门的首末年在职人数，量化组织扩张/收缩
WITH t AS (
    SELECT dept_name, year_no, headcount_eoy,
           FIRST_VALUE(headcount_eoy) OVER (PARTITION BY dept_name ORDER BY year_no) AS first_hc,
           LAST_VALUE(headcount_eoy)  OVER (PARTITION BY dept_name ORDER BY year_no
                                            ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING) AS last_hc,
           MIN(year_no) OVER (PARTITION BY dept_name) AS first_year,
           MAX(year_no) OVER (PARTITION BY dept_name) AS last_year
    FROM dws_dept_year
    WHERE headcount_eoy > 0
)
SELECT dept_name AS 部门,
       MAX(first_year) AS 起始年,
       MAX(last_year) AS 结束年,
       MAX(first_hc) AS 起始人数,
       MAX(last_hc) AS 结束人数,
       MAX(last_hc) - MAX(first_hc) AS 净增,
       ROUND((MAX(last_hc) - MAX(first_hc)) / NULLIF(MAX(first_hc), 0) * 100, 1) AS 增幅_pct
FROM t
GROUP BY dept_name
ORDER BY 净增 DESC;
