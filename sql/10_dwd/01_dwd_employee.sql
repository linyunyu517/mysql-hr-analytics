-- ============================================================
-- DWD 层：员工维度（一行一人，可直接用于任何分析）
-- 清洗动作：
--   1) 性别 M/F → 男/女（统一口径，避免下游各写一遍）
--   2) 年龄/司龄以 dim_snapshot 为锚点计算，避免使用 CURDATE() 导致结果不可复现
--   3) 现任部门/职位/薪资取"to_date = 9999-01-01"的最新一条（源库用该哨兵值表示至今）
--   4) 一人多条现任记录时，用 ROW_NUMBER 取 from_date 最大的一条，确保维度表唯一
-- ============================================================

DROP TABLE IF EXISTS dwd_employee;

CREATE TABLE dwd_employee (
    emp_no        INT          NOT NULL COMMENT '员工编号',
    gender        VARCHAR(4)   NOT NULL COMMENT '性别（男/女）',
    birth_date    DATE         NOT NULL,
    age_years     INT          NOT NULL COMMENT '快照日年龄',
    hire_date     DATE         NOT NULL,
    hire_year     SMALLINT     NOT NULL COMMENT '入职年份',
    tenure_years  INT          NOT NULL COMMENT '快照日司龄（年）',
    is_active     TINYINT(1)   NOT NULL COMMENT '是否在职（dept_emp 无离职记录）',
    dept_no       CHAR(4)      NULL     COMMENT '现任部门',
    dept_name     VARCHAR(40)  NULL,
    title         VARCHAR(50)  NULL     COMMENT '现任职位',
    salary        INT          NULL     COMMENT '现任年薪（美元）',
    PRIMARY KEY (emp_no),
    KEY idx_dept (dept_no),
    KEY idx_title (title),
    KEY idx_hire_year (hire_year)
) ENGINE = InnoDB COMMENT = '员工维度表（DWD）';

INSERT INTO dwd_employee
WITH cur_dept AS (
    SELECT emp_no, dept_no, from_date,
           ROW_NUMBER() OVER (PARTITION BY emp_no ORDER BY from_date DESC) AS rn
    FROM dept_emp
    WHERE to_date = '9999-01-01'
),
cur_title AS (
    SELECT emp_no, title, from_date,
           ROW_NUMBER() OVER (PARTITION BY emp_no ORDER BY from_date DESC) AS rn
    FROM titles
    WHERE to_date = '9999-01-01' OR to_date IS NULL
),
cur_salary AS (
    SELECT emp_no, salary, from_date,
           ROW_NUMBER() OVER (PARTITION BY emp_no ORDER BY from_date DESC) AS rn
    FROM salaries
    WHERE to_date = '9999-01-01'
)
SELECT e.emp_no,
       CASE e.gender WHEN 'M' THEN '男' ELSE '女' END AS gender,
       e.birth_date,
       TIMESTAMPDIFF(YEAR, e.birth_date, s.snapshot_date) AS age_years,
       e.hire_date,
       YEAR(e.hire_date) AS hire_year,
       TIMESTAMPDIFF(YEAR, e.hire_date, s.snapshot_date) AS tenure_years,
       CASE WHEN cd.emp_no IS NULL THEN 0 ELSE 1 END AS is_active,
       cd.dept_no,
       d.dept_name,
       ct.title,
       cs.salary
FROM employees e
CROSS JOIN dim_snapshot s
LEFT JOIN cur_dept   cd ON cd.emp_no = e.emp_no AND cd.rn = 1
LEFT JOIN cur_title  ct ON ct.emp_no = e.emp_no AND ct.rn = 1
LEFT JOIN cur_salary cs ON cs.emp_no = e.emp_no AND cs.rn = 1
LEFT JOIN departments d ON d.dept_no = cd.dept_no;

SELECT COUNT(*) AS rows_loaded, SUM(is_active) AS active_cnt,
       SUM(salary IS NULL) AS missing_salary
FROM dwd_employee;
