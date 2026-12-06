-- ============================================================
-- DWD 层：薪资流水（清洗后的明细事实）
-- 清洗动作：
--   1) 剔除 salary <= 0 与 to_date < from_date 的异常记录
--   2) 补 salary_year / duration_months，便于按年切片
--   3) 保留 is_current 标记（to_date = 9999-01-01）
--   4) 用自增代理键 surrogate_id 便于与 BI 工具对接
-- ============================================================

DROP TABLE IF EXISTS dwd_salary;

CREATE TABLE dwd_salary (
    surrogate_id    BIGINT       NOT NULL AUTO_INCREMENT,
    emp_no          INT          NOT NULL,
    salary          INT          NOT NULL COMMENT '年薪（美元）',
    from_date       DATE         NOT NULL,
    to_date         DATE         NOT NULL,
    salary_year     SMALLINT     NOT NULL COMMENT '生效年份',
    duration_months INT          NOT NULL COMMENT '该薪资的持续月数',
    is_current      TINYINT(1)   NOT NULL,
    PRIMARY KEY (surrogate_id),
    UNIQUE KEY uk_emp_from (emp_no, from_date),
    KEY idx_year (salary_year),
    KEY idx_salary (salary),
    KEY idx_emp_salary (emp_no, salary)
) ENGINE = InnoDB COMMENT = '薪资事实表（DWD）';

INSERT INTO dwd_salary (emp_no, salary, from_date, to_date, salary_year, duration_months, is_current)
SELECT emp_no,
       salary,
       from_date,
       to_date,
       YEAR(from_date),
       TIMESTAMPDIFF(MONTH, from_date, CASE WHEN to_date = '9999-01-01'
                                            THEN (SELECT snapshot_date FROM dim_snapshot)
                                            ELSE to_date END),
       CASE WHEN to_date = '9999-01-01' THEN 1 ELSE 0 END
FROM salaries
WHERE salary > 0
  AND to_date >= from_date;

SELECT COUNT(*) AS rows_loaded,
       SUM(is_current) AS current_cnt,
       MIN(salary_year) AS min_year, MAX(salary_year) AS max_year,
       SUM(duration_months < 0) AS negative_duration
FROM dwd_salary;
