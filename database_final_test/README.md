# Итоговый проект по базам данных

## Учёт студентов, преподавателей, предметов и оценок

### 1. Назначение базы

База хранит данные о студентах и преподавателях, учебные группы, предметы, семестры, записи на курсы и итоговые экзаменационные оценки. Курс — это проведение предмета конкретным преподавателем в определённом семестре. У студента может быть несколько курсов, а на одном курсе может заниматься несколько студентов. Для каждой записи на курс допускается одна итоговая оценка. Пока экзамен не сдан или результат не выставлен, строки в таблице оценок нет.

### 2. Запуск проекта

1. Откройте [schema.sql](schema.sql) в MySQL Workbench и выполните весь файл на сервере MySQL 8.0.16 или новее. Скрипт рассчитан на первый запуск в учебной базе `college_db` и требует права на её создание.
2. Выполните в той же сессии SQL из блока ниже. Для демонстрации используется 3 декабря 2026 года, когда в примере идёт первый семестр 2026/27 года. Для работы по фактической дате установите `SET @report_date = CURRENT_DATE;`.
3. Выполните запросы из раздела 5. Примеры изменения данных приведены отдельно в разделе 6.

```sql
USE college_db;
SET @report_date = '2026-12-03';
```

### 3. Таблицы и связи

| Таблица | Поля и их назначение |
|---|---|
| `study_groups` | `group_id` — первичный ключ, `group_name` — уникальное название группы. |
| `students` | `student_id` — первичный ключ, `full_name` — ФИО, `birth_date` — дата рождения, `email` — уникальная электронная почта, `phone` — номер телефона, `group_id` — внешний ключ на группу. |
| `teachers` | `teacher_id` — первичный ключ, `full_name` — ФИО, `birth_date` — дата рождения, `email` — уникальная электронная почта, `phone` — номер телефона. |
| `subjects` | `subject_id` — первичный ключ, `subject_name` — уникальное название, `category` — категория предмета, `is_active` — признак того, что предмет ещё преподают. |
| `semesters` | `semester_id` — первичный ключ, `academic_year` — год начала учебного года, `term_number` — номер семестра, `starts_on` и `ends_on` — даты начала и окончания. |
| `courses` | `course_id` — первичный ключ, `subject_id`, `teacher_id`, `semester_id` — внешние ключи на предмет, преподавателя и семестр. |
| `enrollments` | `enrollment_id` — первичный ключ, `student_id` и `course_id` — внешние ключи на студента и курс. |
| `grades` | `enrollment_id` — первичный и одновременно внешний ключ на запись студента на курс, `grade_value` — оценка от 1 до 5, `graded_on` — дата выставления. |

```mermaid
erDiagram
    study_groups ||--o{ students : "включает"
    students ||--o{ enrollments : "записывается"
    courses ||--o{ enrollments : "принимает студентов"
    subjects ||--o{ courses : "проводится"
    teachers ||--o{ courses : "преподаёт"
    semesters ||--o{ courses : "включает"
    enrollments ||--o| grades : "получает оценку"
```

### 4. Нормализация и ограничения

- **Первая нормальная форма.** В каждом поле одно значение. Например, список курсов студента представлен отдельными строками в `enrollments`.
- **Вторая нормальная форма.** Связь студента с курсом хранится отдельно. ФИО студента и сведения о проведении курса находятся в своих таблицах. Результат экзамена относится ко всей записи студента на курс.
- **Третья нормальная форма.** Название группы хранится в `study_groups`, категория предмета — в `subjects`, даты семестра — в `semesters`. Преподавателя и предмет для оценки можно найти через запись на курс. Поэтому их идентификаторы не дублируются в `grades`.
- `UNIQUE` защищает от повторной записи студента на курс, повторного создания курса для той же тройки «предмет, преподаватель, семестр» и повторения номера семестра в одном учебном году. Уникальность почты проверяется отдельно для студентов и для преподавателей. Однофамильцы могут иметь одинаковые ФИО.
- `NOT NULL` делает поля обязательными. `CHECK` проверяет диапазон оценок, категорию и статус предмета, номер семестра и порядок его дат. Внешние ключи не позволяют сохранить оценку без записи на курс или удалить предмет с историей курсов.
- В учебном примере семестры вводятся без пересечений, а группа студента остаётся постоянной. Сравнение групп использует группу из карточки студента. Дата оценки проверяется в запросе вставки из раздела 6. При прямой вставке в таблицу `grades` сервер проверяет тип даты, но не её попадание в семестр.

### 5. Запросы к базе данных

#### 5.1. Студенты, записанные на определённый предмет

Здесь выбран предмет «Алгебра». `DISTINCT` оставляет студента в списке один раз, даже если он проходил предмет в разных семестрах.

```sql
SELECT DISTINCT s.student_id, s.full_name
FROM students AS s
JOIN enrollments AS e ON e.student_id = s.student_id
JOIN courses AS c ON c.course_id = e.course_id
JOIN subjects AS p ON p.subject_id = c.subject_id
WHERE p.subject_name = 'Алгебра'
ORDER BY s.full_name, s.student_id;
```

