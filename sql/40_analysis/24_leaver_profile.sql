-- @title: 离职人员画像（离职时 vs 当前：司龄与薪资对比）
-- @desc: 两个坑：① 离职者没有"当前薪资"，要用末次薪资；
--        ② 司龄不能直接用 snapshot - hire_date，离职者要算到离职日为止。
--        对比可见：离职者末次薪资明显低于在职者当前薪资 → "钱没给够"是主要离职诱因之一。
WITH active_side AS (
    SELECT COUNT(*) AS cnt,
           AVG(e.tenure_years) AS avg_tenure,
           AVG(e.age_years)    AS avg_age,
           AVG(e.salary)       AS avg_salary,
           AVG(e.gender = '女') AS female_ratio
    FROM dwd_employee e
    WHERE e.is_active = 1 AND e.salary IS NOT NULL
),
leaver_side AS (
    SELECT COUNT(*) AS cnt,
           AVG(TIMESTAMPDIFF(YEAR, e.hire_date,
               (SELECT MAX(de.to_date) FROM dwd_dept_emp de
                 WHERE de.emp_no = e.emp_no AND de.is_current = 0))) AS avg_tenure,
           AVG(e.age_years) AS avg_age,
           AVG((SELECT s.salary FROM dwd_salary s
                 WHERE s.emp_no = e.emp_no ORDER BY s.from_date DESC LIMIT 1)) AS avg_salary,
           AVG(e.gender = '女') AS female_ratio
    FROM dwd_employee e
    WHERE e.is_active = 0
)
SELECT '在职（当前）' AS 状态, cnt AS 人数,
       ROUND(avg_tenure, 1) AS 平均司龄, ROUND(avg_age, 1) AS 平均年龄,
       ROUND(avg_salary, 0) AS 平均年薪, ROUND(female_ratio * 100, 1) AS 女性占比_pct
FROM active_side
UNION ALL
SELECT '已离职（离职时）', cnt, ROUND(avg_tenure, 1), ROUND(avg_age, 1),
       ROUND(avg_salary, 0), ROUND(female_ratio * 100, 1)
FROM leaver_side;
