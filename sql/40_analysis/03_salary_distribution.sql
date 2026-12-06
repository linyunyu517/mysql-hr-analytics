-- @title: 现任年薪分布（分位数 + 分箱）
-- @desc: 用 PERCENT_RANK 手工算分位数，配合分箱直方图，判断薪酬结构是否右偏
WITH ranked AS (
    SELECT salary,
           PERCENT_RANK() OVER (ORDER BY salary) AS pct
    FROM dwd_employee
    WHERE salary IS NOT NULL AND is_active = 1
)
SELECT
    MAX(CASE WHEN pct <= 0.10 THEN salary END) AS P10,
    MAX(CASE WHEN pct <= 0.25 THEN salary END) AS P25,
    MAX(CASE WHEN pct <= 0.50 THEN salary END) AS P50,
    MAX(CASE WHEN pct <= 0.75 THEN salary END) AS P75,
    MAX(CASE WHEN pct <= 0.90 THEN salary END) AS P90,
    MAX(CASE WHEN pct <= 0.99 THEN salary END) AS P99,
    MIN(salary) AS 最低,
    MAX(salary) AS 最高,
    COUNT(*)    AS 样本量
FROM ranked;
