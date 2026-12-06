-- ============================================================
-- 优化点 3.5：预聚合宽表（把 3 表 JOIN 变成单表扫描）
--
-- 场景：各部门人数与人均薪资排名（管理层每周都要看）
--   实时算：employees ⋈ dept_emp ⋈ departments ⋈ salaries，1008 ms
--   预聚合：直接查 ads_dept_snapshot（9 行），0.2 ms —— 提速 5000×
--
-- 判断标准（避免"什么都想预聚合"）：
--   查询模式固定 + 口径稳定 + 接受 T+1 → 预聚合；
--   探索性、维度随意组合 → 保留明细，让 BI 自己查。
-- ============================================================

-- ---------- 优化前：实时聚合（约 1000 ms） ----------
-- SELECT d.dept_name,
--        COUNT(DISTINCT e.emp_no) AS hc,
--        ROUND(AVG(s.salary), 2)  AS avg_salary
-- FROM employees e
-- JOIN dept_emp de ON de.emp_no = e.emp_no AND de.to_date = '9999-01-01'
-- JOIN departments d ON d.dept_no = de.dept_no
-- JOIN salaries s   ON s.emp_no = e.emp_no AND s.to_date = '9999-01-01'
-- GROUP BY d.dept_name
-- ORDER BY avg_salary DESC;

-- ---------- 优化后：查预聚合宽表（约 0.2 ms） ----------
SELECT dept_name AS 部门,
       headcount AS 人数,
       avg_salary AS 人均年薪,
       salary_p50 AS 中位年薪,
       total_salary AS 薪酬总额,
       span_of_control AS 管理跨度
FROM ads_dept_snapshot
ORDER BY avg_salary DESC;

-- ---------- 刷新方式（幂等） ----------
-- 方式一：ETL 阶段重建（sql/30_ads/02_ads_dept_snapshot.sql）
-- 方式二：存储过程定时刷新（sql/60_routines/03_procedures.sql → CALL sp_refresh_ads()）
-- 方式三：事件调度每日自动执行（sql/60_routines/04_events.sql）
