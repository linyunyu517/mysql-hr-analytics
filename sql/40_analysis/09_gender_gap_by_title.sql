-- @title: 职位内性别薪酬差明细
-- @desc: 只看男女都有的职位，避免小样本噪声；gap_pct 为负数表示女性更高
SELECT title AS 职位,
       male_cnt AS 男性人数,
       female_cnt AS 女性人数,
       male_avg AS 男性均值,
       female_avg AS 女性均值,
       gap_amount AS 差额,
       ROUND(gap_pct * 100, 2) AS 差异_pct,
       CASE WHEN ABS(gap_pct) < 0.02 THEN '基本持平'
            WHEN gap_pct > 0 THEN '男性更高'
            ELSE '女性更高' END AS 判定
FROM dws_gender_gap
WHERE male_cnt >= 20 AND female_cnt >= 20
ORDER BY gap_pct DESC;
