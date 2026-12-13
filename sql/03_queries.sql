BEGIN;
SET LOCAL search_path = school;

-- 1. Ошибки и пропуски в первом уроке без учёта пересдач.
WITH first_submissions AS (
    SELECT DISTINCT ON (assignment_id) assignment_id, attempt_id
    FROM attempts
    WHERE submitted_at IS NOT NULL
    ORDER BY assignment_id, submitted_at, attempt_id
), mistakes AS (
    SELECT g.block_id, count(*) AS students,
           sum(g.answered - g.correct) AS wrong,
           count(*) - sum(g.answered) AS skipped,
           round(100.0 * (count(*) - sum(g.correct)) / count(*), 1) AS missed_pct
    FROM graded_answers g
    JOIN first_submissions f USING (attempt_id, assignment_id)
    WHERE g.lesson_id = 1
    GROUP BY g.block_id
)
SELECT b.block_id, b.body AS question, m.students, m.wrong, m.skipped, m.missed_pct
FROM mistakes m
JOIN blocks b USING (block_id)
ORDER BY m.missed_pct DESC, b.position;

-- 2. Сроки сдачи за неделю с 12 по 18 октября. Статус определяем по первой сдаче.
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

-- 3. Изменение результата после каждой попытки в процентных пунктах.
WITH scores AS (
    SELECT assignment_id, attempt_id, submitted_at,
           sum(correct) AS points, count(*) AS possible,
           round(100.0 * sum(correct) / count(*), 1) AS pct
    FROM graded_answers
    GROUP BY assignment_id, attempt_id, submitted_at
)
SELECT a.assignment_id, s.full_name AS student, l.title AS lesson, r.submitted_at,
       row_number() OVER w AS try_no, r.points, r.possible, r.pct,
       r.pct - lag(r.pct) OVER w AS change_pp,
       max(r.pct) OVER (w ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS best_pct
FROM scores r
JOIN assignments a USING (assignment_id)
JOIN students s USING (student_id)
JOIN lessons l USING (lesson_id)
WINDOW w AS (PARTITION BY a.assignment_id ORDER BY r.submitted_at, r.attempt_id)
ORDER BY a.assignment_id, try_no;

COMMIT;
