-- ============================================================
-- 优化点 5：存量指标（年末在职人数）——区间重叠 vs 事件累积
--
-- 这个案例值得单独写一个文件，因为它是本项目最大的性能坑：
--   直觉写法（JOIN + 区间条件）在 331k 行任职记录 × 17 个年份上
--   退化成 630 万次区间比较，且完全无法走索引 —— 实测 154 秒。
--   换成"进入 +1 / 离开 -1 后按年累加"的事件流写法 —— 0.3 秒。
--   两者结果完全一致（见 70_test/06_ads_consistency 对账）。
--
-- 结论：数仓里的"期末存量"类指标（在职人数、库存、余额、订阅数），
--   优先用事件累积法，而不是对明细做区间重叠 JOIN。
-- ============================================================

-- ---------- 写法 A：区间重叠（慢，约 154 秒） ----------
-- SELECT y.year_no, de.dept_no, COUNT(DISTINCT de.emp_no) AS headcount
-- FROM dim_year y
-- JOIN dwd_dept_emp de
--   ON de.from_date <= y.year_end
--  AND de.to_date   >  y.year_end
-- GROUP BY y.year_no, de.dept_no;
--
-- EXPLAIN 要点：dept_no 上的索引只能过滤部门，时间区间条件无法下推，
--   每行都要做区间比较；17 个年份 × 331,603 行 ≈ 630 万次比较。

-- ---------- 写法 B：事件累积（快，约 0.3 秒），生产实现 ----------
-- 第一步：把"开始任职"记 +1、"结束任职"记 -1
SELECT dept_no,
       y,
       SUM(delta) AS net_change
FROM (
    SELECT dept_no, YEAR(from_date) AS y,  1 AS delta FROM dwd_dept_emp
    UNION ALL
    SELECT dept_no, YEAR(to_date)   AS y, -1 AS delta FROM dwd_dept_emp WHERE is_current = 0
) e
GROUP BY dept_no, y
ORDER BY dept_no, y;

-- 第二步：按部门、按年做窗口累加，即为该年末的存量
-- （完整实现见 sql/20_dws/01_dws_dept_year.sql，落成物理中间表 tmp_dept_headcount）

-- 附加发现：把最终 INSERT 里的派生表拆成物理中间表，还能再省一大截时间——
--   同一条 SQL 单独 SELECT 0.3 秒，包进 INSERT 变 27 秒，
--   因为 MariaDB 会对 INSERT 中的派生表重复求值。
--   整个 dws_dept_year 构建从 146 秒降到 12 秒。
