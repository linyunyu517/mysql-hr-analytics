-- @title: 司龄-薪资曲线（新人倒挂检查）
-- @desc: 如果 0-2 年司龄的薪资接近甚至高于 5-10 年，说明存在薪酬倒挂
SELECT tenure_years AS 司龄年,
       COUNT(*) AS 人数,
       ROUND(AVG(salary), 0) AS 平均年薪,
       MAX(CASE WHEN pct <= 0.5 THEN salary END) AS 中位年薪,
       ROUND(AVG(salary) - LAG(AVG(salary)) OVER (ORDER BY tenure_years), 0) AS 较上一档增幅
FROM (
    SELECT e.tenure_years, e.salary,
           PERCENT_RANK() OVER (PARTITION BY e.tenure_years ORDER BY e.salary) AS pct
    FROM dwd_employee e
    WHERE e.salary IS NOT NULL AND e.is_active = 1 AND e.tenure_years BETWEEN 0 AND 30
) t
GROUP BY tenure_years
ORDER BY 司龄年;
