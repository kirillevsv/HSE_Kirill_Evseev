# Учёт студентов и оценок

Учебная база MySQL хранит студентов, преподавателей, предметы и итоговые оценки. Курс — это предмет, который преподаватель ведёт в конкретном семестре. У студента может быть несколько курсов, а на курсе — несколько студентов. За курс ставится одна итоговая оценка.

## Запуск

Выполните [database_students.sql](database_students.sql) в СУБД MySQL. Создается база данных `college_db`. Для запросов за последний год и текущий семестр используется дата из примера. Для текущей даты задайте `SET @report_date = текущая дата;`.

```sql
USE college_db;
SET @report_date = '2026-12-03';
```

## Таблицы

| Таблица | Поля |
|---|---|
| `study_groups` | `group_id` — ключ группы, `group_name` — название. |
| `students` | `student_id` — ключ студента, `full_name` — ФИО, `birth_date` — дата рождения, `email` — почта, `phone` — телефон, `group_id` — ссылка на группу. |
| `teachers` | `teacher_id` — ключ преподавателя, `full_name` — ФИО, `birth_date` — дата рождения, `email` — почта, `phone` — телефон. |
| `subjects` | `subject_id` — ключ предмета, `subject_name` — название, `category` — категория, `is_active` — признак действующего предмета. |
| `semesters` | `semester_id` — ключ семестра, `academic_year` — год начала учебного года, `term_number` — номер семестра, `starts_on` и `ends_on` — даты семестра. |
| `courses` | `course_id` — ключ курса, `subject_id`, `teacher_id`, `semester_id` — ссылки на предмет, преподавателя и семестр. |
| `enrollments` | `enrollment_id` — ключ записи на курс, `student_id` и `course_id` — ссылки на студента и курс. |
| `grades` | `enrollment_id` — ключ и ссылка на запись на курс, `grade_value` — оценка, `graded_on` — дата её выставления. |

## Нормализация и проверки

- **1НФ.** В каждом поле одно значение. Каждый курс студента записан отдельной строкой.
- **2НФ.** Запись на курс связывает студента с курсом. Оценка относится ко всей записи, а личные данные хранятся отдельно.
- **3НФ.** Названия групп, сведения о предметах и даты семестров хранятся в своих таблицах. Предмет и преподавателя для оценки можно найти через курс.
- `UNIQUE` защищает от дублей, например от повторной записи студента на курс. `CHECK` ограничивает оценку диапазоном от 1 до 5. Внешние ключи проверяют, что связанные записи существуют.

## Запросы

### 1. Студенты на алгебре

```sql
SELECT DISTINCT s.student_id, s.full_name
FROM students AS s
JOIN enrollments AS e ON e.student_id = s.student_id
JOIN courses AS c ON c.course_id = e.course_id
JOIN subjects AS p ON p.subject_id = c.subject_id
WHERE p.subject_name = 'Алгебра'
ORDER BY s.full_name, s.student_id;
```

### 2. Предметы преподавателя № 1

```sql
SELECT DISTINCT p.subject_id, p.subject_name
FROM courses AS c
JOIN subjects AS p ON p.subject_id = c.subject_id
WHERE c.teacher_id = 1
ORDER BY p.subject_name;
```

### 3. Средний балл студента № 1

```sql
SELECT s.student_id, s.full_name, ROUND(AVG(g.grade_value), 2) AS average_grade
FROM students AS s
LEFT JOIN enrollments AS e ON e.student_id = s.student_id
LEFT JOIN grades AS g ON g.enrollment_id = e.enrollment_id
WHERE s.student_id = 1
GROUP BY s.student_id, s.full_name;
```

### 4. Рейтинг преподавателей по среднему баллу

```sql
SELECT t.teacher_id, t.full_name,
       COUNT(*) AS grade_count, ROUND(AVG(g.grade_value), 2) AS average_grade
FROM teachers AS t
JOIN courses AS c ON c.teacher_id = t.teacher_id
JOIN enrollments AS e ON e.course_id = c.course_id
JOIN grades AS g ON g.enrollment_id = e.enrollment_id
GROUP BY t.teacher_id, t.full_name
ORDER BY AVG(g.grade_value) DESC, t.teacher_id;
```

