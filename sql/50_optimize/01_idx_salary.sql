-- ============================================================
-- 优化点 1：排序类查询的索引（Top-N 高薪）
-- 场景：SELECT ... FROM salaries ORDER BY salary DESC LIMIT 20
-- 原始表 salaries 只有 PRIMARY KEY(emp_no, from_date) 与 (from_date)，
--   没有 salary 索引 → 必须全表 2,844,047 行排序 + filesort
-- 优化：在 dwd_salary 上建立 idx_salary(salary) → 反向索引扫描，读 20 行即返回
-- 说明：优化动作在 DWD 层落地，ODS 保持原始 schema 作为对照基线
-- ============================================================

-- 已验证在 dwd_salary 建表时创建：
--   KEY idx_salary (salary)
-- 若需单独补建（幂等）：
SELECT 'idx_salary' AS idx,
       COUNT(*) AS exists_flag
FROM information_schema.statistics
WHERE table_schema = DATABASE() AND table_name = 'dwd_salary' AND index_name = 'idx_salary';
