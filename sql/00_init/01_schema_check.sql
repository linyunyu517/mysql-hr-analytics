-- ============================================================
-- ODS 层：源数据体检
-- 说明：employees/departments/dept_emp/dept_manager/titles/salaries
--       六张表由 datacharmer/test_db 的官方 dump 导入，保持原始 schema 不动，
--       作为"优化前"的基线（before）。所有改造都发生在 DWD/DWS/ADS 层。
-- ============================================================

SELECT 'tables' AS info, table_name, table_rows
FROM information_schema.tables
WHERE table_schema = DATABASE()
ORDER BY table_rows DESC;

SELECT 'columns' AS info, table_name, column_name, column_type, is_nullable, column_key
FROM information_schema.columns
WHERE table_schema = DATABASE()
  AND table_name IN ('employees', 'salaries', 'dept_emp', 'titles')
ORDER BY table_name, ordinal_position;
