-- @title: 各职位的平均任职时长（流动性）
-- @desc: 平均任职短的职位要么是跳板、要么是流失重灾区，需结合离职率一起看
SELECT title AS 职位,
       COUNT(*) AS 任职段数,
       COUNT(DISTINCT emp_no) AS 覆盖人数,
       ROUND(AVG(tenure_days) / 365.0, 2) AS 平均任职年,
       ROUND(MAX(tenure_days) / 365.0, 2) AS 最长任职年,
       SUM(is_current) AS 现任人数
FROM dwd_title
GROUP BY title
ORDER BY 平均任职年 DESC;
