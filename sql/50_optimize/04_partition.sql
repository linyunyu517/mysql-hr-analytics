-- ============================================================
-- 优化点 4：大表按时间分区（分区裁剪）
-- 场景：按年份查询薪资流水（数据仓库最常见的"按时间切片"）
-- 原始 salaries 是单表 2.84M 行，任何时间范围查询都要扫全表
-- 优化：salaries_part 按 RANGE(YEAR(from_date)) 分区（18 个分区）
--   → WHERE from_date >= '1997-01-01' AND from_date < '1998-01-01'
--     只需扫描 p1997 一个分区（EXPLAIN 的 partitions 列可验证）
-- 注意：分区不是银弹——没有分区键的查询仍会扫全部分区，
--   所以分区键必须与分析型查询的过滤条件一致。
-- ============================================================

DROP TABLE IF EXISTS salaries_part;

CREATE TABLE salaries_part (
    emp_no    INT  NOT NULL,
    salary    INT  NOT NULL,
    from_date DATE NOT NULL,
    to_date   DATE NOT NULL,
    PRIMARY KEY (emp_no, from_date)
) ENGINE = InnoDB
PARTITION BY RANGE (YEAR(from_date)) (
    PARTITION p1985 VALUES LESS THAN (1986),
    PARTITION p1986 VALUES LESS THAN (1987),
    PARTITION p1987 VALUES LESS THAN (1988),
    PARTITION p1988 VALUES LESS THAN (1989),
    PARTITION p1989 VALUES LESS THAN (1990),
    PARTITION p1990 VALUES LESS THAN (1991),
    PARTITION p1991 VALUES LESS THAN (1992),
    PARTITION p1992 VALUES LESS THAN (1993),
    PARTITION p1993 VALUES LESS THAN (1994),
    PARTITION p1994 VALUES LESS THAN (1995),
    PARTITION p1995 VALUES LESS THAN (1996),
    PARTITION p1996 VALUES LESS THAN (1997),
    PARTITION p1997 VALUES LESS THAN (1998),
    PARTITION p1998 VALUES LESS THAN (1999),
    PARTITION p1999 VALUES LESS THAN (2000),
    PARTITION p2000 VALUES LESS THAN (2001),
    PARTITION p2001 VALUES LESS THAN (2002),
    PARTITION pmax  VALUES LESS THAN MAXVALUE
);

INSERT INTO salaries_part (emp_no, salary, from_date, to_date)
SELECT emp_no, salary, from_date, to_date FROM salaries;

SELECT partition_name, table_rows
FROM information_schema.partitions
WHERE table_schema = DATABASE() AND table_name = 'salaries_part'
ORDER BY partition_ordinal_position;