#### 5.2. Предметы конкретного преподавателя

```sql
SELECT DISTINCT p.subject_id, p.subject_name
FROM courses AS c
JOIN subjects AS p ON p.subject_id = c.subject_id
WHERE c.teacher_id = 1
ORDER BY p.subject_name;
```

#### 5.3. Средний балл студента по всем предметам

Каждая выставленная итоговая оценка имеет одинаковый вес. Если оценок ещё нет, средний балл равен `NULL`.

```sql
SELECT s.student_id, s.full_name, ROUND(AVG(g.grade_value), 2) AS average_grade
FROM students AS s
LEFT JOIN enrollments AS e ON e.student_id = s.student_id
LEFT JOIN grades AS g ON g.enrollment_id = e.enrollment_id
WHERE s.student_id = 1
GROUP BY s.student_id, s.full_name;
```

#### 5.4. Рейтинг преподавателей по средней оценке студентов

Преподаватели с выставленными оценками идут от большего среднего к меньшему. Число оценок показано рядом со средним.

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

#### 5.5. Преподаватели, которые преподавали более трёх предметов за последний год

Берём семестры, которые пересекаются с последними 12 месяцами до даты отчёта. Каждый предмет у преподавателя учитывается один раз.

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

#### 5.6. Средний балл выше 4 по математическим и ниже 3 по гуманитарным предметам

`CASE` выбирает оценки для нужной категории. Если у студента нет оценок по одной из категорий, он не проходит оба условия.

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

#### 5.7. Предметы с наибольшим количеством двоек в текущем семестре

При равенстве выводятся все предметы с максимальным числом двоек. Если двоек нет, результат пустой.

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

#### 5.8. Студенты с пятёрками по всем экзаменам и их преподаватели

У студента должна быть выставлена пятёрка по каждой записи на курс. Если хотя бы одной итоговой оценки пока нет, студент не попадёт в список.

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

#### 5.9. Изменение среднего балла студента по учебным годам

Год определяется по семестру курса. Например, значение `2025` соответствует учебному году 2025/26.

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

#### 5.10. Группы со средним баллом выше, чем у других групп по тому же предмету

Запрос сравнивает группу со всеми остальными группами по тому же предмету в том же семестре. Среднее остальных групп считается по их отдельным оценкам. Если у других групп оценок нет, сравнение пропускается. Результат показывает разницу в успеваемости, а причины этой разницы требуют отдельной проверки.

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

### 6. Добавление, обновление и удаление данных

#### 6.1. Добавление нового студента

```sql
INSERT INTO students (full_name, birth_date, email, phone, group_id)
VALUES ('Волкова Елена Андреевна', '2007-12-04',
        'elena@example.com', '+70000000005', 2);
```

#### 6.2. Обновление контактов преподавателя

В примере используется идентификатор, чтобы обновить только нужную карточку даже при совпадении ФИО.

```sql
UPDATE teachers
SET email = 'ilya.petrov@example.com', phone = '+70000000021'
WHERE teacher_id = 1;
```

#### 6.3. Удаление предмета, который больше не преподают

«Черчение» помечено как неактивное и не имеет курсов, поэтому его можно удалить. Если у предмета уже есть курсы, внешний ключ заблокирует удаление. Такой предмет можно убрать из списка действующих, установив `is_active = 0`. История курсов и оценок сохранится.

```sql
DELETE FROM subjects
WHERE subject_id = 7 AND is_active = 0;

UPDATE subjects
SET is_active = 0
WHERE subject_id = 5;
```

#### 6.4. Выставление новой оценки

Максим Орлов записан на курс литературы с идентификатором 7, который ведёт Мария Соколова. Запрос добавляет оценку 3, если найдёт эту запись на курс у указанного преподавателя и дата входит в семестр. При повторном выставлении оценки первичный ключ отклонит вставку.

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

### 7. Ожидаемые результаты на учебных данных

| Запрос | Результат до изменений из раздела 6 |
|---|---|
| Студенты на алгебре | Анна Иванова, Павел Смирнов и Максим Орлов. |
| Предметы преподавателя № 1 | Алгебра, геометрия, информатика и статистика. |
| Средняя оценка Анны Ивановой | 5,00. |
| Рейтинг преподавателей | Илья Петров — 4,63 (8 оценок), Мария Соколова — 3,33 (6 оценок). |
| Более трёх предметов | Илья Петров, 4 предмета. |
| Математика выше 4 и гуманитарные ниже 3 | Павел Смирнов, 5,00 и 2,00. |
| Больше всего двоек | История, 2 двойки. |
| Пятёрки по всем экзаменам | Анна Иванова. Алгебру вёл Илья Петров, историю — Мария Соколова. |
| Средний балл по годам | У Анны Ивановой по 5,00 в 2025/26 и 2026/27. |
| Сравнение групп | Например, по алгебре в первом семестре 2026/27 у ИТ-25А средний балл 5,00, у ИТ-25Б — 4,00. |