### 5. Преподаватели с более чем тремя предметами за год

Учитываются разные предметы в семестрах, которые пересекаются с последними 12 месяцами.

```sql
SELECT t.teacher_id, t.full_name, COUNT(DISTINCT c.subject_id) AS subject_count
FROM teachers AS t
JOIN courses AS c ON c.teacher_id = t.teacher_id
JOIN semesters AS sem ON sem.semester_id = c.semester_id
WHERE sem.starts_on <= @report_date
  AND sem.ends_on >= DATE_SUB(@report_date, INTERVAL 1 YEAR)
GROUP BY t.teacher_id, t.full_name
HAVING COUNT(DISTINCT c.subject_id) > 3
ORDER BY subject_count DESC, t.teacher_id;
```

### 6. Средний балл выше 4 по математическим предметам и ниже 3 по гуманитарным

```sql
SELECT s.student_id, s.full_name,
       ROUND(AVG(CASE WHEN p.category = 'математический' THEN g.grade_value END), 2) AS math_average,
       ROUND(AVG(CASE WHEN p.category = 'гуманитарный' THEN g.grade_value END), 2) AS humanities_average
FROM students AS s
JOIN enrollments AS e ON e.student_id = s.student_id
JOIN courses AS c ON c.course_id = e.course_id
JOIN subjects AS p ON p.subject_id = c.subject_id
JOIN grades AS g ON g.enrollment_id = e.enrollment_id
GROUP BY s.student_id, s.full_name
HAVING AVG(CASE WHEN p.category = 'математический' THEN g.grade_value END) > 4
   AND AVG(CASE WHEN p.category = 'гуманитарный' THEN g.grade_value END) < 3
ORDER BY s.full_name, s.student_id;
```

### 7. Предметы с наибольшим количеством двоек в текущем семестре

При равенстве выводятся все предметы с максимальным числом двоек.

```sql
SELECT p.subject_id, p.subject_name, COUNT(*) AS failing_grades
FROM subjects AS p
JOIN courses AS c ON c.subject_id = p.subject_id
JOIN semesters AS sem ON sem.semester_id = c.semester_id
JOIN enrollments AS e ON e.course_id = c.course_id
JOIN grades AS g ON g.enrollment_id = e.enrollment_id
WHERE @report_date BETWEEN sem.starts_on AND sem.ends_on
  AND g.graded_on <= @report_date
  AND g.grade_value = 2
GROUP BY p.subject_id, p.subject_name
HAVING COUNT(*) = (
    SELECT MAX(totals.failing_grades)
    FROM (
        SELECT COUNT(*) AS failing_grades
        FROM courses AS c2
        JOIN semesters AS sem2 ON sem2.semester_id = c2.semester_id
        JOIN enrollments AS e2 ON e2.course_id = c2.course_id
        JOIN grades AS g2 ON g2.enrollment_id = e2.enrollment_id
        WHERE @report_date BETWEEN sem2.starts_on AND sem2.ends_on
          AND g2.graded_on <= @report_date
          AND g2.grade_value = 2
        GROUP BY c2.subject_id
    ) AS totals
)
ORDER BY p.subject_name;
```

### 8. Студенты с пятёрками по всем экзаменам и их преподаватели

Пятёрка должна быть выставлена по каждому курсу студента.

```sql
SELECT DISTINCT s.student_id, s.full_name, p.subject_name,
       t.teacher_id, t.full_name AS teacher_name
FROM students AS s
JOIN enrollments AS e ON e.student_id = s.student_id
JOIN courses AS c ON c.course_id = e.course_id
JOIN subjects AS p ON p.subject_id = c.subject_id
JOIN teachers AS t ON t.teacher_id = c.teacher_id
WHERE s.student_id IN (
    SELECT e2.student_id
    FROM enrollments AS e2
    LEFT JOIN grades AS g ON g.enrollment_id = e2.enrollment_id
    GROUP BY e2.student_id
    HAVING COUNT(*) = COUNT(g.enrollment_id)
       AND MIN(g.grade_value) = 5
)
ORDER BY s.full_name, s.student_id, p.subject_name, t.teacher_id;
```

