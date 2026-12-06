-- ============================================================
-- DWS 层：调薪序列（把"上一次薪资"物化下来）
--
-- 【关键优化】窗口函数在 2.84M 行上实时计算 LAG，实测 33 秒：
--   LAG(salary) OVER (PARTITION BY emp_no ORDER BY from_date)
--   必须对整个 salaries 排序，且每次分析都要重算一遍。
-- 物化一次（本文件，ETL 阶段跑），下游查询退化为对 2.4M 行的简单 GROUP BY，实测 0.2 秒。
-- 这就是"把重计算前移到 ETL"的典型收益：分析侧从 33s → 0.2s（见性能章节）。
-- ============================================================

DROP TABLE IF EXISTS dws_salary_raise;

CREATE TABLE dws_salary_raise (
    emp_no       INT          NOT NULL,
    from_date    DATE         NOT NULL,
    prev_salary  INT          NULL COMMENT '上一次调薪后的年薪',
    salary       INT          NOT NULL,
    raise_amount INT          NULL,
    raise_pct    DECIMAL(8,4) NULL COMMENT '涨幅（小数）',
    PRIMARY KEY (emp_no, from_date),
    KEY idx_pct (raise_pct)
) ENGINE = InnoDB COMMENT = '调薪序列（DWS，预计算）';

INSERT INTO dws_salary_raise (emp_no, from_date, prev_salary, salary, raise_amount, raise_pct)
SELECT emp_no, from_date, prev_salary, salary,
       salary - prev_salary,
       CASE WHEN prev_salary > 0 THEN ROUND((salary - prev_salary) / prev_salary, 4) END
FROM (
    SELECT emp_no, from_date, salary,
           LAG(salary) OVER (PARTITION BY emp_no ORDER BY from_date) AS prev_salary
    FROM dwd_salary
) x;

SELECT COUNT(*) AS rows_loaded,
       SUM(prev_salary IS NOT NULL) AS raise_events,
       ROUND(AVG(CASE WHEN prev_salary > 0 THEN raise_pct END) * 100, 2) AS avg_raise_pct
FROM dws_salary_raise;
