-- ============================================================
-- ADS 层：年度招聘与人力成本趋势
-- 用到两个分析型窗口函数：LAG（同比）与累计求和（running total）
-- ============================================================

DROP TABLE IF EXISTS ads_hire_trend;

CREATE TABLE ads_hire_trend (
    year_no         SMALLINT     NOT NULL,
    hires           INT          NOT NULL,
    cumulative_hires BIGINT      NOT NULL COMMENT '自建库起的累计招聘人数',
    yoy_rate        DECIMAL(8,4) NULL     COMMENT '同比增长率',
    avg_salary      DECIMAL(10,2) NULL,
    salary_cost     BIGINT       NULL     COMMENT '当年薪酬总额',
    PRIMARY KEY (year_no)
) ENGINE = InnoDB COMMENT = '年度招聘趋势（ADS）';

INSERT INTO ads_hire_trend
SELECT year_no,
       hires,
       SUM(hires) OVER (ORDER BY year_no ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS cumulative_hires,
       ROUND((hires - LAG(hires) OVER (ORDER BY year_no)) / NULLIF(LAG(hires) OVER (ORDER BY year_no), 0), 4) AS yoy_rate,
       avg_salary,
       salary_cost
FROM (
    SELECT e.hire_year AS year_no,
           COUNT(*) AS hires,
           ROUND(AVG(s.salary), 2) AS avg_salary,
           SUM(s.salary) AS salary_cost
    FROM dwd_employee e
    LEFT JOIN dwd_salary s ON s.emp_no = e.emp_no AND s.is_current = 1
    GROUP BY e.hire_year
) t;

SELECT * FROM ads_hire_trend ORDER BY year_no;
