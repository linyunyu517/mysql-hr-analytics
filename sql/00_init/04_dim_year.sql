-- ============================================================
-- 维度：年份（递归 CTE 构建，覆盖数据全生命周期 1985-2003）
-- 为什么不用日历表工具：这是 MySQL 面试高频考点——递归 CTE 生成序列
-- ============================================================

DROP TABLE IF EXISTS dim_year;

CREATE TABLE dim_year (
    year_no    SMALLINT NOT NULL,
    year_start DATE     NOT NULL,
    year_end   DATE     NOT NULL,
    PRIMARY KEY (year_no)
) ENGINE = InnoDB COMMENT = '年份维度';

INSERT INTO dim_year (year_no, year_start, year_end)
WITH RECURSIVE seq AS (
    SELECT (SELECT YEAR(MIN(hire_date)) FROM employees) AS y
    UNION ALL
    SELECT y + 1 FROM seq WHERE y < (SELECT YEAR(MAX(hire_date)) FROM employees) + 1
)
SELECT y,
       STR_TO_DATE(CONCAT(y, '-01-01'), '%Y-%m-%d'),
       STR_TO_DATE(CONCAT(y, '-12-31'), '%Y-%m-%d')
FROM seq;

SELECT MIN(year_no) AS first_year, MAX(year_no) AS last_year, COUNT(*) AS years FROM dim_year;
