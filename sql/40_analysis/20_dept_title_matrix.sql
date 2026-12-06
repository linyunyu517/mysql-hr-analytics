-- @title: 部门 × 职位 人员与薪酬矩阵
-- @desc: 交叉表是组织诊断的常用视角：哪个部门"高职位多但薪资低"
SELECT dept_name AS 部门,
       title AS 职位,
       COUNT(*) AS 人数,
       ROUND(AVG(salary), 0) AS 平均年薪,
       ROUND(AVG(tenure_years), 1) AS 平均司龄
FROM dwd_employee
WHERE is_active = 1 AND title IS NOT NULL AND salary IS NOT NULL
GROUP BY dept_name, title
HAVING COUNT(*) >= 50
ORDER BY 部门, 人数 DESC;
