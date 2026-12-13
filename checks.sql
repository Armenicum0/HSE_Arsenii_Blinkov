-- Проверка журнала после заполнения. Запросы ничего не меняют.
-- В корректном примере каждый запрос возвращает пустой список.
SET search_path = college, public;

-- А. Два семестра пересекаются.
SELECT a.term_id, b.term_id
FROM terms a
JOIN terms b ON a.term_id < b.term_id
WHERE a.starts <= b.ends AND b.starts <= a.ends;

-- Б. Работа прошла вне семестра.
SELECT a.course_id, a.work_no, a.held_on
FROM assessments a
JOIN courses c ON a.course_id = c.course_id
JOIN terms t ON c.term_id = t.term_id
WHERE a.held_on NOT BETWEEN t.starts AND t.ends;

-- В. Оценка выставлена до работы.
SELECT g.student_id, g.course_id, g.work_no, g.graded_on, a.held_on
FROM grades g
JOIN assessments a ON g.course_id = a.course_id
                  AND g.work_no = a.work_no
WHERE g.graded_on < a.held_on;

-- Г. У архивного предмета остались текущие или будущие курсы.
SELECT s.title, c.course_id
FROM subjects s
JOIN courses c ON s.subject_id = c.subject_id
JOIN terms t ON c.term_id = t.term_id
WHERE s.archived = TRUE AND t.ends >= CURRENT_DATE;
