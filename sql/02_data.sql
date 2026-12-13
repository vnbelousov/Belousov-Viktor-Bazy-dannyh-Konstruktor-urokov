-- Вымышленные ученики и преподаватели. Скрипт рассчитан на пустые таблицы.
BEGIN;
SET LOCAL search_path = school;

INSERT INTO teachers (full_name, email) VALUES
    ('Мария Лапина', 'm.lapina@example.org'),
    ('Олег Серов', 'o.serov@example.org');

INSERT INTO students (full_name, email) VALUES
    ('Анна Соколова', 'anna@example.org'),
    ('Лев Громов',   'lev@example.org'),
    ('Софья Антонова', 'sofia@example.org'),
    ('Артём Осин',   'artem@example.org'),
    ('Дарья Лебедева', 'daria@example.org'),
    ('Михаил Крылов', 'mikhail@example.org'),
    ('Кира Орлова',  'kira@example.org'),
    ('Ян Фомин',     'yan@example.org');

INSERT INTO courses (teacher_id, title) VALUES
    (1, 'Английский A1'), (2, 'Английский для поездок');

INSERT INTO modules (course_id, position, title) VALUES
    (1, 1, 'Мой день'), (1, 2, 'В городе'), (2, 1, 'В дороге');

INSERT INTO lessons (module_id, position, title) VALUES
    (1, 1, 'A morning with Ben'),
    (1, 2, 'After school'),
    (2, 1, 'Around town'),
    (3, 1, 'At the station');

INSERT INTO blocks (lesson_id, position, kind, body, media_url) VALUES
    (1, 1, 'text', 'Посмотри на часы и прослушай запись. Выбери ответы и впиши по одному слову в каждый пропуск.', NULL),
    (1, 2, 'image', 'Ben gets up at this time.', 'media/clock.svg'),
    (1, 3, 'choice', 'What time does Ben get up?', NULL),
    (1, 4, 'gap', 'Ben ___ (have) breakfast at eight.', NULL),
    (1, 5, 'audio', 'Послушай, как Бен добирается до работы.', 'media/ben.wav'),
    (1, 6, 'choice', 'How does Ben get to the station?', NULL),
    (1, 7, 'gap', 'What does Ben do on the train? He ___.', NULL),
    (2, 1, 'text', 'Миа рассказывает, чем занимается после школы. Выбери форму глагола или заполни пропуск.', NULL),
    (2, 2, 'choice', 'Mia ___ tennis on Fridays.', NULL),
    (2, 3, 'gap', 'She ___ (go) home by bus.', NULL),
    (2, 4, 'gap', 'She ___ (not like) running.', NULL),
    (3, 1, 'text', 'От библиотеки до музея. Подбери слова, чтобы объяснить дорогу.', NULL),
    (3, 2, 'choice', 'The museum is next ___ the library.', NULL),
    (3, 3, 'gap', 'Go ___ (прямо) for two blocks.', NULL),
    (4, 1, 'text', 'You are at a railway station. Ask about your train.', NULL),
    (4, 2, 'gap', 'Which ___ (платформа) does my train leave from?', NULL),
    (4, 3, 'choice', 'A ticket for a trip there and back is a ___ ticket.', NULL);

INSERT INTO variants (block_id, variant_no, label, is_correct) VALUES
    (3, 1, 'At half past six.', false), (3, 2, 'At half past seven.', true), (3, 3, 'At seven.', false),
    (4, 1, 'has', true),
    (6, 1, 'On foot', true), (6, 2, 'By bus', false), (6, 3, 'By bike', false),
    (7, 1, 'reads', true),
    (9, 1, 'play', false), (9, 2, 'plays', true), (9, 3, 'playing', false),
    (10, 1, 'goes', true),
    (11, 1, 'does not like', true), (11, 2, 'doesn''t like', true),
    (13, 1, 'by', false), (13, 2, 'from', false), (13, 3, 'to', true),
    (14, 1, 'straight', true),
    (16, 1, 'platform', true),
    (17, 1, 'single', false), (17, 2, 'return', true), (17, 3, 'local', false);

