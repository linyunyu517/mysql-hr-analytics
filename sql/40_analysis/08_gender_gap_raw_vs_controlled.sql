-- @title: 性别薪酬差：未控制 vs 控制职位
-- @desc: 辛普森悖论检查——总体差异可能来自"男女职位分布不同"，而不是同工不同酬
SELECT '未控制（全局）' AS 口径,
       ROUND(AVG(CASE WHEN gender = '男' THEN salary END), 0) AS 男性均值,
       ROUND(AVG(CASE WHEN gender = '女' THEN salary END), 0) AS 女性均值,
       ROUND(AVG(CASE WHEN gender = '男' THEN salary END)
             - AVG(CASE WHEN gender = '女' THEN salary END), 0) AS 差额,
       ROUND((AVG(CASE WHEN gender = '男' THEN salary END)
             - AVG(CASE WHEN gender = '女' THEN salary END))
             / AVG(CASE WHEN gender = '男' THEN salary END) * 100, 2) AS 差异_pct
FROM dwd_employee
WHERE salary IS NOT NULL AND is_active = 1
UNION ALL
SELECT '控制职位（职位内加权）',
       ROUND(SUM(male_avg * male_cnt) / SUM(male_cnt), 0),
       ROUND(SUM(female_avg * female_cnt) / SUM(female_cnt), 0),
       ROUND(SUM(gap_amount * (male_cnt + female_cnt)) / SUM(male_cnt + female_cnt), 0),
       ROUND(SUM(gap_pct * (male_cnt + female_cnt)) / SUM(male_cnt + female_cnt) * 100, 2)
FROM dws_gender_gap
WHERE male_cnt > 0 AND female_cnt > 0;
