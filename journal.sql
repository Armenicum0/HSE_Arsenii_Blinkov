-- Учебный журнал. PostgreSQL. Выполните один раз в новой базе.
-- Затем для повторного просмотра результатов запускайте только раздел 4.
-- Сначала вносим изменения 11–14, чтобы результаты совпали с отчётом.

-- Раздел 1. Создание таблиц
BEGIN;
CREATE SCHEMA college;
SET search_path = college, public;

CREATE TABLE persons (
    person_id INTEGER PRIMARY KEY,
    surname TEXT NOT NULL CHECK(trim(surname)<>''),
    given_name TEXT NOT NULL CHECK(trim(given_name)<>''),
    patronymic TEXT CHECK(trim(patronymic)<>''),
    birth_date DATE NOT NULL CHECK(birth_date >= DATE '1900-01-01' AND birth_date < CURRENT_DATE),
    email TEXT NOT NULL UNIQUE CHECK(email = lower(email) AND email LIKE '_%@_%._%' AND email NOT LIKE '% %' AND email NOT LIKE '%@%@%'),
    phone TEXT CHECK(phone LIKE '+%' AND length(phone) BETWEEN 9 AND 16)
);


CREATE TABLE students (
    student_id INTEGER PRIMARY KEY REFERENCES persons(person_id),
    record_no TEXT NOT NULL UNIQUE CHECK(trim(record_no)<>'')
);

CREATE TABLE teachers (
    teacher_id INTEGER PRIMARY KEY REFERENCES persons(person_id),
    employee_no TEXT NOT NULL UNIQUE CHECK(trim(employee_no)<>'')
);

CREATE TABLE study_groups (
    group_id INTEGER PRIMARY KEY,
    code TEXT NOT NULL UNIQUE CHECK(trim(code)<>'')
);

CREATE TABLE subjects (
    subject_id INTEGER PRIMARY KEY,
    title TEXT NOT NULL UNIQUE CHECK(trim(title)=title AND title<>''),
    category TEXT NOT NULL CHECK(category IN ('math', 'humanities', 'other')),
    archived BOOLEAN NOT NULL DEFAULT FALSE
);

CREATE TABLE terms (
    term_id INTEGER PRIMARY KEY,
    starts DATE NOT NULL UNIQUE,
    ends DATE NOT NULL CHECK(ends >= starts)
);

CREATE TABLE courses (
    course_id INTEGER PRIMARY KEY,
    subject_id INTEGER NOT NULL REFERENCES subjects(subject_id) ON DELETE RESTRICT,
    term_id INTEGER NOT NULL REFERENCES terms(term_id),
    stream TEXT NOT NULL CHECK(trim(stream)<>''),
    UNIQUE(subject_id, term_id, stream)
);

CREATE TABLE teaching (
    course_id INTEGER REFERENCES courses(course_id),
    teacher_id INTEGER REFERENCES teachers(teacher_id),
    PRIMARY KEY(course_id, teacher_id)
);

CREATE TABLE enrollments (
    course_id INTEGER REFERENCES courses(course_id),
    student_id INTEGER REFERENCES students(student_id),
    group_id INTEGER NOT NULL REFERENCES study_groups(group_id),
    PRIMARY KEY(course_id, student_id)
);

CREATE TABLE assessments (
    course_id INTEGER REFERENCES courses(course_id),
    work_no INTEGER CHECK(work_no>0),
    kind TEXT NOT NULL CHECK(kind IN ('exam', 'test', 'project')),
    held_on DATE NOT NULL,
    PRIMARY KEY(course_id, work_no)
);
-- В каждой паре один и тот же курс. Так нельзя смешать разные курсы.
CREATE TABLE grades (
    course_id INTEGER,
    work_no INTEGER,
    student_id INTEGER,
    teacher_id INTEGER NOT NULL,
    graded_on DATE NOT NULL CHECK(graded_on <= CURRENT_DATE),
    mark NUMERIC NOT NULL CHECK(mark IN (1, 2, 3, 4, 5)),
    PRIMARY KEY(course_id, work_no, student_id),
    FOREIGN KEY(course_id, work_no) REFERENCES assessments(course_id, work_no),
    FOREIGN KEY(course_id, student_id) REFERENCES enrollments(course_id, student_id),
    FOREIGN KEY(course_id, teacher_id) REFERENCES teaching(course_id, teacher_id)
);

-- 1.1. Функция для запроса 9. Учебный год начинается в сентябре.
CREATE FUNCTION academic_year(p_date DATE)
RETURNS INTEGER
LANGUAGE SQL
AS $$
    SELECT CASE
        WHEN EXTRACT(MONTH FROM p_date) >= 9
            THEN EXTRACT(YEAR FROM p_date)
        ELSE EXTRACT(YEAR FROM p_date) - 1
    END;
