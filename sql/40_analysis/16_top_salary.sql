-- @title: 高薪 Top20（含职位与司龄）
-- @desc: 这类 ORDER BY ... LIMIT 查询是索引优化的典型受益者（见性能优化章节）
SELECT e.emp_no AS 员工编号,
       e.dept_name AS 部门,
       e.title AS 职位,
       e.gender AS 性别,
       e.tenure_years AS 司龄,
       e.salary AS 年薪,
       ROUND(e.salary / (SELECT AVG(salary) FROM dwd_employee WHERE salary IS NOT NULL) , 2) AS 相对均值倍数
FROM dwd_employee e
WHERE e.salary IS NOT NULL
ORDER BY e.salary DESC
LIMIT 20;
