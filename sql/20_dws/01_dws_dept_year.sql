-- ============================================================
-- DWS 层：部门 × 年份 主题聚合
--
-- 口径定义（指标能不能被复用，全靠这段说清楚）：
--   年末在职人数：该年 12-31 当天仍处于任职区间内的去重人数
--   入职人数    ：任职起始日落在该年
--   离职人数    ：任职结束日落在该年（排除 9999-01-01 哨兵值）
--   平均薪资    ：该年在职员工当前年薪均值
--
-- 【关键优化 1】存量指标不要用"区间重叠"思路直接 JOIN
--   直觉写法：JOIN ON de.from_date <= year_end AND de.to_date > year_end
--     19 个年份 × 331,603 条任职记录 ≈ 630 万次区间比较，且索引无效，实测 154 秒
--   本文件写法（事件累积法）：进入记 +1、离开记 -1，按年累加即年末存量
--     只扫一遍 331k 行 + 一次窗口累加，实测 0.3 秒
--   这是数仓里处理"期末余额/存量指标"的标准套路：区间问题 → 事件流问题
--
-- 【关键优化 2】不要在 INSERT ... WITH 里堆 6 个 CTE
--   MariaDB 会对 INSERT 里的派生表/CTE 反复求值：同一条 SQL 单独 SELECT 0.3 秒，包进 INSERT 变 27 秒，
--   整个文件从 146 秒降到 12 秒（其中 2.84M 行薪资聚合占大头）。
--   真实数仓同样如此：复杂逻辑物化成中间表，比一条巨型 SQL 更可控、可重跑、可排查。
-- ============================================================

DROP TABLE IF EXISTS dws_dept_year;

CREATE TABLE dws_dept_year (
    year_no        SMALLINT      NOT NULL,
    dept_no        CHAR(4)       NOT NULL,
    dept_name      VARCHAR(40)   NOT NULL,
    headcount_eoy  INT           NOT NULL COMMENT '年末在职人数',
    hires          INT           NOT NULL COMMENT '当年入职人数',
    leavers        INT           NOT NULL COMMENT '当年离职人数',
    avg_salary     DECIMAL(10,2) NULL     COMMENT '当年年薪均值',
    total_salary   BIGINT        NULL     COMMENT '当年薪酬总额',
    turnover_rate  DECIMAL(6,4)  NULL     COMMENT '离职率 = 离职 / (年末在职 + 离职)',
    PRIMARY KEY (year_no, dept_no),
    KEY idx_dept (dept_no)
) ENGINE = InnoDB COMMENT = '部门年度主题表（DWS）';

-- ---------- 中间表 1：部门 × 年份的净变化 ----------------------------------
DROP TEMPORARY TABLE IF EXISTS tmp_dept_delta;
CREATE TEMPORARY TABLE tmp_dept_delta (
    dept_no CHAR(4) NOT NULL,
    year_no SMALLINT NOT NULL,
    delta   INT      NOT NULL,
    PRIMARY KEY (dept_no, year_no)
) ENGINE = InnoDB;

INSERT INTO tmp_dept_delta (dept_no, year_no, delta)
SELECT dept_no, y, SUM(delta)
FROM (
    SELECT dept_no, YEAR(from_date) AS y, 1 AS delta FROM dwd_dept_emp
    UNION ALL
    SELECT dept_no, YEAR(to_date)   AS y, -1 AS delta FROM dwd_dept_emp WHERE is_current = 0
) e
GROUP BY dept_no, y;

-- ---------- 中间表 2：部门 × 年份的年末存量（窗口累加）---------------------
DROP TEMPORARY TABLE IF EXISTS tmp_dept_headcount;
CREATE TEMPORARY TABLE tmp_dept_headcount (
    dept_no CHAR(4) NOT NULL,
    year_no SMALLINT NOT NULL,
    headcount_eoy INT NOT NULL,
    PRIMARY KEY (dept_no, year_no)
) ENGINE = InnoDB;

