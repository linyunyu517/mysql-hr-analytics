-- ============================================================
-- DWD 层：职位（职级）区间
-- 用途：晋升分析（title 变更次数、晋升间隔、晋升前后薪资涨幅）
-- ============================================================

DROP TABLE IF EXISTS dwd_title;

CREATE TABLE dwd_title (
    emp_no       INT         NOT NULL,
    title        VARCHAR(50) NOT NULL,
    from_date    DATE        NOT NULL,
    to_date      DATE        NOT NULL,
    is_current   TINYINT(1)  NOT NULL,
    tenure_days  INT         NOT NULL,
    PRIMARY KEY (emp_no, title, from_date),
    KEY idx_title_from (title, from_date),
    KEY idx_emp_from (emp_no, from_date)
) ENGINE = InnoDB COMMENT = '职位区间（DWD）';

INSERT INTO dwd_title
SELECT emp_no,
       title,
       from_date,
       COALESCE(to_date, (SELECT snapshot_date FROM dim_snapshot)),
       CASE WHEN to_date = '9999-01-01' OR to_date IS NULL THEN 1 ELSE 0 END,
       TIMESTAMPDIFF(DAY, from_date,
                     COALESCE(NULLIF(to_date, '9999-01-01'), (SELECT snapshot_date FROM dim_snapshot)))
FROM titles;

SELECT COUNT(*) AS rows_loaded, SUM(is_current) AS current_rows,
       COUNT(DISTINCT emp_no) AS employees, COUNT(DISTINCT title) AS titles
FROM dwd_title;
