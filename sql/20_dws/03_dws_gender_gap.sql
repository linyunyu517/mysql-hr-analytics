-- ============================================================
-- DWS 层：性别薪酬差（同工同酬分析）
-- 方法：在"职位"这一层做控制（title 是决定薪资的核心变量），
--      再全局对比未控制的原始差异，两者之差即为「结构性差异」的证据。
-- ============================================================

DROP TABLE IF EXISTS dws_gender_gap;

CREATE TABLE dws_gender_gap (
    title        VARCHAR(50)   NOT NULL,
    male_cnt     INT           NOT NULL,
    female_cnt   INT           NOT NULL,
    male_avg     DECIMAL(10,2) NULL,
    female_avg   DECIMAL(10,2) NULL,
    gap_amount   DECIMAL(10,2) NULL COMMENT '男性均值 - 女性均值',
    gap_pct      DECIMAL(8,4)  NULL COMMENT '差额 / 男性均值',
    PRIMARY KEY (title)
) ENGINE = InnoDB COMMENT = '职位内性别薪酬差（DWS）';

INSERT INTO dws_gender_gap
SELECT t.title,
       SUM(t.gender = '男') AS male_cnt,
       SUM(t.gender = '女') AS female_cnt,
       ROUND(AVG(CASE WHEN t.gender = '男' THEN t.salary END), 2) AS male_avg,
       ROUND(AVG(CASE WHEN t.gender = '女' THEN t.salary END), 2) AS female_avg,
       ROUND(AVG(CASE WHEN t.gender = '男' THEN t.salary END)
             - AVG(CASE WHEN t.gender = '女' THEN t.salary END), 2) AS gap_amount,
       ROUND((AVG(CASE WHEN t.gender = '男' THEN t.salary END)
             - AVG(CASE WHEN t.gender = '女' THEN t.salary END))
             / AVG(CASE WHEN t.gender = '男' THEN t.salary END), 4) AS gap_pct
FROM (
    SELECT e.gender, e.salary, e.title
    FROM dwd_employee e
    WHERE e.salary IS NOT NULL AND e.title IS NOT NULL AND e.is_active = 1
) t
GROUP BY t.title;

SELECT * FROM dws_gender_gap ORDER BY gap_pct DESC;
