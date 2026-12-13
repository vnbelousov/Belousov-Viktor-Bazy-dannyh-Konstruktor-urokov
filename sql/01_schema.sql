-- Запуск в пустой учебной базе. Все даты и время в примерах московские.
BEGIN;
CREATE SCHEMA school;
SET LOCAL search_path = school;

CREATE TABLE teachers (
    teacher_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    full_name  text NOT NULL CHECK (btrim(full_name) <> ''),
    email      text NOT NULL UNIQUE CHECK (email = lower(email) AND email LIKE '_%@_%._%')
);

CREATE TABLE students (
    student_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    full_name  text NOT NULL CHECK (btrim(full_name) <> ''),
    email      text NOT NULL UNIQUE CHECK (email = lower(email) AND email LIKE '_%@_%._%')
);

CREATE TABLE courses (
    course_id  integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    teacher_id integer NOT NULL REFERENCES teachers (teacher_id),
    title      text NOT NULL CHECK (btrim(title) <> ''),
    UNIQUE (teacher_id, title)
);

CREATE TABLE modules (
    module_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    course_id integer NOT NULL REFERENCES courses (course_id),
    position  smallint NOT NULL CHECK (position > 0),
    title     text NOT NULL CHECK (btrim(title) <> ''),
    UNIQUE (course_id, position)
);

CREATE TABLE lessons (
    lesson_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    module_id integer NOT NULL REFERENCES modules (module_id),
    position  smallint NOT NULL CHECK (position > 0),
    title     text NOT NULL CHECK (btrim(title) <> ''),
    UNIQUE (module_id, position)
);

CREATE TABLE blocks (
    block_id  integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    lesson_id integer NOT NULL REFERENCES lessons (lesson_id),
    position  smallint NOT NULL CHECK (position > 0),
    kind      text NOT NULL CHECK (kind IN ('text', 'image', 'audio', 'choice', 'gap')),
    body      text NOT NULL CHECK (btrim(body) <> ''),
    media_url text CHECK (btrim(media_url) <> ''),
    CHECK ((kind IN ('image', 'audio')) = (media_url IS NOT NULL)),
    UNIQUE (lesson_id, position)
);

-- Для заданий с пропусками в variants попадают только допустимые ответы.
CREATE TABLE variants (
    block_id   integer NOT NULL REFERENCES blocks (block_id),
    variant_no smallint NOT NULL CHECK (variant_no > 0),
    label      text NOT NULL CHECK (btrim(label) <> ''),
    is_correct boolean NOT NULL,
    PRIMARY KEY (block_id, variant_no)
);
CREATE UNIQUE INDEX variant_label ON variants (block_id, lower(btrim(label)));

CREATE TABLE assignments (
    assignment_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    student_id    integer NOT NULL REFERENCES students (student_id),
    lesson_id     integer NOT NULL REFERENCES lessons (lesson_id),
    assigned_at   timestamp NOT NULL,
    due_at        timestamp NOT NULL,
    CHECK (due_at > assigned_at),
    UNIQUE (student_id, lesson_id)
);

CREATE TABLE attempts (
    attempt_id    integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    assignment_id integer NOT NULL REFERENCES assignments (assignment_id),
    submitted_at  timestamp,
    UNIQUE (assignment_id, submitted_at)
);
CREATE UNIQUE INDEX one_draft ON attempts (assignment_id) WHERE submitted_at IS NULL;

CREATE TABLE answers (
    attempt_id integer NOT NULL REFERENCES attempts (attempt_id),
    block_id   integer NOT NULL REFERENCES blocks (block_id),
    response   text NOT NULL CHECK (btrim(response) <> ''),
    PRIMARY KEY (attempt_id, block_id)
);

-- До выдачи урока можно править задания. После выдачи фиксируем их и ключи,
-- иначе при следующем подсчёте изменятся уже полученные оценки.
CREATE FUNCTION protect_content() RETURNS trigger
LANGUAGE plpgsql SET search_path = school AS $$
DECLARE
    lesson integer;
    item integer;
