-- @title: 性别薪酬差异的显著性检验（Welch t 检验）
-- @desc: 差异只有 0.11% 时，"有没有差"和"差得显不显著"是两件事。
--        这里直接在 SQL 里算 Welch t 统计量：t = (m1-m2) / sqrt(v1/n1 + v2/n2)
SELECT ROUND(AVG(CASE WHEN gender = '男' THEN salary END), 2) AS 男性均值,
       ROUND(AVG(CASE WHEN gender = '女' THEN salary END), 2) AS 女性均值,
       SUM(gender = '男') AS 男样本量,
       SUM(gender = '女') AS 女样本量,
       ROUND(VAR_SAMP(CASE WHEN gender = '男' THEN salary END), 2) AS 男方差,
       ROUND(VAR_SAMP(CASE WHEN gender = '女' THEN salary END), 2) AS 女方差,
       ROUND((AVG(CASE WHEN gender = '男' THEN salary END) - AVG(CASE WHEN gender = '女' THEN salary END))
             / SQRT(VAR_SAMP(CASE WHEN gender = '男' THEN salary END) / SUM(gender = '男')
                  + VAR_SAMP(CASE WHEN gender = '女' THEN salary END) / SUM(gender = '女')), 3) AS t统计量,
       CASE WHEN ABS((AVG(CASE WHEN gender = '男' THEN salary END) - AVG(CASE WHEN gender = '女' THEN salary END))
             / SQRT(VAR_SAMP(CASE WHEN gender = '男' THEN salary END) / SUM(gender = '男')
                  + VAR_SAMP(CASE WHEN gender = '女' THEN salary END) / SUM(gender = '女'))) < 1.96
            THEN '不显著（|t| < 1.96，5% 水平下不能拒绝无差异假设）'
            ELSE '显著（|t| >= 1.96）' END AS 结论
FROM dwd_employee
WHERE salary IS NOT NULL AND is_active = 1;
