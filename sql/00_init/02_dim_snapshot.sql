-- ============================================================
-- 维度：数据快照日
--
-- 为什么必须固定：所有"司龄 / 年龄 / 在职时长 / 距上次调薪"都以它为锚点，
--   如果各查询各自用 CURDATE()，今天跑和明天跑会得到不同的结果，无法复现。
--
-- 取数口径：不是只看 hire_date，而是取"所有事实表里出现过的最晚日期"。
--   样例库里 hire_date 最晚到 2000-01-28，但薪资/职位记录一直记到 2002-08-01，
--   说明这份快照的真实截止日约为 2002-08-01。
--   如果只按 hire_date 取，会把 2 万多条在职员工的司龄少算 2.5 年，
--   也会让"未来日期"校验误报 62 万条。
-- ============================================================

DROP TABLE IF EXISTS dim_snapshot;

CREATE TABLE dim_snapshot (
    snapshot_date DATE NOT NULL,
    source        VARCHAR(128) NOT NULL COMMENT '快照口径说明',
    updated_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE = InnoDB COMMENT = '数据快照日（所有时效类指标的锚点）';

INSERT INTO dim_snapshot (snapshot_date, source)
SELECT GREATEST(
           (SELECT MAX(hire_date)  FROM employees),
           (SELECT MAX(from_date)  FROM salaries),
           (SELECT MAX(from_date)  FROM dept_emp),
           (SELECT MAX(from_date)  FROM titles)
       ),
       'max(hire_date, salaries.from_date, dept_emp.from_date, titles.from_date)';

SELECT * FROM dim_snapshot;