BEGIN
    IF TG_TABLE_NAME = 'blocks' THEN
        IF TG_OP = 'UPDATE' AND (NEW.lesson_id, NEW.block_id) <> (OLD.lesson_id, OLD.block_id) THEN
            RAISE EXCEPTION 'Для переноса блока создайте копию' USING ERRCODE = '23514';
        END IF;
        lesson := CASE WHEN TG_OP = 'DELETE' THEN OLD.lesson_id ELSE NEW.lesson_id END;
    ELSE
        IF TG_OP = 'UPDATE' AND NEW.block_id <> OLD.block_id THEN
            RAISE EXCEPTION 'Нельзя перенести вариант в другой блок' USING ERRCODE = '23514';
        END IF;
        item := CASE WHEN TG_OP = 'DELETE' THEN OLD.block_id ELSE NEW.block_id END;
        SELECT lesson_id INTO lesson FROM blocks WHERE block_id = item;
    END IF;
    PERFORM 1 FROM lessons WHERE lesson_id = lesson FOR UPDATE;
    IF EXISTS (SELECT 1 FROM assignments WHERE lesson_id = lesson) THEN
        RAISE EXCEPTION 'Урок % уже выдан. Для правок создайте новый урок', lesson USING ERRCODE = '23514';
    END IF;
    IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER lock_blocks BEFORE INSERT OR UPDATE OR DELETE ON blocks
FOR EACH ROW EXECUTE FUNCTION protect_content();
CREATE TRIGGER lock_variants BEFORE INSERT OR UPDATE OR DELETE ON variants
FOR EACH ROW EXECUTE FUNCTION protect_content();

CREATE FUNCTION check_assignment() RETURNS trigger
LANGUAGE plpgsql SET search_path = school AS $$
BEGIN
    IF TG_OP = 'UPDATE' THEN
        IF (NEW.student_id, NEW.lesson_id, NEW.assigned_at) IS DISTINCT FROM
           (OLD.student_id, OLD.lesson_id, OLD.assigned_at) THEN
            RAISE EXCEPTION 'У выданного задания можно изменить только срок сдачи' USING ERRCODE = '23514';
        END IF;
        RETURN NEW;
    END IF;
    PERFORM 1 FROM lessons WHERE lesson_id = NEW.lesson_id FOR UPDATE;
    IF NOT FOUND THEN RETURN NEW; END IF; -- Отсутствующий урок отклонит внешний ключ.
    IF NOT EXISTS (SELECT 1 FROM blocks WHERE lesson_id = NEW.lesson_id AND kind IN ('gap','choice')) THEN
        RAISE EXCEPTION 'В уроке нет упражнений' USING ERRCODE = '23514';
    END IF;
    IF EXISTS (
        SELECT b.block_id
        FROM blocks b LEFT JOIN variants v USING (block_id)
        WHERE b.lesson_id = NEW.lesson_id
        GROUP BY b.block_id, b.kind
        HAVING (b.kind = 'choice' AND (count(v.variant_no) < 2 OR count(*) FILTER (WHERE v.is_correct) <> 1))
            OR (b.kind = 'gap' AND (count(v.variant_no) = 0 OR NOT bool_and(v.is_correct)))
            OR (b.kind NOT IN ('choice','gap') AND count(v.variant_no) > 0)
    ) THEN
        RAISE EXCEPTION 'Проверьте варианты и ключи к упражнениям урока %', NEW.lesson_id USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER validate_lesson BEFORE INSERT OR UPDATE ON assignments
FOR EACH ROW EXECUTE FUNCTION check_assignment();

-- Сначала создаётся черновик. Время сдачи фиксируется после записи ответов.
CREATE FUNCTION check_attempt() RETURNS trigger
LANGUAGE plpgsql SET search_path = school AS $$
BEGIN
    IF TG_OP = 'INSERT' AND NEW.submitted_at IS NOT NULL THEN
        RAISE EXCEPTION 'Создайте черновик перед сдачей' USING ERRCODE = '23514';
    ELSIF TG_OP = 'UPDATE' AND (OLD.submitted_at IS NOT NULL OR NEW.assignment_id <> OLD.assignment_id) THEN
        RAISE EXCEPTION 'Нельзя менять назначение или переписывать сданную попытку' USING ERRCODE = '23514';
    ELSIF NEW.submitted_at < (SELECT assigned_at FROM assignments WHERE assignment_id = NEW.assignment_id) THEN
        RAISE EXCEPTION 'Сдача раньше выдачи задания' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER validate_attempt BEFORE INSERT OR UPDATE ON attempts
