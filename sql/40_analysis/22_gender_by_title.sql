-- @title: 性别 × 职位分布（谁在什么位置）
-- @desc: 如果女性集中在低薪职位，就是"结构性差异"而不是"同工不同酬"
SELECT title AS 职位,
       SUM(gender = '男') AS 男性,
       SUM(gender = '女') AS 女性,
       COUNT(*) AS 合计,
       ROUND(SUM(gender = '女') / COUNT(*) * 100, 1) AS 女性占比_pct,
       ROUND(AVG(CASE WHEN gender = '男' THEN salary END), 0) AS 男性均薪,
       ROUND(AVG(CASE WHEN gender = '女' THEN salary END), 0) AS 女性均薪
FROM dwd_employee
WHERE is_active = 1 AND salary IS NOT NULL
GROUP BY title
ORDER BY 合计 DESC;