$$;

-- 1.2. Процедура для операции 12. Проверяем, что человек преподаёт.
CREATE PROCEDURE change_contacts(
    p_teacher_id INTEGER, p_email TEXT, p_phone TEXT
)
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE college.persons
    SET email = p_email, phone = p_phone
    WHERE person_id = p_teacher_id
      AND person_id IN (SELECT teacher_id FROM college.teachers);

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Преподаватель с кодом % не найден', p_teacher_id;
    END IF;
END;
$$;

-- 1.3. При записи оценки сравниваем её дату с датой работы.
CREATE FUNCTION check_grade_date()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.graded_on < (
        SELECT held_on FROM college.assessments
        WHERE course_id = NEW.course_id AND work_no = NEW.work_no
    ) THEN
        RAISE EXCEPTION 'Оценка не может быть раньше работы';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER grade_date_guard
BEFORE INSERT OR UPDATE ON grades
FOR EACH ROW
EXECUTE FUNCTION check_grade_date();

-- Раздел 2. Пример заполнения
-- Все имена и контакты вымышлены.
INSERT INTO persons VALUES
(1,'Орлова','Анна','Игоревна','2006-04-10','anna@example.org','+70000000001'),
(2,'Ким','Иван','Олегович','2005-09-11','ivan@example.org','+70000000002'),
(3,'Соколова','Вера','Петровна','2006-07-14','vera@example.org','+70000000003'),
(4,'Волков','Павел','Ильич','2005-03-19','pavel@example.org','+70000000004'),
(5,'Ли','Майя',NULL,'2006-02-20','maya@example.org',NULL),
(11,'Лебедева','Ирина','Львовна','1982-03-15','irina@example.org','+70000000011'),
(12,'Белов','Олег','Андреевич','1978-10-24','oleg@example.org','+70000000012'),
(13,'Фомин','Глеб','Игоревич','1989-12-18','gleb@example.org','+70000000013');
INSERT INTO students VALUES (1,'S01'),(2,'S02'),(3,'S03'),(4,'S04'),(5,'S05');
INSERT INTO teachers VALUES (11,'T01'),(12,'T02'),(13,'T03');
INSERT INTO study_groups VALUES (1,'ИВТ-21'),(2,'ИВТ-22');
INSERT INTO subjects(subject_id,title,category) VALUES
(1,'Алгебра','math'),(2,'Геометрия','math'),(3,'История','humanities'),
(4,'Литература','humanities'),(5,'Статистика','math'),(6,'Математический анализ','math'),
(7,'Черчение','other'),(8,'Логика','other');
INSERT INTO terms VALUES (1,'2024-09-01','2025-01-31'),(2,'2026-02-01','2026-08-31'),(3,'2026-09-01','2027-01-31');
INSERT INTO courses VALUES (10,8,1,'А'),(20,5,2,'А'),(21,6,2,'А'),
(31,1,3,'А'),(32,2,3,'А'),(33,3,3,'А'),(34,4,3,'А');
INSERT INTO teaching VALUES (10,13),(20,11),(21,11),(31,11),(31,13),(32,11),(33,12),(34,12);

INSERT INTO enrollments (course_id, student_id, group_id) VALUES
(10, 1, 1), (10, 2, 1), (10, 3, 2), (10, 4, 2),
(20, 1, 1), (20, 2, 1), (20, 3, 2), (20, 4, 2),
(21, 1, 1), (21, 2, 1), (21, 3, 2), (21, 4, 2),
(31, 1, 1), (31, 2, 1), (31, 3, 2), (31, 4, 2), (31, 5, 2),
(32, 1, 1), (32, 2, 1), (32, 3, 2), (32, 4, 2),
(33, 1, 1), (33, 2, 1), (33, 3, 2), (33, 4, 2),
(34, 1, 1), (34, 2, 1), (34, 3, 2), (34, 4, 2);

INSERT INTO assessments VALUES
(10,1,'test','2024-12-10'),(20,1,'exam','2026-06-05'),(21,1,'exam','2026-06-09'),
(31,1,'exam','2026-11-20'),(32,1,'exam','2026-11-22'),(33,1,'test','2026-11-25'),
(34,1,'project','2026-11-28'),(31,2,'test','2026-12-01');

