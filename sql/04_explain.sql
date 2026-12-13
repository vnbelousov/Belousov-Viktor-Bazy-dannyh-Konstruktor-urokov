-- Сравниваем два плана второго запроса из 03_queries.sql на одном наборе данных.
-- Временные таблицы имеют приоритет только на время этой транзакции.
BEGIN;
SET LOCAL search_path = pg_temp, school;

CREATE TEMP TABLE students (LIKE school.students INCLUDING CONSTRAINTS);
CREATE TEMP TABLE assignments (LIKE school.assignments INCLUDING CONSTRAINTS);
CREATE TEMP TABLE attempts (LIKE school.attempts INCLUDING CONSTRAINTS);
ALTER TABLE pg_temp.students ADD PRIMARY KEY (student_id);
ALTER TABLE pg_temp.students ADD UNIQUE (email);
ALTER TABLE pg_temp.assignments ADD PRIMARY KEY (assignment_id);
ALTER TABLE pg_temp.assignments ADD UNIQUE (student_id, lesson_id);
ALTER TABLE pg_temp.attempts ADD PRIMARY KEY (attempt_id);
ALTER TABLE pg_temp.attempts ADD UNIQUE (assignment_id, submitted_at);
CREATE UNIQUE INDEX one_draft ON pg_temp.attempts (assignment_id) WHERE submitted_at IS NULL;

-- По четыре урока на ученика. Даты распределены по 2000 дням.
INSERT INTO pg_temp.students (student_id, full_name, email)
SELECT n, 'Ученик ' || n, 'u' || n || '@example.org'
FROM generate_series(1, 25000) AS g(n);

INSERT INTO pg_temp.assignments (assignment_id, student_id, lesson_id, assigned_at, due_at)
SELECT n, 1 + (n-1) / 4, 1 + (n-1) % 4, deadline - INTERVAL '4 days', deadline
FROM (
    SELECT n, TIMESTAMP '2026-10-18 18:00' - ((n-1) % 2000) * INTERVAL '1 day' AS deadline
    FROM generate_series(1, 100000) AS g(n)
) d;

-- В каждой группе из 50 заданий на одну дату 5 без попыток и 5 с черновиком.
INSERT INTO pg_temp.attempts (attempt_id, assignment_id, submitted_at)
SELECT assignment_id, assignment_id,
       CASE WHEN ((assignment_id - 1) / 2000) % 10 = 1 THEN NULL
            WHEN ((assignment_id - 1) / 2000) % 10 = 2 THEN due_at + INTERVAL '1 hour'
            ELSE due_at - INTERVAL '1 hour' END
FROM pg_temp.assignments
WHERE ((assignment_id - 1) / 2000) % 10 <> 0;

INSERT INTO pg_temp.attempts (attempt_id, assignment_id, submitted_at)
SELECT assignment_id + 100000, assignment_id, due_at + INTERVAL '2 hours'
FROM pg_temp.assignments
WHERE ((assignment_id - 1) / 2000) % 10 >= 6;

ANALYZE pg_temp.students;
ANALYZE pg_temp.assignments;
ANALYZE pg_temp.attempts;
ANALYZE school.lessons;

CREATE TEMP VIEW weekly_report AS
SELECT a.assignment_id, s.full_name AS student, l.title AS lesson, a.due_at,
       count(t.attempt_id) AS submitted, min(t.submitted_at) AS first_submission,
       CASE
           WHEN min(t.submitted_at) IS NULL THEN 'Не сдано'
           WHEN min(t.submitted_at) <= a.due_at THEN 'В срок'
           ELSE 'С опозданием'
       END AS status
FROM assignments a
INNER JOIN students s ON s.student_id = a.student_id
INNER JOIN lessons l ON l.lesson_id = a.lesson_id
LEFT JOIN attempts t ON t.assignment_id = a.assignment_id
                    AND t.submitted_at IS NOT NULL
                    AND t.submitted_at < TIMESTAMP '2026-10-19'
WHERE a.due_at >= TIMESTAMP '2026-10-12'
  AND a.due_at <  TIMESTAMP '2026-10-19'
GROUP BY a.assignment_id, s.full_name, l.title, a.due_at
ORDER BY a.due_at, a.assignment_id;

-- Сохраняем результат прогрева и проверяем его после создания индекса.
CREATE TEMP TABLE baseline AS SELECT * FROM weekly_report;
EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM weekly_report;

CREATE INDEX test_due_at ON pg_temp.assignments (due_at);
CREATE TEMP TABLE indexed AS SELECT * FROM weekly_report;
EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM weekly_report;

DO $$
BEGIN
    IF EXISTS ((TABLE baseline EXCEPT ALL TABLE indexed)
               UNION ALL
               (TABLE indexed EXCEPT ALL TABLE baseline)) THEN
        RAISE EXCEPTION 'После индекса результат изменился';
    END IF;
END;
$$;
SELECT count(*) AS assignments_in_week FROM baseline;
ROLLBACK;

-- В основной базе остаётся только индекс. Данные для замера не сохраняются.
CREATE INDEX IF NOT EXISTS idx_assignments_due_at ON school.assignments (due_at);
