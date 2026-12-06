-- ============================================================
-- 事件调度：定时刷新 ADS（需要 event_scheduler = ON）
-- 说明：本地演示默认关闭调度器，只创建事件定义；
--   生产上更常用调度系统（Airflow / DolphinScheduler / Azkaban）而非 MySQL Event，
--   这里保留是为了说明"MySQL 侧也能做轻量调度"。
-- ============================================================

SET GLOBAL event_scheduler = ON;

DROP EVENT IF EXISTS ev_refresh_ads_daily;

CREATE EVENT ev_refresh_ads_daily
ON SCHEDULE EVERY 1 DAY
STARTS CURRENT_TIMESTAMP + INTERVAL 1 MINUTE
DO CALL sp_refresh_ads();

SELECT event_name, status, interval_value, interval_field
FROM information_schema.events
WHERE event_schema = DATABASE();