FOR EACH ROW EXECUTE FUNCTION check_attempt();

CREATE FUNCTION check_answer() RETURNS trigger
LANGUAGE plpgsql SET search_path = school AS $$
DECLARE
    target integer;
    lesson integer;
    sent timestamp;
    task_kind text;
BEGIN
    IF TG_OP = 'UPDATE' AND (NEW.attempt_id, NEW.block_id) <> (OLD.attempt_id, OLD.block_id) THEN
        RAISE EXCEPTION 'Можно изменить только текст ответа' USING ERRCODE = '23514';
    END IF;
    target := CASE WHEN TG_OP = 'DELETE' THEN OLD.attempt_id ELSE NEW.attempt_id END;
    SELECT a.lesson_id, t.submitted_at INTO lesson, sent
    FROM attempts t JOIN assignments a USING (assignment_id)
    WHERE t.attempt_id = target FOR UPDATE OF t;

    IF sent IS NOT NULL THEN
        RAISE EXCEPTION 'Попытка уже сдана' USING ERRCODE = '23514';
    END IF;
    IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
    IF lesson IS NULL THEN RETURN NEW; END IF;
    SELECT kind INTO task_kind FROM blocks
    WHERE lesson_id = lesson AND block_id = NEW.block_id;
    IF NOT FOUND OR task_kind NOT IN ('choice','gap') THEN
        RAISE EXCEPTION 'Блок % не является упражнением этого урока', NEW.block_id USING ERRCODE = '23514';
    END IF;
    IF task_kind = 'choice' AND NOT EXISTS (
        SELECT 1 FROM variants WHERE block_id = NEW.block_id
          AND lower(btrim(label)) = lower(btrim(NEW.response))
    ) THEN
        RAISE EXCEPTION 'Такого варианта ответа нет' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER validate_answer BEFORE INSERT OR UPDATE OR DELETE ON answers
FOR EACH ROW EXECUTE FUNCTION check_answer();

-- Начинаем с упражнений урока, чтобы в расчёт попали и пропуски.
CREATE VIEW graded_answers AS
SELECT t.attempt_id, b.block_id, a.assignment_id, t.submitted_at, a.student_id,
       c.teacher_id, l.lesson_id,
       (r.response IS NOT NULL)::int::smallint AS answered,
       (v.block_id IS NOT NULL)::int::smallint AS correct
FROM attempts t
JOIN assignments a USING (assignment_id)
JOIN lessons l USING (lesson_id)
JOIN modules m USING (module_id)
JOIN courses c USING (course_id)
JOIN blocks b ON b.lesson_id = l.lesson_id AND b.kind IN ('choice', 'gap')
LEFT JOIN answers r ON r.attempt_id = t.attempt_id AND r.block_id = b.block_id
LEFT JOIN variants v ON v.block_id = b.block_id AND v.is_correct
                    AND lower(btrim(r.response)) = lower(btrim(v.label))
WHERE t.submitted_at IS NOT NULL;

-- Если в JSON нет номера блока, вопрос пропущен.
CREATE FUNCTION submit_work(task_id integer, replies jsonb, sent_at timestamp)
RETURNS integer LANGUAGE plpgsql SET search_path = school AS $$
DECLARE
    new_attempt integer;
BEGIN
    IF jsonb_typeof(replies) IS DISTINCT FROM 'object' OR sent_at IS NULL THEN
        RAISE EXCEPTION 'Нужны объект с ответами и время сдачи' USING ERRCODE = '22023';
    END IF;
    IF EXISTS (SELECT 1 FROM jsonb_each(replies)
               WHERE key !~ '^[1-9][0-9]*$' OR jsonb_typeof(value) <> 'string') THEN
        RAISE EXCEPTION 'Ожидается номер блока и строка ответа' USING ERRCODE = '22023';
    END IF;
    INSERT INTO attempts (assignment_id) VALUES (task_id) RETURNING attempt_id INTO new_attempt;
    INSERT INTO answers (attempt_id, block_id, response)
    SELECT new_attempt, key::int, value FROM jsonb_each_text(replies);
    UPDATE attempts SET submitted_at = sent_at WHERE attempt_id = new_attempt;
    RETURN new_attempt;
END;
$$;

COMMIT;
