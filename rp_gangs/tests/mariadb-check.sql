DELIMITER //
CREATE PROCEDURE assert_true(IN passed BOOLEAN)
BEGIN
    IF passed IS NULL OR NOT passed THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Gang integration assertion failed';
    END IF;
END//

CREATE PROCEDURE duplicate_claim()
BEGIN
    DECLARE duplicate_found BOOLEAN DEFAULT FALSE;
    DECLARE CONTINUE HANDLER FOR 1062 SET duplicate_found = TRUE;
    START TRANSACTION;
    UPDATE gang_gangs SET balance = balance + 125 WHERE id = 1;
    INSERT INTO gang_weeklies (gang_id, week_start, claimed_at) VALUES (1, 2000, 2100);
    ROLLBACK;
    CALL assert_true(duplicate_found);
END//

CREATE PROCEDURE mismatched_rank()
BEGIN
    DECLARE bad_rank BOOLEAN DEFAULT FALSE;
    DECLARE CONTINUE HANDLER FOR 1452 SET bad_rank = TRUE;
    INSERT INTO gang_members (character_id, gang_id, rank_id, display_name, joined_at, last_seen)
    VALUES (3, 1, 2, 'Third Character', 2000, 2000);
    CALL assert_true(bad_rank);
END//
DELIMITER ;

START TRANSACTION;
INSERT INTO gang_gangs (name, tag, description, color, secondary, logo, founder_id, leader_id, status, created_at) VALUES
    ('Port Crew', 'PORT', 'First crew', '#102030', '#abcdef', 'shield', 1, 1, 'active', 2000),
    ('Desert Crew', 'DST', 'Second crew', '#102030', '#abcdef', 'shield', 2, 2, 'active', 2000);
INSERT INTO gang_ranks (gang_id, label, priority) VALUES (1, 'Recruit', 0), (2, 'Recruit', 0);
INSERT INTO gang_members (character_id, gang_id, display_name, joined_at, last_seen)
VALUES (1, 1, 'First Character', 2000, 2000), (2, 2, 'Second Character', 2000, 2000);
INSERT INTO gang_territories (district) VALUES ('docks');
COMMIT;

CALL mismatched_rank();
CALL assert_true((SELECT COUNT(*) = 2 FROM gang_members));

INSERT INTO gang_missions (gang_id, template, step_at, started_at, expires_at, state)
VALUES (1, 'delivery', 2000, 2000, 2900, 'active');
START TRANSACTION;
UPDATE gang_missions SET state = 'completed', ended_at = 2040 WHERE id = 1;
UPDATE gang_gangs SET balance = balance + 80, xp = 25, completed = 1 WHERE id = 1;
INSERT INTO gang_transactions (gang_id, actor_id, amount, kind, description, created_at)
VALUES (1, 1, 80, 'mission', 'delivery/1', 2040);
INSERT INTO gang_seasons (season, gang_id, xp) VALUES (1, 1, 25)
ON DUPLICATE KEY UPDATE xp = LEAST(xp + VALUES(xp), 1000000000);
INSERT INTO gang_weeklies (gang_id, week_start, claimed_at) VALUES (1, 2000, 2100);
COMMIT;

CALL duplicate_claim();
CALL assert_true((SELECT balance = 80 FROM gang_gangs WHERE id = 1));
CALL assert_true((SELECT state = 'completed' FROM gang_missions WHERE id = 1));
CALL assert_true((SELECT SUM(amount) = 80 FROM gang_transactions WHERE gang_id = 1));
CALL assert_true((SELECT xp = 25 FROM gang_seasons WHERE gang_id = 1 AND season = 1));

START TRANSACTION;
UPDATE gang_gangs SET balance = balance + (-20) WHERE id = 1;
INSERT INTO gang_transactions (gang_id, actor_id, amount, kind, description, created_at)
VALUES (1, 1, -20, 'business_upkeep', 'depot', 2110);
COMMIT;
CALL assert_true((SELECT balance = 60 FROM gang_gangs WHERE id = 1));
CALL assert_true((SELECT SUM(amount) = 60 FROM gang_transactions WHERE gang_id = 1));

START TRANSACTION;
UPDATE gang_gangs SET balance = balance + (-25), reserve = reserve + 25 WHERE id = 1;
INSERT INTO gang_transactions (gang_id, actor_id, amount, account, kind, description, created_at)
VALUES (1, 1, -25, 'operating', 'reserve_move', 'internal', 2140), (1, 1, 25, 'reserve', 'reserve_move', 'internal', 2140);
COMMIT;
CALL assert_true((SELECT balance = 35 AND reserve = 25 FROM gang_gangs WHERE id = 1));
CALL assert_true((SELECT SUM(amount) = 60 FROM gang_transactions WHERE gang_id = 1));

INSERT INTO gang_businesses (business, gang_id, last_settled) VALUES ('depot', 1, 2000);
CALL assert_true((SELECT stock = 0 AND enabled = 1 FROM gang_businesses WHERE business = 'depot'));

SELECT 'MariaDB smoke test passed' AS result;
