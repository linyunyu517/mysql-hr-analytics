"""MySQL 人力资源数据分析（HR Analytics）.

一个可复现的 MySQL 分析工程：
    ODS（原始库） → DWD（明细清洗） → DWS（主题聚合） → ADS（指标应用）
    再叠加 20+ 分析 SQL、性能优化实验、数据质量断言与自动报告。

模块
----
db          连接管理、语句执行、计时与耗时统计
etl         按目录顺序执行建模 SQL（DWD/DWS/ADS）
analysis    执行分析 SQL 并导出结果
perf        索引/分区/汇总表的优化实验（before/after + EXPLAIN）
quality     数据质量断言
report      HTML / Markdown 报告
cli         命令行入口
"""

__version__ = "1.0.0"
