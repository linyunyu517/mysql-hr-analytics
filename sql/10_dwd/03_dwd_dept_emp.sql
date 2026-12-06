-- ============================================================
-- DWD 层：员工-部门任职区间（SCD2 风格的缓慢变化维）
-- 关键点：一个人可能在多个部门待过，分析"部门人数"时必须用区间重叠判断，
--         不能简单 GROUP BY dept_no，否则会把历史任职算成当前在职。
-- ============================================================

DROP TABLE IF EXISTS dwd_dept_emp;

CREATE TABLE dwd_dept_emp (
    emp_no       INT        NOT NULL,
    dept_no      CHAR(4)    NOT NULL,
    dept_name    VARCHAR(40) NOT NULL,
    from_date    DATE       NOT NULL,
    to_date      DATE       NOT NULL,
    is_current   TINYINT(1) NOT NULL,
    tenure_days  INT        NOT NULL COMMENT '该段任职天数',
    PRIMARY KEY (emp_no, dept_no),
    KEY idx_dept_from (dept_no, from_date),
    KEY idx_current (is_current, dept_no)
) ENGINE = InnoDB COMMENT = '员工部门任职区间（DWD）';

INSERT INTO dwd_dept_emp
SELECT de.emp_no,
       de.dept_no,
       d.dept_name,
       de.from_date,
       de.to_date,
       CASE WHEN de.to_date = '9999-01-01' THEN 1 ELSE 0 END,
       TIMESTAMPDIFF(DAY, de.from_date,
                     CASE WHEN de.to_date = '9999-01-01'
                          THEN (SELECT snapshot_date FROM dim_snapshot)
                          ELSE de.to_date END)
FROM dept_emp de
JOIN departments d ON d.dept_no = de.dept_no;

SELECT COUNT(*) AS rows_loaded, SUM(is_current) AS current_rows,
       COUNT(DISTINCT emp_no) AS employees
FROM dwd_dept_emp;
