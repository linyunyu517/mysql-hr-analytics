-- ============================================================
-- 优化点 3：区间查询的复合索引（部门 + 时间）
-- 场景：某部门在某个时点的在职人数
--   WHERE dept_no = ? AND from_date <= ? AND to_date > ?
-- 原始 dept_emp 只有 KEY(dept_no)：能定位到部门，但还要回表逐行判断时间区间
-- 优化：(dept_no, from_date) 复合索引 —— 第二列可直接参与范围扫描，减少回表
-- 这就是最左前缀原则的实战用法
-- ============================================================

SELECT 'dwd_dept_emp.idx_dept_from' AS idx,
       GROUP_CONCAT(column_name ORDER BY seq_in_index) AS cols
FROM information_schema.statistics
WHERE table_schema = DATABASE() AND table_name = 'dwd_dept_emp' AND index_name = 'idx_dept_from';
