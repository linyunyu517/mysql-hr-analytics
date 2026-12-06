-- @title: 年薪分箱直方图
-- @desc: 每 1 万美元一个箱，观察分布形状（右偏 → 说明均值会被高薪拉高，应看中位数）
SELECT FLOOR(salary / 10000) * 10000 AS 年薪区间起,
       CONCAT(FLOOR(salary / 10000) * 10, 'k-', FLOOR(salary / 10000) * 10 + 10, 'k') AS 区间,
       COUNT(*) AS 人数,
       ROUND(COUNT(*) / SUM(COUNT(*)) OVER () * 100, 2) AS 占比_pct,
       ROUND(SUM(COUNT(*)) OVER (ORDER BY FLOOR(salary / 10000)) / SUM(COUNT(*)) OVER () * 100, 2) AS 累计占比_pct
FROM dwd_employee
WHERE salary IS NOT NULL AND is_active = 1
GROUP BY FLOOR(salary / 10000)
ORDER BY 年薪区间起;
