-- ============================================================
-- 优化点 6：窗口函数物化（把重计算前移到 ETL）
--
-- 场景：调薪幅度分析需要"上一次薪资"，最直观的写法是窗口函数 LAG：
--   LAG(salary) OVER (PARTITION BY emp_no ORDER BY from_date)
-- 问题：2.84M 行必须整体排序，实测 33 秒；而且每次分析都要重算一遍。
-- 方案：在 ETL 阶段物化成 dws_salary_raise 表（39 秒，一次），
--   分析侧退化为对 2.4M 行的 GROUP BY —— 1.8 秒，提速 18 倍。
--
-- 判断标准：一个窗口函数计算如果被 2 个以上报表复用、且耗时可观，
--   就值得物化；只被用一次的一次性探索，宁可临时算。
-- ============================================================

-- ---------- 物化（ETL 阶段，见 sql/20_dws/04_dws_salary_raise.sql） ----------
-- INSERT INTO dws_salary_raise (emp_no, from_date, prev_salary, salary, raise_amount, raise_pct)
-- SELECT emp_no, from_date, prev_salary, salary, salary - prev_salary,
--        CASE WHEN prev_salary > 0 THEN (salary - prev_salary) / prev_salary END
-- FROM (
--     SELECT emp_no, from_date, salary,
--            LAG(salary) OVER (PARTITION BY emp_no ORDER BY from_date) AS prev_salary
--     FROM dwd_salary
-- ) x;

-- ---------- 分析侧：直接聚合物化表 ----------
SELECT CASE
         WHEN raise_pct < 0    THEN '降薪'
         WHEN raise_pct < 0.03 THEN '0-3%'
         WHEN raise_pct < 0.06 THEN '3-6%'
         WHEN raise_pct < 0.10 THEN '6-10%'
         ELSE '10%+'
       END AS 涨幅区间,
       COUNT(*) AS 调薪次数,
       ROUND(AVG(raise_pct) * 100, 2) AS 平均涨幅_pct
FROM dws_salary_raise
WHERE prev_salary IS NOT NULL AND prev_salary > 0 AND raise_pct IS NOT NULL
GROUP BY 涨幅区间
ORDER BY 调薪次数 DESC;
