-- Проверки на данных 02_data.sql. Изменения тестовых строк откатываются.
BEGIN;
SET LOCAL search_path = school;

DO $$
DECLARE
    draft_id integer;
BEGIN
    SELECT attempt_id INTO STRICT draft_id FROM attempts
    WHERE assignment_id = 6 AND submitted_at IS NULL;

    BEGIN
        UPDATE assignments SET due_at = assigned_at - INTERVAL '1 day' WHERE assignment_id = 6;
        RAISE EXCEPTION 'Удалось поставить срок раньше даты выдачи';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    BEGIN
        UPDATE modules SET course_id = -1 WHERE module_id = 1;
        RAISE EXCEPTION 'Модуль попал в несуществующий курс';
    EXCEPTION WHEN foreign_key_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO answers VALUES (draft_id, 3, 'At seven.');
        RAISE EXCEPTION 'Принят второй ответ на один вопрос в одной попытке';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO answers VALUES (draft_id, 10, 'goes');
        RAISE EXCEPTION 'Принят ответ из другого урока';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO answers VALUES (draft_id, 6, 'By plane');
        RAISE EXCEPTION 'В тесте принят вариант, которого нет в списке';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    BEGIN
        UPDATE variants SET label = 'have' WHERE block_id = 4 AND variant_no = 1;
        RAISE EXCEPTION 'Удалось изменить ключ после выдачи урока';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    BEGIN
        UPDATE answers SET response = 'has' WHERE attempt_id = 1 AND block_id = 4;
        RAISE EXCEPTION 'Удалось переписать сданную работу';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    -- При одном пропуске в расчёте должны остаться все четыре вопроса.
    IF (SELECT count(*) = 4 AND sum(answered) = 3 AND sum(correct) = 1
        FROM graded_answers WHERE attempt_id = 1) IS NOT TRUE
        OR EXISTS (SELECT 1 FROM graded_answers WHERE attempt_id = draft_id) THEN
        RAISE EXCEPTION 'Ошибка учёта пропуска или черновика';
    END IF;

    -- Полная и сокращённая формы отрицания должны дать по одному баллу.
    IF (SELECT count(*) FROM graded_answers
        WHERE assignment_id = 9 AND block_id = 11 AND correct = 1) <> 2 THEN
        RAISE EXCEPTION 'Не засчитан один из двух правильных ответов';
    END IF;

    IF EXISTS (
        SELECT 1 FROM graded_answers g
        FULL JOIN mart.fact_answer f USING (attempt_id, block_id)
        WHERE g.attempt_id IS NULL OR f.attempt_id IS NULL
           OR (g.assignment_id, g.student_id, g.teacher_id, g.lesson_id,
               g.submitted_at::date, g.answered, g.correct)
              IS DISTINCT FROM
              (f.assignment_id, f.student_id, f.teacher_id, f.lesson_id,
               f.date_key, f.answered, f.correct)
    ) THEN
        RAISE EXCEPTION 'Содержимое витрины расходится с исходными результатами';
    END IF;
END;
$$;

SELECT 'Проверки пройдены' AS result, count(DISTINCT attempt_id) AS attempts,
       count(*) AS exercises, count(*) - sum(answered) AS skipped, sum(correct) AS correct
FROM mart.fact_answer;
ROLLBACK;
