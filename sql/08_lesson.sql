-- Урок для ученика. Варианты ответа показываем только для вопросов с выбором.
SELECT jsonb_build_object(
    'lesson_id', l.lesson_id, 'title', l.title, 'module', m.title, 'course', c.title,
    'blocks', jsonb_agg(
        jsonb_strip_nulls(jsonb_build_object(
            'block_id', b.block_id, 'kind', b.kind, 'body', b.body, 'media_url', b.media_url,
            'options', CASE WHEN b.kind = 'choice' THEN (
                SELECT jsonb_agg(v.label ORDER BY v.variant_no)
                FROM school.variants v WHERE v.block_id = b.block_id
            ) END
        )) ORDER BY b.position
    )
) AS lesson
FROM school.lessons l
JOIN school.modules m USING (module_id)
JOIN school.courses c USING (course_id)
JOIN school.blocks b USING (lesson_id)
WHERE l.lesson_id = 1
GROUP BY l.lesson_id, l.title, m.title, c.title;