INSERT INTO grades (course_id, work_no, student_id, teacher_id, graded_on, mark) VALUES
(10, 1, 1, 13, '2024-12-10', 3),
(10, 1, 2, 13, '2024-12-10', 4),
(10, 1, 3, 13, '2024-12-10', 3),
(10, 1, 4, 13, '2024-12-10', 5),
(20, 1, 1, 11, '2026-06-05', 5),
(20, 1, 2, 11, '2026-06-05', 4),
(20, 1, 3, 11, '2026-06-05', 3),
(20, 1, 4, 11, '2026-06-05', 5),
(21, 1, 1, 11, '2026-06-09', 5),
(21, 1, 2, 11, '2026-06-09', 5),
(21, 1, 3, 11, '2026-06-09', 4),
(21, 1, 4, 11, '2026-06-09', 4),
(31, 1, 1, 11, '2026-11-20', 5),
(31, 1, 2, 11, '2026-11-20', 5),
(31, 1, 3, 13, '2026-11-20', 2),
(31, 1, 4, 13, '2026-11-20', 4),
(32, 1, 1, 11, '2026-11-22', 5),
(32, 1, 2, 11, '2026-11-22', 4),
(32, 1, 3, 11, '2026-11-22', 3),
(32, 1, 4, 11, '2026-11-22', 5),
(33, 1, 1, 12, '2026-11-25', 4),
(33, 1, 2, 12, '2026-11-25', 2),
(33, 1, 3, 12, '2026-11-25', 2),
(33, 1, 4, 12, '2026-11-25', 5),
(34, 1, 1, 12, '2026-11-28', 5),
(34, 1, 2, 12, '2026-11-28', 2),
(34, 1, 3, 12, '2026-11-28', 4),
(34, 1, 4, 12, '2026-11-28', 2);

-- Раздел 3. Изменение данных

-- 11. Добавляем студента и записываем его на алгебру.
INSERT INTO persons
    (person_id, surname, given_name, patronymic, birth_date, email, phone)
VALUES (6, 'Миронов', 'Никита', 'Сергеевич', '2006-08-03',
        'nikita@example.org', '+70000000006');

INSERT INTO students (student_id, record_no) VALUES (6, 'S06');

INSERT INTO enrollments (course_id, student_id, group_id)
VALUES (31, 6, 1);

-- 12. Меняем контакты преподавателя с кодом 11.
CALL change_contacts(11, 'lebedeva@example.org', '+70000000111');

-- 13. Черчение не преподавали. По логике есть оценки за 2024 год.
DELETE FROM subjects
WHERE subject_id = 7
  AND subject_id NOT IN (SELECT subject_id FROM courses);

UPDATE subjects
SET archived = TRUE
WHERE subject_id = 8
  AND subject_id NOT IN (
      SELECT c.subject_id
      FROM courses c JOIN terms t ON c.term_id = t.term_id
      WHERE t.ends >= CURRENT_DATE
  );

-- 14. Выставляем оценку за вторую работу по алгебре.
INSERT INTO grades
    (course_id, work_no, student_id, teacher_id, graded_on, mark)
VALUES (31, 2, 6, 11, '2026-12-02', 5);

COMMIT;

-- Раздел 4. Запросы к журналу
-- Для примеров на дату отчёта замените здесь CURRENT_DATE на DATE '2026-12-13'.
-- VIEW сохраняет текст запроса. Для повторного запуска используем OR REPLACE.
SET search_path = college, public;

-- 01. Студенты по предмету. Код алгебры равен 1.
SELECT DISTINCT e.student_id, p.surname, p.given_name, s.record_no
FROM enrollments e
JOIN courses c ON e.course_id = c.course_id
JOIN students s ON e.student_id = s.student_id
JOIN persons p ON s.student_id = p.person_id
WHERE c.subject_id = 1
ORDER BY p.surname, p.given_name;

-- 02. Предметы преподавателя в текущем семестре.
SELECT DISTINCT s.subject_id, s.title
FROM teaching h
JOIN courses c ON h.course_id = c.course_id
JOIN subjects s ON c.subject_id = s.subject_id
JOIN terms t ON c.term_id = t.term_id
WHERE h.teacher_id = 11 AND CURRENT_DATE BETWEEN t.starts AND t.ends
ORDER BY s.title;

-- 03. Средний балл студента по всем предметам.
SELECT s.student_id, COUNT(g.mark) AS marks,
       ROUND(AVG(g.mark), 2) AS mean_mark
FROM students s
LEFT JOIN grades g ON s.student_id = g.student_id
WHERE s.student_id = 1
GROUP BY s.student_id;

-- 04. Сортируем преподавателей по убыванию среднего балла.
SELECT g.teacher_id, p.surname, p.given_name, COUNT(*) AS marks,
       ROUND(AVG(g.mark), 2) AS mean_mark
FROM grades g
JOIN persons p ON g.teacher_id = p.person_id
GROUP BY g.teacher_id, p.surname, p.given_name
ORDER BY AVG(g.mark) DESC, g.teacher_id;

-- 05. Больше трёх разных предметов за последние 12 месяцев.
SELECT h.teacher_id, p.surname, p.given_name,
       COUNT(DISTINCT c.subject_id) AS subjects_count
