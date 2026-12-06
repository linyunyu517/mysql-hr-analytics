-- ============================================================
-- 事务与隔离级别：可复现的实验脚本（需两个会话配合）
-- 用法：会话 A 执行第一段，会话 B 执行第二段，观察现象
-- ============================================================

-- 准备：一张余额表
DROP TABLE IF EXISTS t_account;
CREATE TABLE t_account (
    id      INT PRIMARY KEY,
    owner   VARCHAR(20) NOT NULL,
    balance DECIMAL(12,2) NOT NULL,
    version INT NOT NULL DEFAULT 0
) ENGINE = InnoDB;

INSERT INTO t_account VALUES (1, 'alice', 1000.00, 0), (2, 'bob', 1000.00, 0);

-- ---------- 会话 A ----------
-- SET SESSION TRANSACTION ISOLATION LEVEL REPEATABLE READ;
-- START TRANSACTION;
-- SELECT balance FROM t_account WHERE id = 1;   -- 1000
-- （此时到会话 B 执行转账并提交）
-- SELECT balance FROM t_account WHERE id = 1;   -- 仍是 1000（可重复读）
-- COMMIT;
-- SELECT balance FROM t_account WHERE id = 1;   -- 900（事务结束后才看到新值）

-- ---------- 会话 B ----------
-- UPDATE t_account SET balance = balance - 100 WHERE id = 1 AND balance >= 100;

-- ---------- 悲观锁 vs 乐观锁 ----------
-- 悲观锁：SELECT ... FOR UPDATE 会阻塞会话 B 的更新
-- 乐观锁：UPDATE ... WHERE version = 0，看 affected_rows 是否为 0 判断冲突

-- 单条 UPDATE 的原子性演示（余额不变量：转出总额 = 转入总额）
START TRANSACTION;
UPDATE t_account SET balance = balance - 100 WHERE id = 1;
UPDATE t_account SET balance = balance + 100 WHERE id = 2;
COMMIT;

SELECT id, owner, balance FROM t_account ORDER BY id;
