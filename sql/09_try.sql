-- Пробная сдача задания № 8. Ключи в JSON соответствуют номерам блоков.
-- Если заменить read на reads, результат изменится с 3 до 4 баллов.
BEGIN;

CREATE TEMP TABLE trial ON COMMIT DROP AS
SELECT school.submit_work(8, $answers$
{
    "3": "At half past seven.",
    "4": "has",
    "6": "On foot",
    "7": "read"
}
$answers$::jsonb, TIMESTAMP '2026-10-19 15:00') AS attempt_id;

SELECT b.body AS question, r.response,
       CASE WHEN g.answered = 0 THEN 'Пропуск'
            WHEN g.correct = 1 THEN 'Верно' ELSE 'Ошибка' END AS result,
       sum(g.correct) OVER () AS points, count(*) OVER () AS possible
FROM trial t
JOIN school.graded_answers g USING (attempt_id)
JOIN school.blocks b ON b.block_id = g.block_id
LEFT JOIN school.answers r ON r.attempt_id = g.attempt_id AND r.block_id = g.block_id
ORDER BY b.position;

ROLLBACK;
