BEGIN;
CREATE SCHEMA mart;

CREATE TABLE mart.dim_date (
    date_key date PRIMARY KEY,
    year_no  integer NOT NULL CHECK (year_no = extract(year FROM date_key)),
    month_no integer NOT NULL CHECK (month_no = extract(month FROM date_key)),
    day_no   integer NOT NULL CHECK (day_no = extract(day FROM date_key))
);

CREATE TABLE mart.dim_student (
    student_id integer PRIMARY KEY,
    full_name  text NOT NULL
);

CREATE TABLE mart.dim_teacher (
    teacher_id integer PRIMARY KEY,
    full_name  text NOT NULL
);

CREATE TABLE mart.dim_lesson (
    lesson_id    integer PRIMARY KEY,
    lesson_title text NOT NULL,
    module_title text NOT NULL,
    course_title text NOT NULL
);

CREATE TABLE mart.dim_exercise (
    block_id integer PRIMARY KEY,
    kind     text NOT NULL CHECK (kind IN ('choice', 'gap')),
    body     text NOT NULL
);

-- На каждое упражнение в сданной попытке отводится одна строка, даже при пропуске.
CREATE TABLE mart.fact_answer (
    attempt_id    integer NOT NULL,
    block_id      integer NOT NULL REFERENCES mart.dim_exercise (block_id),
    assignment_id integer NOT NULL,
    date_key      date NOT NULL REFERENCES mart.dim_date (date_key),
    student_id    integer NOT NULL REFERENCES mart.dim_student (student_id),
    teacher_id    integer NOT NULL REFERENCES mart.dim_teacher (teacher_id),
    lesson_id     integer NOT NULL REFERENCES mart.dim_lesson (lesson_id),
    answered      smallint NOT NULL CHECK (answered IN (0, 1)),
    correct       smallint NOT NULL CHECK (correct BETWEEN 0 AND answered),
    PRIMARY KEY (attempt_id, block_id)
);

COMMIT;