### 9. Средний балл студента № 1 по учебным годам

```sql
SELECT sem.academic_year, ROUND(AVG(g.grade_value), 2) AS average_grade
FROM enrollments AS e
JOIN courses AS c ON c.course_id = e.course_id
JOIN semesters AS sem ON sem.semester_id = c.semester_id
JOIN grades AS g ON g.enrollment_id = e.enrollment_id
WHERE e.student_id = 1
GROUP BY sem.academic_year
ORDER BY sem.academic_year;
```

### 10. Сравнение средних баллов групп

Средний балл группы сравнивается со средним по всем оценкам других групп по тому же предмету в том же семестре. Используется группа из карточки студента.

```sql
SELECT sg.group_name, p.subject_name, sem.academic_year, sem.term_number,
       COUNT(*) AS grade_count, ROUND(AVG(g.grade_value), 2) AS group_average,
       ROUND((
           SELECT AVG(g2.grade_value)
           FROM courses AS c2
           JOIN enrollments AS e2 ON e2.course_id = c2.course_id
           JOIN students AS s2 ON s2.student_id = e2.student_id
           JOIN grades AS g2 ON g2.enrollment_id = e2.enrollment_id
           WHERE c2.subject_id = c.subject_id
             AND c2.semester_id = c.semester_id
             AND s2.group_id <> sg.group_id
       ), 2) AS other_average
FROM study_groups AS sg
JOIN students AS s ON s.group_id = sg.group_id
JOIN enrollments AS e ON e.student_id = s.student_id
JOIN grades AS g ON g.enrollment_id = e.enrollment_id
JOIN courses AS c ON c.course_id = e.course_id
JOIN subjects AS p ON p.subject_id = c.subject_id
JOIN semesters AS sem ON sem.semester_id = c.semester_id
GROUP BY sg.group_id, sg.group_name, c.subject_id, p.subject_name,
         c.semester_id, sem.academic_year, sem.term_number
HAVING AVG(g.grade_value) > (
    SELECT AVG(g2.grade_value)
    FROM courses AS c2
    JOIN enrollments AS e2 ON e2.course_id = c2.course_id
    JOIN students AS s2 ON s2.student_id = e2.student_id
    JOIN grades AS g2 ON g2.enrollment_id = e2.enrollment_id
    WHERE c2.subject_id = c.subject_id
      AND c2.semester_id = c.semester_id
      AND s2.group_id <> sg.group_id
)
ORDER BY sem.academic_year, sem.term_number, p.subject_name, sg.group_name;
```

## Изменение данных

### Добавить студента

```sql
INSERT INTO students (full_name, birth_date, email, phone, group_id)
VALUES ('Волкова Елена Андреевна', '2007-12-04',
        'elena@example.com', '+70000000005', 2);
```

### Обновить контакты преподавателя

```sql
UPDATE teachers
SET email = 'ilya.petrov@example.com', phone = '+70000000021'
WHERE teacher_id = 1;
```

### Удалить предмет или пометить его неактивным

Неактивный предмет без курсов можно удалить. Если курсы есть, внешний ключ блокирует удаление. В этом случае можно установить `is_active = 0` и сохранить оценки.

```sql
DELETE FROM subjects
WHERE subject_id = 7 AND is_active = 0;

UPDATE subjects
SET is_active = 0
WHERE subject_id = 5;
```

### Добавить оценку

Запрос проверяет запись студента на курс, преподавателя и дату семестра.

```sql
INSERT INTO grades (enrollment_id, grade_value, graded_on)
SELECT e.enrollment_id, 3, '2026-11-28'
FROM enrollments AS e
JOIN courses AS c ON c.course_id = e.course_id
JOIN semesters AS sem ON sem.semester_id = c.semester_id
WHERE e.student_id = 4
  AND e.course_id = 7
  AND c.teacher_id = 2
  AND '2026-11-28' BETWEEN sem.starts_on AND sem.ends_on;
```
