-- ============================================================
-- 优化点 2：函数包裹列导致索引失效（最经典的 MySQL 性能陷阱）
-- 反例：WHERE YEAR(from_date) = 1997 —— 列被函数包裹，索引完全失效
-- 优化：冗余一个 salary_year 列（ETL 时算好）+ 索引
-- 这就是"空间换时间"和"把计算前移到 ETL"的典型做法
-- ============================================================

-- dwd_salary 中 salary_year 已物化并有 idx_year
SELECT 'salary_year' AS col,
       COUNT(*) AS idx_exists
FROM information_schema.statistics
WHERE table_schema = DATABASE() AND table_name = 'dwd_salary' AND index_name = 'idx_year';

-- 生成列写法（MySQL 5.7+/MariaDB 10.2+ 通用，供参考）：
-- ALTER TABLE salaries
--   ADD COLUMN from_year SMALLINT AS (YEAR(from_date)) STORED,
--   ADD INDEX idx_from_year (from_year);
