-- ============================================================
-- ADS 层：全局指标卡（一行一个指标，长表结构便于 BI 直接消费）
-- 为什么用长表：指标口径要跟着指标走，下游不需要理解业务表结构
-- ============================================================

DROP TABLE IF EXISTS ads_kpi;

CREATE TABLE ads_kpi (
    metric_code   VARCHAR(40)   NOT NULL COMMENT '指标编码（英文，稳定）',
    metric_name   VARCHAR(60)   NOT NULL COMMENT '指标中文名',
    metric_value  DECIMAL(18,4) NULL,
    unit          VARCHAR(16)   NULL,
    definition    VARCHAR(255)  NULL COMMENT '口径说明',
    PRIMARY KEY (metric_code)
) ENGINE = InnoDB COMMENT = '全局指标卡（ADS）';

INSERT INTO ads_kpi (metric_code, metric_name, metric_value, unit, definition)
SELECT 'total_employees', '员工总数', COUNT(*), '人', 'employees 表全量人数'
FROM dwd_employee
UNION ALL
SELECT 'active_employees', '在职人数', SUM(is_active), '人', 'dept_emp 中无离职记录（to_date=9999-01-01）'
FROM dwd_employee
UNION ALL
SELECT 'departments', '部门数', COUNT(*), '个', 'departments 表'
FROM departments
UNION ALL
SELECT 'avg_tenure_years', '平均司龄', ROUND(AVG(tenure_years), 2), '年', '(快照日 - 入职日) 的均值'
FROM dwd_employee
UNION ALL
SELECT 'avg_age_years', '平均年龄', ROUND(AVG(age_years), 2), '岁', '(快照日 - 出生日) 的均值'
FROM dwd_employee
UNION ALL
SELECT 'avg_salary_current', '现任平均年薪', ROUND(AVG(salary), 2), '美元', '在职员工的当前年薪均值'
FROM dwd_employee WHERE salary IS NOT NULL
UNION ALL
SELECT 'median_salary_current', '现任年薪中位数',
       (SELECT AVG(salary) FROM (
           SELECT salary,
                  ROW_NUMBER() OVER (ORDER BY salary) AS rn,
                  COUNT(*) OVER () AS cnt
           FROM dwd_employee WHERE salary IS NOT NULL
       ) t WHERE rn IN (FLOOR((cnt + 1) / 2), CEIL((cnt + 1) / 2))),
       '美元', '中位数（MySQL 无 median 函数，用 ROW_NUMBER 取中间行）'
UNION ALL
SELECT 'female_ratio', '女性占比', ROUND(AVG(gender = '女'), 4), '比例', '女性员工 / 全体员工'
FROM dwd_employee
UNION ALL
SELECT 'promotion_rate', '晋升率（有职位变更）', ROUND(AVG(title_changes > 1), 4), '比例', '曾发生过 title 变更的员工占比'
FROM (SELECT emp_no, COUNT(*) AS title_changes FROM dwd_title GROUP BY emp_no) t
UNION ALL
SELECT 'manager_span', '管理跨度（人均下属）',
       ROUND((SELECT COUNT(*) FROM dwd_employee WHERE is_active = 1)
             / NULLIF((SELECT COUNT(DISTINCT emp_no) FROM dept_manager WHERE to_date = '9999-01-01'), 0), 2),
       '人/经理', '在职人数 / 现任经理数'
UNION ALL
SELECT 'data_year_range', '数据覆盖年限',
       (SELECT MAX(year_no) - MIN(year_no) + 1 FROM dim_year), '年', '入职日期覆盖的年份跨度'
FROM DUAL;

SELECT metric_code, metric_name, metric_value, unit FROM ads_kpi ORDER BY metric_code;
