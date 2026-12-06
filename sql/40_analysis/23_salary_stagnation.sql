-- @title: 薪资停滞检查（当前薪资已维持多久）
-- @desc: 一张"谁该调薪"的清单：维持时间越长、且低于同职位中位数的，优先级最高
WITH last_raise AS (
    SELECT s.emp_no, s.salary, s.from_date AS last_from,
           TIMESTAMPDIFF(MONTH, s.from_date, (SELECT snapshot_date FROM dim_snapshot)) AS months_since_raise
    FROM dwd_salary s
    WHERE s.is_current = 1
)
SELECT lr.emp_no AS 员工编号,
       e.dept_name AS 部门,
       e.title AS 职位,
       e.salary AS 年薪,
       tb.p50 AS 职位中位,
       lr.months_since_raise AS 距上次调薪_月,
       CASE WHEN lr.months_since_raise >= 36 AND e.salary < tb.p50 THEN '高优先级'
            WHEN lr.months_since_raise >= 24 THEN '关注'
            ELSE '正常' END AS 建议
FROM last_raise lr
JOIN dwd_employee e ON e.emp_no = lr.emp_no
LEFT JOIN dws_title_band tb ON tb.title = e.title
WHERE e.is_active = 1
ORDER BY lr.months_since_raise DESC, e.salary ASC
LIMIT 50;
