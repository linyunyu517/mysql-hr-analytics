-- ============================================================
-- DWS 层：职位薪酬带宽（P25 / P50 / P75 / P90）
-- 为什么用窗口函数算分位数：MySQL 8 / MariaDB 10.2+ 没有 PERCENTILE_CONT，
--   用 PERCENT_RANK() 排序后取"分位点以内的最大值"等价于 nearest-rank 分位数。
-- ============================================================

DROP TABLE IF EXISTS dws_title_band;

CREATE TABLE dws_title_band (
    title      VARCHAR(50)  NOT NULL,
    headcount  INT          NOT NULL,
    p25        INT          NULL,
    p50        INT          NULL,
    p75        INT          NULL,
    p90        INT          NULL,
    avg_salary DECIMAL(10,2) NULL,
    max_salary INT          NULL,
    PRIMARY KEY (title)
) ENGINE = InnoDB COMMENT = '职位薪酬带宽（DWS）';

INSERT INTO dws_title_band
SELECT title,
       COUNT(*) AS headcount,
       MAX(CASE WHEN pct <= 0.25 THEN salary END) AS p25,
       MAX(CASE WHEN pct <= 0.50 THEN salary END) AS p50,
       MAX(CASE WHEN pct <= 0.75 THEN salary END) AS p75,
       MAX(CASE WHEN pct <= 0.90 THEN salary END) AS p90,
       ROUND(AVG(salary), 2) AS avg_salary,
       MAX(salary) AS max_salary
FROM (
    SELECT t.title, s.salary,
           PERCENT_RANK() OVER (PARTITION BY t.title ORDER BY s.salary) AS pct
    FROM dwd_salary s
    JOIN dwd_employee e ON e.emp_no = s.emp_no
    JOIN dwd_title t    ON t.emp_no = s.emp_no AND t.is_current = 1
    WHERE s.is_current = 1
) x
GROUP BY title;

SELECT * FROM dws_title_band ORDER BY p50 DESC;
