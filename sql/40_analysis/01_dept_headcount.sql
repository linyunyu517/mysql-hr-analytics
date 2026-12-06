-- @title: 各部门人员规模与结构
-- @desc: 用 ADS 宽表看部门人数、女性占比、平均年龄/司龄，回答"组织是什么样"
SELECT dept_name AS 部门,
       headcount AS 在职人数,
       ROUND(female_ratio * 100, 1) AS 女性占比_pct,
       avg_age AS 平均年龄,
       avg_tenure AS 平均司龄,
       title_cnt AS 职位种类
FROM ads_dept_snapshot
ORDER BY 在职人数 DESC;
