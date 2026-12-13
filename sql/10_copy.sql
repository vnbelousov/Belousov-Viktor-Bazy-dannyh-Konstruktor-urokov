-- Замена упражнения в копии урока. В конце скрипта изменения откатываются.
BEGIN;
SET LOCAL search_path = school;

-- В том же модуле создаём следующий урок. Номера блоков выдаст PostgreSQL.
CREATE TEMP TABLE lesson_copy ON COMMIT DROP AS
WITH copy AS (
    INSERT INTO lessons (module_id, position, title)
    SELECT src.module_id, max(other.position) + 1, src.title || ' (повторение)'
    FROM lessons src
    JOIN lessons other ON other.module_id = src.module_id
    WHERE src.lesson_id = 1
    GROUP BY src.module_id, src.title
    RETURNING lesson_id
)
SELECT lesson_id FROM copy;

INSERT INTO blocks (lesson_id, position, kind, body, media_url)
SELECT c.lesson_id, b.position, b.kind, b.body, b.media_url
FROM blocks b CROSS JOIN lesson_copy c
WHERE b.lesson_id = 1
ORDER BY b.position;

-- Позиция уникальна внутри урока. По ней найдём новый ID каждого блока.
INSERT INTO variants (block_id, variant_no, label, is_correct)
SELECT dst.block_id, v.variant_no, v.label, v.is_correct
FROM lesson_copy c
JOIN blocks dst ON dst.lesson_id = c.lesson_id
JOIN blocks src ON src.lesson_id = 1 AND src.position = dst.position
JOIN variants v ON v.block_id = src.block_id;

UPDATE blocks
SET body = 'Ben ___ (leave) home after breakfast.'
WHERE lesson_id = (SELECT lesson_id FROM lesson_copy) AND position = 4;

UPDATE variants v SET label = 'leaves'
FROM blocks b JOIN lesson_copy c USING (lesson_id)
WHERE v.block_id = b.block_id AND b.position = 4 AND v.variant_no = 1;

SELECT l.title, b.body, v.label AS correct_answer
FROM lessons l
JOIN blocks b USING (lesson_id)
JOIN variants v USING (block_id)
WHERE (l.lesson_id = 1 OR l.lesson_id = (SELECT lesson_id FROM lesson_copy))
  AND b.position = 4 AND v.is_correct
ORDER BY l.lesson_id;

ROLLBACK;
