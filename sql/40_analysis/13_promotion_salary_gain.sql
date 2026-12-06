-- @title: 晋升带来的薪资涨幅
-- @desc: 把"职位变更日期"与"薪资生效日期"对齐，比较晋升前后的年薪差，回答"升职值多少钱"
WITH promo AS (
    SELECT t.emp_no, t.title, t.from_date AS promo_date, t.prev_title
    FROM (
        SELECT emp_no, title, from_date,
               LAG(title) OVER (PARTITION BY emp_no ORDER BY from_date) AS prev_title
        FROM dwd_title
    ) t
    WHERE t.prev_title IS NOT NULL
),
before_sal AS (
    SELECT p.emp_no, p.promo_date, p.prev_title, p.title,
           (SELECT s.salary FROM dwd_salary s
             WHERE s.emp_no = p.emp_no AND s.from_date < p.promo_date
             ORDER BY s.from_date DESC LIMIT 1) AS salary_before,
           (SELECT s.salary FROM dwd_salary s
             WHERE s.emp_no = p.emp_no AND s.from_date >= p.promo_date
             ORDER BY s.from_date ASC LIMIT 1) AS salary_after
    FROM promo p
)
SELECT prev_title AS 原职位,
       title AS 新职位,
       COUNT(*) AS 样本量,
       ROUND(AVG(salary_before), 0) AS 晋升前均值,
       ROUND(AVG(salary_after), 0) AS 晋升后均值,
       ROUND(AVG(salary_after - salary_before), 0) AS 平均涨幅_金额,
       ROUND(AVG(salary_after / salary_before - 1) * 100, 2) AS 平均涨幅_pct
FROM before_sal
WHERE salary_before IS NOT NULL AND salary_after IS NOT NULL AND salary_before > 0
GROUP BY prev_title, title
HAVING COUNT(*) >= 10
ORDER BY 平均涨幅_pct DESC;
