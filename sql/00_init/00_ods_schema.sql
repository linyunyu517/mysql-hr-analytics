-- ============================================================
-- ODS 层：原始 schema（与 datacharmer/test_db 官方 dump 完全一致）
--
-- 为什么原样保留：
--   1) 它是"优化前"的基线，任何索引/分区改造都放在 DWD/DWS/ADS 层，
--      保证 before/after 对比是同一份数据、同一套查询；
--   2) 面试时可以清楚地说明"哪些是原始设计、哪些是我改的"。
--
-- 原始设计已知的不足（正是本项目要优化的地方）：
--   * salaries 2.84M 行只有 PK(emp_no, from_date)，没有 salary / to_date 索引
--     → ORDER BY salary DESC LIMIT n 必须全表排序
--   * dept_emp 只有 PK(emp_no, dept_no) + 外键自动索引(dept_no)
--     → "部门 + 时间区间"查询仍需大量回表
--   * 没有按时间分区，跨年查询必须全表扫描
--   * to_date = '9999-01-01' 作为"至今在职"的哨兵值，语义隐晦且易踩坑
--   * ENUM('M','F') 直接暴露英文缩写，下游每次都要翻译
--   * 无任何 DWS/ADS 汇总，每个报表都从 2.84M 行明细现算
-- ============================================================

CREATE TABLE IF NOT EXISTS employees (
    emp_no      INT           NOT NULL,
    birth_date  DATE          NOT NULL,
    first_name  VARCHAR(14)   NOT NULL,
    last_name   VARCHAR(16)   NOT NULL,
    gender      ENUM('M','F') NOT NULL,
    hire_date   DATE          NOT NULL,
    PRIMARY KEY (emp_no)
) ENGINE = InnoDB COMMENT = '员工主表（ODS 原始表）';

CREATE TABLE IF NOT EXISTS departments (
    dept_no     CHAR(4)       NOT NULL,
    dept_name   VARCHAR(40)   NOT NULL,
    PRIMARY KEY (dept_no),
    UNIQUE KEY uk_dept_name (dept_name)
) ENGINE = InnoDB COMMENT = '部门维表（ODS 原始表）';

CREATE TABLE IF NOT EXISTS dept_manager (
    emp_no      INT           NOT NULL,
    dept_no     CHAR(4)       NOT NULL,
    from_date   DATE          NOT NULL,
    to_date     DATE          NOT NULL,
    PRIMARY KEY (emp_no, dept_no),
    KEY idx_dept_no (dept_no)
) ENGINE = InnoDB COMMENT = '部门经理任职（ODS 原始表）';

CREATE TABLE IF NOT EXISTS dept_emp (
    emp_no      INT           NOT NULL,
    dept_no     CHAR(4)       NOT NULL,
    from_date   DATE          NOT NULL,
    to_date     DATE          NOT NULL,
    PRIMARY KEY (emp_no, dept_no),
    KEY idx_dept_no (dept_no)
) ENGINE = InnoDB COMMENT = '员工部门任职区间（ODS 原始表）';

CREATE TABLE IF NOT EXISTS titles (
    emp_no      INT           NOT NULL,
    title       VARCHAR(50)   NOT NULL,
    from_date   DATE          NOT NULL,
    to_date     DATE          NULL,
    PRIMARY KEY (emp_no, title, from_date)
) ENGINE = InnoDB COMMENT = '职位历史（ODS 原始表）';

CREATE TABLE IF NOT EXISTS salaries (
    emp_no      INT           NOT NULL,
    salary      INT           NOT NULL,
    from_date   DATE          NOT NULL,
    to_date     DATE          NOT NULL,
    PRIMARY KEY (emp_no, from_date)
) ENGINE = InnoDB COMMENT = '薪资流水（ODS 原始表，2.84M 行）';

-- 说明：官方 schema 还带 FOREIGN KEY ... ON DELETE CASCADE。
-- 本地导入 400 万行时外键逐行校验会让导入慢 3-5 倍，
-- 因此这里用 idx_dept_no 显式索引替代外键的隐式索引，语义一致（详见 docs/02）。
