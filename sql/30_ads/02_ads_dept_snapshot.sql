-- ============================================================
-- ADS 层：部门快照宽表（分析/报告的主表）
-- 一次算好，下游所有报表复用；避免每个查询都去 join 2.8M 行薪资表
-- ============================================================

DROP TABLE IF EXISTS ads_dept_snapshot;

CREATE TABLE ads_dept_snapshot (
    dept_no        CHAR(4)      NOT NULL,
    dept_name      VARCHAR(40)  NOT NULL,
    headcount      INT          NOT NULL COMMENT '现任在职人数',
    female_ratio   DECIMAL(6,4) NULL,
    avg_age        DECIMAL(6,2) NULL,
    avg_tenure     DECIMAL(6,2) NULL,
    avg_salary     DECIMAL(10,2) NULL,
    total_salary   BIGINT       NULL,
    salary_p50     INT          NULL,
    manager_cnt    INT          NOT NULL COMMENT '现任经理数',
    span_of_control DECIMAL(8,2) NULL COMMENT '管理跨度 = 人数 / 经理数',
    title_cnt      INT          NULL COMMENT '职位种类数',
    PRIMARY KEY (dept_no)
) ENGINE = InnoDB COMMENT = '部门快照（ADS）';

INSERT INTO ads_dept_snapshot
WITH base AS (
    SELECT de.dept_no,
           COUNT(DISTINCT e.emp_no)      AS headcount,
           AVG(e.gender = '女')          AS female_ratio,
           AVG(e.age_years)              AS avg_age,
           AVG(e.tenure_years)           AS avg_tenure,
           AVG(e.salary)                 AS avg_salary,
           SUM(e.salary)                 AS total_salary,
           COUNT(DISTINCT e.title)       AS title_cnt
    FROM dwd_employee e
    JOIN dwd_dept_emp de ON de.emp_no = e.emp_no AND de.is_current = 1
    WHERE e.is_active = 1
    GROUP BY de.dept_no
),
med AS (
    SELECT de.dept_no, s.salary,
           PERCENT_RANK() OVER (PARTITION BY de.dept_no ORDER BY s.salary) AS pct
    FROM dwd_employee e
    JOIN dwd_dept_emp de ON de.emp_no = e.emp_no AND de.is_current = 1
    JOIN dwd_salary s    ON s.emp_no = e.emp_no AND s.is_current = 1
    WHERE e.is_active = 1
),
med_agg AS (
    SELECT dept_no, MAX(CASE WHEN pct <= 0.5 THEN salary END) AS p50
    FROM med GROUP BY dept_no
),
mgr AS (
    SELECT dept_no, COUNT(DISTINCT emp_no) AS manager_cnt
    FROM dept_manager WHERE to_date = '9999-01-01'
    GROUP BY dept_no
)
SELECT d.dept_no, d.dept_name,
       b.headcount,
       ROUND(b.female_ratio, 4),
       ROUND(b.avg_age, 2),
       ROUND(b.avg_tenure, 2),
       ROUND(b.avg_salary, 2),
       b.total_salary,
       m.p50,
       COALESCE(mg.manager_cnt, 0),
       ROUND(b.headcount / NULLIF(mg.manager_cnt, 0), 2),
       b.title_cnt
FROM departments d
JOIN base b ON b.dept_no = d.dept_no
LEFT JOIN med_agg m  ON m.dept_no = d.dept_no
LEFT JOIN mgr mg     ON mg.dept_no = d.dept_no;

SELECT * FROM ads_dept_snapshot ORDER BY avg_salary DESC;