FROM teaching h
JOIN persons p ON h.teacher_id = p.person_id
JOIN courses c ON h.course_id = c.course_id
JOIN terms t ON c.term_id = t.term_id
WHERE t.ends > CURRENT_DATE - INTERVAL '1 year'
  AND t.starts <= CURRENT_DATE
GROUP BY h.teacher_id, p.surname, p.given_name
HAVING COUNT(DISTINCT c.subject_id) > 3
ORDER BY subjects_count DESC;

-- 06. Считаем среднее отдельно для каждого направления.
CREATE OR REPLACE VIEW category_marks AS
SELECT g.student_id, s.category, AVG(g.mark) AS score
FROM grades g
JOIN courses c ON g.course_id = c.course_id
JOIN subjects s ON c.subject_id = s.subject_id
GROUP BY g.student_id, s.category;

SELECT p.person_id, p.surname, p.given_name,
       ROUND(m.score, 2) AS math_mean, ROUND(h.score, 2) AS humanities_mean
FROM persons p
JOIN category_marks m ON p.person_id = m.student_id
JOIN category_marks h ON p.person_id = h.student_id
WHERE m.category = 'math' AND m.score > 4
  AND h.category = 'humanities' AND h.score < 3;

-- 07. Сначала считаем двойки, затем выбираем все максимумы.
CREATE OR REPLACE VIEW subject_twos AS
SELECT s.subject_id, s.title, COUNT(*) AS twos
FROM grades g
JOIN courses c ON g.course_id = c.course_id
JOIN subjects s ON c.subject_id = s.subject_id
JOIN terms t ON c.term_id = t.term_id
WHERE g.mark = 2 AND CURRENT_DATE BETWEEN t.starts AND t.ends
  AND g.graded_on <= CURRENT_DATE
GROUP BY s.subject_id, s.title;

SELECT subject_id, title, twos
FROM subject_twos
WHERE twos = (SELECT MAX(twos) FROM subject_twos)
ORDER BY subject_id;

-- 08. LEFT JOIN сохраняет в списке экзамены без оценки.
CREATE OR REPLACE VIEW exams AS
SELECT e.student_id, e.course_id, g.mark
FROM enrollments e
JOIN assessments a ON e.course_id = a.course_id
LEFT JOIN grades g ON g.course_id = a.course_id
                  AND g.work_no = a.work_no
                  AND g.student_id = e.student_id
WHERE a.kind = 'exam' AND a.held_on <= CURRENT_DATE;

SELECT DISTINCT x.student_id, p.surname, p.given_name, s.title,
       h.teacher_id, t.surname AS teacher, t.given_name AS teacher_name
FROM exams x
JOIN persons p ON x.student_id = p.person_id
JOIN courses c ON x.course_id = c.course_id
JOIN subjects s ON c.subject_id = s.subject_id
JOIN teaching h ON x.course_id = h.course_id
JOIN persons t ON h.teacher_id = t.person_id
WHERE x.student_id IN (
    SELECT student_id FROM exams
    GROUP BY student_id
    HAVING COUNT(*) = COUNT(mark) AND MIN(mark) = 5
)
ORDER BY x.student_id, s.title, h.teacher_id;

-- 09. Функция возвращает год начала учебного года.
SELECT academic_year(t.starts) AS year_start,
       ROUND(AVG(g.mark), 2) AS mean_mark
FROM grades g
JOIN courses c ON g.course_id = c.course_id
JOIN terms t ON c.term_id = t.term_id
WHERE g.student_id = 1
GROUP BY year_start
ORDER BY year_start;

-- 10. Для каждого предмета сравниваем группы за один семестр.
CREATE OR REPLACE VIEW group_marks AS
SELECT c.term_id, c.subject_id, e.group_id, AVG(g.mark) AS score
FROM grades g
JOIN enrollments e ON g.course_id = e.course_id
                  AND g.student_id = e.student_id
JOIN courses c ON g.course_id = c.course_id
GROUP BY c.term_id, c.subject_id, e.group_id;

-- a — проверяемая группа, b — остальные группы по тому же предмету.
SELECT t.starts, s.title, g.code, ROUND(a.score, 2) AS mean_mark
FROM group_marks a
JOIN group_marks b ON a.term_id = b.term_id
                  AND a.subject_id = b.subject_id
                  AND a.group_id <> b.group_id
JOIN study_groups g ON a.group_id = g.group_id
JOIN subjects s ON a.subject_id = s.subject_id
JOIN terms t ON a.term_id = t.term_id
GROUP BY t.starts, s.title, g.code, a.score
HAVING a.score >= MAX(b.score) AND a.score > MIN(b.score)
ORDER BY t.starts, s.title, g.code;
