-- Все таблицы витрины загружаются из одного снимка данных.
BEGIN ISOLATION LEVEL REPEATABLE READ;

TRUNCATE mart.fact_answer, mart.dim_date, mart.dim_student, mart.dim_teacher,
         mart.dim_lesson, mart.dim_exercise;

-- Календарь включает дни без сдач между первой и последней попытками.
INSERT INTO mart.dim_date (date_key, year_no, month_no, day_no)
WITH bounds AS (
    SELECT min(submitted_at)::date AS first_day, max(submitted_at)::date AS last_day
    FROM school.graded_answers
), days AS (
    SELECT first_day + n AS d
    FROM bounds
    CROSS JOIN LATERAL generate_series(0, last_day - first_day) AS g(n)
)
SELECT d, extract(year FROM d), extract(month FROM d), extract(day FROM d)
FROM days;

INSERT INTO mart.dim_student (student_id, full_name)
SELECT student_id, full_name FROM school.students;

INSERT INTO mart.dim_teacher (teacher_id, full_name)
SELECT teacher_id, full_name FROM school.teachers;

INSERT INTO mart.dim_lesson (lesson_id, lesson_title, module_title, course_title)
SELECT l.lesson_id, l.title, m.title, c.title
FROM school.lessons AS l
JOIN school.modules AS m ON m.module_id = l.module_id
JOIN school.courses AS c ON c.course_id = m.course_id;

INSERT INTO mart.dim_exercise (block_id, kind, body)
SELECT block_id, kind, body
FROM school.blocks
WHERE kind IN ('choice', 'gap');

INSERT INTO mart.fact_answer
    (attempt_id, block_id, assignment_id, date_key, student_id,
     teacher_id, lesson_id, answered, correct)
SELECT attempt_id, block_id, assignment_id, submitted_at::date, student_id,
       teacher_id, lesson_id, answered, correct
FROM school.graded_answers;

COMMIT;

-- Пропуски входят в знаменатель. Если урок ещё никто не сдал, процент не определён.
SELECT l.lesson_id, l.lesson_title,
       count(DISTINCT f.student_id) AS students,
       count(DISTINCT f.attempt_id) AS attempts,
       count(f.block_id) AS exercises,
       count(*) FILTER (WHERE f.answered = 0) AS skipped,
       coalesce(sum(f.correct), 0) AS correct,
       round(100.0 * sum(f.correct) / nullif(count(f.block_id), 0), 1) AS correct_pct
FROM mart.dim_lesson AS l
LEFT JOIN mart.fact_answer AS f ON f.lesson_id = l.lesson_id
GROUP BY l.lesson_id, l.lesson_title
ORDER BY l.lesson_id;
