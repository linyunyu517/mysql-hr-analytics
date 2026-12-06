-- ============================================================
-- 自定义函数：薪资分档（DETERMINISTIC + READS SQL DATA）
-- 面试点：函数会在每行调用一次，2.8M 行就是 2.8M 次调用 →
--   能用 CASE WHEN 内联就不要用自定义函数（性能差一个数量级，见性能章节实测）
-- ============================================================

DROP FUNCTION IF EXISTS fn_salary_level;

CREATE FUNCTION fn_salary_level(p_salary INT)
RETURNS VARCHAR(8)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_level VARCHAR(8);
    IF p_salary IS NULL THEN
        SET v_level = '未知';
    ELSEIF p_salary < 50000 THEN
        SET v_level = 'L1';
    ELSEIF p_salary < 70000 THEN
        SET v_level = 'L2';
    ELSEIF p_salary < 90000 THEN
        SET v_level = 'L3';
    ELSEIF p_salary < 110000 THEN
        SET v_level = 'L4';
    ELSE
        SET v_level = 'L5';
    END IF;
    RETURN v_level;
END;

SELECT fn_salary_level(45000) AS l1,
       fn_salary_level(65000) AS l2,
       fn_salary_level(95000) AS l3,
       fn_salary_level(150000) AS l4;