INSERT INTO assignments (student_id, lesson_id, assigned_at, due_at) VALUES
    (1, 1, '2026-10-09 12:00', '2026-10-12 18:00'),
    (2, 1, '2026-10-09 13:00', '2026-10-13 20:00'),
    (3, 1, '2026-10-10 10:00', '2026-10-14 19:00'),
    (4, 1, '2026-10-10 11:00', '2026-10-15 20:00'),
    (5, 1, '2026-10-11 12:00', '2026-10-16 19:00'),
    (6, 1, '2026-10-12 10:00', '2026-10-17 18:00'),
    (7, 1, '2026-10-13 10:00', '2026-10-18 16:00'),
    (8, 1, '2026-10-14 10:00', '2026-10-20 19:00'),
    (1, 2, '2026-10-14 10:00', '2026-10-19 19:00'),
    (2, 2, '2026-10-16 12:00', '2026-10-20 20:00'),
    (3, 2, '2026-10-17 10:00', '2026-10-21 20:00'),
    (1, 3, '2026-10-19 12:00', '2026-10-23 19:00'),
    (2, 3, '2026-10-20 16:00', '2026-10-24 19:00'),
    (3, 4, '2026-10-16 13:00', '2026-10-19 19:00'),
    (4, 4, '2026-10-17 14:00', '2026-10-21 19:00');

-- В первой попытке пропущен вопрос № 7.
DO $$
BEGIN
    PERFORM submit_work(1, '{"3":"At half past seven.","4":"have","6":"By bus"}', '2026-10-10 15:10');
    PERFORM submit_work(1, '{"3":"At half past seven.","4":"has","6":"On foot","7":"read"}', '2026-10-11 14:30');
    PERFORM submit_work(1, '{"3":"At half past seven.","4":"has","6":"On foot","7":"reads"}', '2026-10-12 16:20');
    PERFORM submit_work(2, '{"3":"At seven.","4":"has","6":"On foot","7":"read"}', '2026-10-13 19:10');
    PERFORM submit_work(2, '{"3":"At half past seven.","4":"has","6":"On foot","7":"reads"}', '2026-10-14 09:00');
    PERFORM submit_work(3, '{"3":"At half past seven.","4":"has","6":"On foot","7":"read"}', '2026-10-15 09:10');
    PERFORM submit_work(3, '{"3":"At half past seven.","4":"has","6":"On foot","7":"reads"}', '2026-10-15 10:05');
    PERFORM submit_work(4, '{"3":"At half past seven.","4":"have","6":"On foot","7":"reads"}', '2026-10-15 20:00');
    PERFORM submit_work(5, '{"3":"At half past seven.","4":"has","6":"By bus","7":"reads"}', '2026-10-16 18:40');
    PERFORM submit_work(9, '{"9":"plays","10":"go","11":"does not like"}', '2026-10-17 13:20');
    PERFORM submit_work(9, '{"9":"plays","10":"goes","11":"doesn''t like"}', '2026-10-18 14:10');
    PERFORM submit_work(10, '{"9":"play","10":"goes"}', '2026-10-19 09:15');
    PERFORM submit_work(11, '{"9":"plays","10":"goes","11":"does not like"}', '2026-10-20 18:40');
    PERFORM submit_work(12, '{"13":"to","14":" Straight "}', '2026-10-21 19:00');
    PERFORM submit_work(13, '{"13":"by","14":"straight"}', '2026-10-24 16:20');
    PERFORM submit_work(14, '{"16":"station","17":"return"}', '2026-10-18 15:40');
    PERFORM submit_work(14, '{"16":"platform","17":"return"}', '2026-10-19 18:20');
    PERFORM submit_work(15, '{"16":"platform","17":"single"}', '2026-10-22 08:10');
END;
$$;

-- Черновик для проверки отчёта о сроках сдачи.
WITH draft AS (
    INSERT INTO attempts (assignment_id) VALUES (6) RETURNING attempt_id
)
INSERT INTO answers (attempt_id, block_id, response)
SELECT attempt_id, 3, 'At seven.' FROM draft;
COMMIT;
