# hr-analytics · MySQL 人力资源数据分析

> 把 GitHub 上最经典的教学库 [datacharmer/test_db](https://github.com/datacharmer/test_db)（employees 样例库，4.4k stars）
> 改造成一个**能写进简历、也能被追问到底**的 MySQL 分析项目：
> ODS→DWD→DWS→ADS 分层建模 + 26 条业务分析 SQL + 7 组性能优化实验 + 数据质量断言 + 一键报告。

![MySQL](https://img.shields.io/badge/MySQL-8.0%20%E8%AF%AD%E6%B3%95-4479A1?logo=mysql&logoColor=white)
![MariaDB](https://img.shields.io/badge/verified%20on-MariaDB%2011.4-003545)
![rows](https://img.shields.io/badge/rows-3.9M-informational)
![tests](https://img.shields.io/badge/pytest-27%20passed-brightgreen)

---

## 一、项目做了什么（一句话）

原始库只是 6 张表 + 一堆没有索引的明细数据；本项目把它变成一套**可复现的分析工程**：
清洗进 DWD、聚合出 DWS、指标落 ADS，再叠加 26 个分析主题、7 个性能实验、7 条质量断言与自动报告。

---

## 二、数据规模与分层

| 层 | 表 | 行数 | 说明 |
|---|---|---|---|
| ODS | employees / salaries / dept_emp / titles / departments / dept_manager | 300,024 / 2,844,047 / 331,603 / 443,308 / 9 / 24 | 原库原样保留，作为优化前基线 |
| DWD | dwd_employee / dwd_salary / dwd_dept_emp / dwd_title | 300,024 / 2,835,591 / 330,719 / 441,754 | 清洗 + 派生列 + 索引 |
| DWS | dws_dept_year / dws_title_band / dws_gender_gap / dws_salary_raise | 153 / 7 / 7 / 2,836,473 | 主题聚合与预计算 |
| ADS | ads_kpi / ads_dept_snapshot / ads_hire_trend | 11 / 9 / 16 | 指标卡与宽表 |

```
ODS  原始明细（3.9M 行）
 ├─ DWD  清洗、去哨兵值、补派生列（性别中文化、司龄、在职标记）
 ├─ DWS  部门年度 / 职位薪酬带 / 性别差 / 调薪序列
 └─ ADS  KPI 指标卡、部门快照、招聘趋势
```

---

## 三、关键结论（都能在 `outputs/report.html` 里点开看）

| 结论 | 数字 |
|---|---|
| 部门人均年薪最高 / 最低 | Sales **88,853** vs Human Resources **63,922**（差 39%） |
| 现任年薪分位数 | P25 59,048 / P50 **69,805** / P75 82,546 / P90 96,089 |
| 薪酬总量最大的部门 | Development（41.5 亿美元），人数也最多（61,386） |
| 晋升 | 140,270 人有过职位变更，平均晋升间隔 **81 个月**（6.75 年），覆盖率 32.3% |
| 离职 vs 在职 | 离职者末次薪资 **61,577** vs 在职 72,012（低 14.5%），离职时司龄 6.9 年 vs 在职 12.0 年 |
| 性别薪酬差 | 0.11%，Welch **t = 1.126 < 1.96 → 不显著**（样例库为合成数据，同工同酬） |
| 部门流失率 | 3.0%-3.2%，部门间差异极小（合成数据特征） |
| 招聘趋势 | 1985-1986 建库高峰（3.5 万/年）后逐年递减，2018 年后基本停招 |

> 结论都是这份数据真实算出来的，包括"没什么差异"的结论——
> 一个分析报告敢写"这里没有显著差异"，比硬凑一个漂亮数字更可信。

---

## 四、关键点优化（7 组实验，全部实测）

### 4.1 SQL 与架构层（3 个真正影响项目质量的改写）

| 问题 | 原始写法 | 改写后 | 效果 |
|---|---|---|---|
| 存量指标算不出来 | 年份维度 JOIN 明细做区间重叠判断 | **事件累积法**（进入 +1 / 离开 -1 窗口求和） | **154 s → 0.3 s**，结果完全一致 |
| ETL 巨慢 | 一个 INSERT 里塞 6 个 CTE / 派生表 | 拆成物理中间表 + 轻量 JOIN | **146 s → 12 s** |
| 分析反复重算 | 每次分析都跑 2.84M 行的 LAG 窗口 | 物化成 `dws_salary_raise` | **33 s → 1.8 s（18×）** |

### 4.2 索引与执行计划层（同一数据、同一问题，只改一处）

| 场景 | 优化前 | 优化后 | 提速 | 优化手段 |
|---|---|---|---|---|
| Top-N 高薪 | 318.13 ms | 0.14 ms | **2220×** | salary 索引，避免 2.84M 行 filesort |
| 按年份筛选 | 239.58 ms | 20.05 ms | **11.9×** | 冗余 `salary_year` 列（函数包裹列会让索引失效） |
| 薪资区间筛选 | 213.97 ms | 2.00 ms | **106.8×** | 范围扫描替代全表扫描 |
| 按年扫描大表 | 272.21 ms | 32.08 ms | **8.5×** | RANGE 分区裁剪（18 个分区只扫 1 个） |
| 部门薪酬排名 | 1008.68 ms | 0.20 ms | **5143×** | 预聚合宽表替代 3 表 join |
| 调薪分布 | 31,366.78 ms | 1,507.27 ms | **20.8×** | 窗口函数物化 |
| 自定义函数 vs 内联 CASE | 6,047.35 ms | 301.00 ms | **20.1×** | 去掉 2.84M 次 UDF 调用 |

> 完整执行计划（type / key / partitions / Extra）在报告第六章，每一条都能复现。

### 4.3 工程规范层

- **幂等 ETL**：21 个步骤按目录顺序执行，DROP+CREATE 保证可重跑
- **质量断言**：7 条 SQL 断言（行数对账、主键唯一、时间合理性、孤儿记录、现任唯一、ADS 对账、指标合理性），实测量化进报告
- **口径可追溯**：`dim_snapshot` 固化快照日（踩过的坑：只取 hire_date 会让 62 万条"未来日期"误报）
- **一键报告**：HTML + Markdown，含全部 26 个分析结果、4 张图、性能对比与执行计划
- **27 个 pytest**：纯函数、数据库契约、分析 SQL 契约、质量门禁

---

## 五、快速开始

```bash
# 1) 准备一个 MySQL 8 / MariaDB 11 实例（本地端口 3399，见 docs/06 复现指南）
# 2) 导入 ODS（官方 dump，约 170MB，一次导入约 11 秒）
# 3) 跑流水线
pip install -r requirements.txt
python run.py etl        # 建库、DWD/DWS/ADS、视图/函数/存储过程（约 2 分钟）
python run.py analysis   # 26 个分析主题（约 20 秒）
python run.py perf       # 7 组性能实验（约 40 秒，含 31 秒的慢查询对照组）
python run.py quality    # 7 条质量断言
python run.py report     # 生成 outputs/report.html
pytest -q                # 27 个用例
```

产物：`outputs/report.html`（报告）、`outputs/figures/*.png`（4 张图）、
`outputs/results/*.csv`（26 个分析结果 + 性能与质量明细）。

---

## 六、目录结构

```
mysql-hr-analytics/
├─ config/db.yaml                 # 连接与运行参数（唯一配置入口）
├─ sql/
│  ├─ 00_init/                    # ODS 建表 + 维度（快照日、年份）+ 数据体检
│  ├─ 10_dwd/                     # 明细层：清洗、派生、索引
│  ├─ 20_dws/                     # 主题层：部门年度、薪酬带宽、性别差、调薪序列
│  ├─ 30_ads/                     # 应用层：KPI、部门快照、招聘趋势
│  ├─ 40_analysis/                # 26 个分析主题（每条一个文件、带 @title/@desc）
│  ├─ 50_optimize/                # 优化实验的 DDL 与改写对照
│  ├─ 60_routines/                # 视图 / 函数 / 存储过程 / 事件 / 事务演示
│  └─ 70_test/                    # 7 条数据质量断言
├─ src/hr_analytics/              # db / etl / analysis / perf / quality / report / viz / cli
├─ tests/                         # 27 个 pytest
├─ outputs/                       # 报告、图表、CSV 结果
└─ docs/                          # 数据字典 / 指标体系 / 优化说明 / 简历 / 面试 / 复现
```

---

## 七、技术点清单（面试可讲）

- **SQL 能力**：窗口函数（ROW_NUMBER / RANK / PERCENT_RANK / LAG / FIRST_VALUE / LAST_VALUE）、
  递归 CTE（年份维度）、CTE 多级聚合、GROUP BY 派生表、UNION ALL 事件流
- **建模能力**：ODS/DWD/DWS/ADS 分层、维度表与事实表、SCD2 风格的任职区间、指标口径管理
- **性能优化**：执行计划解读、索引设计（单列/复合/覆盖）、分区裁剪、预聚合、UDF 开销、函数包裹列失效
- **数据库运维**：存储过程（事务 + EXIT HANDLER）、事件调度、视图、隔离级别与悲观/乐观锁
- **工程化**：Python 驱动批量执行、幂等 ETL、SQL 契约测试、质量门禁、自动报告

---

## 八、局限（面试主动说明，反而加分）

1. **数据是合成的**：employees 库为教学样例，性别/部门差异都很小，
   所以"性别薪酬差 0.11% 不显著""部门流失率都在 3%"是数据性质，不是分析失误；
   要证明分析能力，看的是**口径是否严谨、结论是否有证据**。
2. **没有真实时间序列**：快照截止 2002-08，无法做同比环比到"当前"。
3. **未做权限与审计**：生产环境还需账号分级、审计日志、慢查询平台（如 pt-query-digest）。
4. **分区表只在单机验证**：真实大数据量下还要考虑分区维护、冷热分离、读写分离。

---

## 九、来源

- 数据与表结构：[datacharmer/test_db](https://github.com/datacharmer/test_db)（CC BY-SA 3.0）
- 本项目在其之上完成了分层建模、分析体系、性能实验、质量断言与报告工程化
