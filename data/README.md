# data 目录说明

本项目**不携带原始数据**（约 170MB），请按 docs/06-复现指南.md 从
[datacharmer/test_db](https://github.com/datacharmer/test_db) 下载后导入。

需要的文件（8 个）：

| 文件 | 大小 | 内容 |
|---|---|---|
| employees.sql | 4 KB | 官方建库脚本（表结构参考） |
| load_employees.dump | 17 MB | 300,024 行员工 |
| load_departments.dump | 0.2 KB | 9 个部门 |
| load_dept_emp.dump | 14 MB | 331,603 行任职区间 |
| load_dept_manager.dump | 1 KB | 24 行经理任职 |
| load_titles.dump | 21 MB | 443,308 行职位历史 |
| load_salaries1~3.dump | 38 MB × 3 | 2,844,047 行薪资流水 |

导入后的库结构见 docs/01-数据字典.md；导入命令见 docs/06-复现指南.md 第三节。
