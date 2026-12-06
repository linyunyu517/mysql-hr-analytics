-- @expect_empty: true
-- @title: 指标合理性：比例在 0-1、金额非负、人数非负
SELECT metric_code, metric_value
FROM ads_kpi
WHERE metric_value IS NULL
   OR (metric_code IN ('female_ratio', 'promotion_rate') AND (metric_value < 0 OR metric_value > 1))
   OR (metric_code IN ('avg_salary_current', 'median_salary_current', 'manager_span', 'avg_tenure_years', 'avg_age_years', 'total_employees', 'active_employees', 'departments', 'data_year_range') AND metric_value < 0);