INSERT INTO tmp_dept_headcount (dept_no, year_no, headcount_eoy)
SELECT s.dept_no, s.year_no,
       SUM(COALESCE(d.delta, 0)) OVER (
           PARTITION BY s.dept_no ORDER BY s.year_no
           ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
FROM (SELECT dd.dept_no, y.year_no FROM departments dd CROSS JOIN dim_year y) s
LEFT JOIN tmp_dept_delta d ON d.dept_no = s.dept_no AND d.year_no = s.year_no;

-- ---------- 中间表 3/4/5：入职、离职、薪酬 ---------------------------------
-- 为什么都落成物理中间表：INSERT ... SELECT 里挂派生表时，MariaDB 会对派生表重复求值，
-- 实测同一条 SQL 单独 SELECT 只要 0.3 秒，包进 INSERT 却要 27 秒。

DROP TEMPORARY TABLE IF EXISTS tmp_dept_hires;
CREATE TEMPORARY TABLE tmp_dept_hires (
    dept_no CHAR(4) NOT NULL, year_no SMALLINT NOT NULL, cnt INT NOT NULL,
    PRIMARY KEY (dept_no, year_no)) ENGINE = InnoDB;

INSERT INTO tmp_dept_hires (dept_no, year_no, cnt)
SELECT de.dept_no, YEAR(de.from_date), COUNT(*)
FROM dwd_dept_emp de
GROUP BY de.dept_no, YEAR(de.from_date);

DROP TEMPORARY TABLE IF EXISTS tmp_dept_leavers;
CREATE TEMPORARY TABLE tmp_dept_leavers (
    dept_no CHAR(4) NOT NULL, year_no SMALLINT NOT NULL, cnt INT NOT NULL,
    PRIMARY KEY (dept_no, year_no)) ENGINE = InnoDB;

INSERT INTO tmp_dept_leavers (dept_no, year_no, cnt)
SELECT de.dept_no, YEAR(de.to_date), COUNT(*)
FROM dwd_dept_emp de
WHERE de.is_current = 0
GROUP BY de.dept_no, YEAR(de.to_date);

DROP TEMPORARY TABLE IF EXISTS tmp_dept_salary;
CREATE TEMPORARY TABLE tmp_dept_salary (
    dept_no CHAR(4) NOT NULL, year_no SMALLINT NOT NULL,
    avg_salary DECIMAL(12,2) NULL, total_salary BIGINT NULL,
    PRIMARY KEY (dept_no, year_no)) ENGINE = InnoDB;

INSERT INTO tmp_dept_salary (dept_no, year_no, avg_salary, total_salary)
SELECT de.dept_no, sl.salary_year, AVG(sl.salary), SUM(sl.salary)
FROM dwd_salary sl
JOIN dwd_dept_emp de ON de.emp_no = sl.emp_no AND de.is_current = 1
WHERE sl.is_current = 1
GROUP BY de.dept_no, sl.salary_year;

-- ---------- 主表：存量 + 流量 + 薪酬 --------------------------------------
INSERT INTO dws_dept_year
SELECT y.year_no, d.dept_no, d.dept_name,
       GREATEST(COALESCE(hc.headcount_eoy, 0), 0)                     AS headcount_eoy,
       COALESCE(h.cnt, 0)                                             AS hires,
       COALESCE(l.cnt, 0)                                             AS leavers,
       s.avg_salary,
       s.total_salary,
       CASE WHEN GREATEST(COALESCE(hc.headcount_eoy, 0), 0) + COALESCE(l.cnt, 0) = 0 THEN NULL
            ELSE ROUND(COALESCE(l.cnt, 0)
                       / (GREATEST(COALESCE(hc.headcount_eoy, 0), 0) + COALESCE(l.cnt, 0)), 4)
       END                                                            AS turnover_rate
FROM dim_year y
CROSS JOIN departments d
LEFT JOIN tmp_dept_headcount hc ON hc.year_no = y.year_no AND hc.dept_no = d.dept_no
LEFT JOIN tmp_dept_hires     h  ON h.year_no  = y.year_no AND h.dept_no  = d.dept_no
LEFT JOIN tmp_dept_leavers   l  ON l.year_no  = y.year_no AND l.dept_no  = d.dept_no
LEFT JOIN tmp_dept_salary    s  ON s.year_no  = y.year_no AND s.dept_no  = d.dept_no;

SELECT year_no, SUM(headcount_eoy) AS total_headcount, SUM(hires) AS hires, SUM(leavers) AS leavers
FROM dws_dept_year GROUP BY year_no ORDER BY year_no;
