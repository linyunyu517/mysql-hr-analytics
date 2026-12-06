-- ============================================================
-- 存储过程：刷新 ADS 汇总（把长链路 ETL 封装成一个可调度单元）
--
-- 设计要点：
--   * 幂等：先 DELETE 再 INSERT，重复执行结果一致
--   * 事务：失败自动回滚，不留半成品
--   * 口径一致：这里的计算逻辑必须与 30_ads/02_ads_dept_snapshot.sql 完全一致
--     （踩过的坑：两边一度不同步，导致定时任务把中位数列刷成了 NULL，
--       所以数据质量断言里专门有一条"ADS 与实时聚合对账"来兜底）
-- ============================================================

DROP PROCEDURE IF EXISTS sp_refresh_ads;

CREATE PROCEDURE sp_refresh_ads()
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    DELETE FROM ads_dept_snapshot;

    INSERT INTO ads_dept_snapshot
    WITH base AS (
        SELECT de.dept_no,
               COUNT(DISTINCT e.emp_no) AS headcount,
               AVG(e.gender = '女')     AS female_ratio,
               AVG(e.age_years)         AS avg_age,
               AVG(e.tenure_years)      AS avg_tenure,
               AVG(e.salary)            AS avg_salary,
               SUM(e.salary)            AS total_salary,
               COUNT(DISTINCT e.title)  AS title_cnt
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
        FROM dept_manager WHERE to_date = '9999-01-01' GROUP BY dept_no
    )
    SELECT d.dept_no, d.dept_name, b.headcount,
           ROUND(b.female_ratio, 4), ROUND(b.avg_age, 2), ROUND(b.avg_tenure, 2),
           ROUND(b.avg_salary, 2), b.total_salary, m.p50,
           COALESCE(mg.manager_cnt, 0),
           ROUND(b.headcount / NULLIF(mg.manager_cnt, 0), 2),
           b.title_cnt
    FROM departments d
    JOIN base b ON b.dept_no = d.dept_no
    LEFT JOIN med_agg m ON m.dept_no = d.dept_no
    LEFT JOIN mgr mg ON mg.dept_no = d.dept_no;

    COMMIT;
END;

CALL sp_refresh_ads();
SELECT COUNT(*) AS ads_rows, SUM(salary_p50 IS NULL) AS null_p50 FROM ads_dept_snapshot;
