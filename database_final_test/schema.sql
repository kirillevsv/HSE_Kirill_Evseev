CREATE DATABASE IF NOT EXISTS college_db CHARACTER SET utf8mb4;
USE college_db;

CREATE TABLE study_groups (
    group_id INT AUTO_INCREMENT PRIMARY KEY,
    group_name VARCHAR(20) NOT NULL UNIQUE
);

CREATE TABLE students (
    student_id INT AUTO_INCREMENT PRIMARY KEY,
    full_name VARCHAR(150) NOT NULL,
    birth_date DATE NOT NULL,
    email VARCHAR(120) NOT NULL UNIQUE,
    phone VARCHAR(25) NOT NULL,
    group_id INT NOT NULL,
    FOREIGN KEY (group_id) REFERENCES study_groups (group_id)
);

CREATE TABLE teachers (
    teacher_id INT AUTO_INCREMENT PRIMARY KEY,
    full_name VARCHAR(150) NOT NULL,
    birth_date DATE NOT NULL,
    email VARCHAR(120) NOT NULL UNIQUE,
    phone VARCHAR(25) NOT NULL
);

CREATE TABLE subjects (
    subject_id INT AUTO_INCREMENT PRIMARY KEY,
    subject_name VARCHAR(100) NOT NULL UNIQUE,
    category VARCHAR(20) NOT NULL,
    is_active TINYINT NOT NULL DEFAULT 1,
    CHECK (category IN ('математический', 'гуманитарный', 'прочий')),
    CHECK (is_active IN (0, 1))
);

CREATE TABLE semesters (
    semester_id INT AUTO_INCREMENT PRIMARY KEY,
    academic_year SMALLINT NOT NULL,
    term_number TINYINT NOT NULL,
    starts_on DATE NOT NULL,
    ends_on DATE NOT NULL,
    UNIQUE (academic_year, term_number),
    CHECK (term_number IN (1, 2)),
    CHECK (starts_on <= ends_on)
);

CREATE TABLE courses (
    course_id INT AUTO_INCREMENT PRIMARY KEY,
    subject_id INT NOT NULL,
    teacher_id INT NOT NULL,
    semester_id INT NOT NULL,
    UNIQUE (subject_id, teacher_id, semester_id),
    FOREIGN KEY (subject_id) REFERENCES subjects (subject_id) ON DELETE RESTRICT,
    FOREIGN KEY (teacher_id) REFERENCES teachers (teacher_id),
    FOREIGN KEY (semester_id) REFERENCES semesters (semester_id)
);

CREATE TABLE enrollments (
    enrollment_id INT AUTO_INCREMENT PRIMARY KEY,
    student_id INT NOT NULL,
    course_id INT NOT NULL,
    UNIQUE (student_id, course_id),
    FOREIGN KEY (student_id) REFERENCES students (student_id),
    FOREIGN KEY (course_id) REFERENCES courses (course_id)
);

CREATE TABLE grades (
    enrollment_id INT PRIMARY KEY,
    grade_value TINYINT NOT NULL,
    graded_on DATE NOT NULL,
    CHECK (grade_value BETWEEN 1 AND 5),
    FOREIGN KEY (enrollment_id) REFERENCES enrollments (enrollment_id)
);

INSERT INTO study_groups (group_id, group_name) VALUES (1, 'ИТ-25А'), (2, 'ИТ-25Б');

INSERT INTO students (student_id, full_name, birth_date, email, phone, group_id) VALUES
    (1, 'Иванова Анна Олеговна', '2007-03-15', 'anna@example.com', '+70000000001', 1),
    (2, 'Смирнов Павел Игоревич', '2007-06-22', 'pavel@example.com', '+70000000002', 2),
    (3, 'Козлова Ольга Денисовна', '2007-09-10', 'olga@example.com', '+70000000003', 1),
    (4, 'Орлов Максим Сергеевич', '2007-11-02', 'max@example.com', '+70000000004', 2);

INSERT INTO teachers (teacher_id, full_name, birth_date, email, phone) VALUES
    (1, 'Петров Илья Викторович', '1983-05-04', 'petrov@example.com', '+70000000011'),
    (2, 'Соколова Мария Андреевна', '1988-08-17', 'sokolova@example.com', '+70000000012');

INSERT INTO subjects (subject_id, subject_name, category) VALUES
    (1, 'Алгебра', 'математический'),
    (2, 'Геометрия', 'математический'),
    (3, 'История', 'гуманитарный'),
    (4, 'Литература', 'гуманитарный'),
    (5, 'Информатика', 'прочий'),
    (6, 'Статистика', 'математический');
INSERT INTO subjects (subject_id, subject_name, category, is_active)
VALUES (7, 'Черчение', 'прочий', 0);

INSERT INTO semesters (semester_id, academic_year, term_number, starts_on, ends_on) VALUES
    (1, 2025, 1, '2025-09-01', '2026-01-31'),
    (2, 2025, 2, '2026-02-01', '2026-06-30'),
    (3, 2026, 1, '2026-09-01', '2027-01-31');

INSERT INTO courses (course_id, subject_id, teacher_id, semester_id) VALUES
    (1, 1, 1, 1), (2, 3, 2, 1), (3, 2, 1, 2), (4, 5, 1, 2),
    (5, 1, 1, 3), (6, 3, 2, 3), (7, 4, 2, 3), (8, 6, 1, 3);

INSERT INTO enrollments (enrollment_id, student_id, course_id) VALUES
    (1, 1, 1), (2, 1, 2), (3, 1, 5), (4, 1, 6),
    (5, 2, 1), (6, 2, 2), (7, 2, 5), (8, 2, 6),
    (9, 3, 3), (10, 3, 4), (11, 3, 8), (12, 3, 7),
    (13, 4, 5), (14, 4, 6), (15, 4, 7);

INSERT INTO grades (enrollment_id, grade_value, graded_on) VALUES
    (1, 5, '2026-01-15'), (2, 5, '2026-01-16'),
    (3, 5, '2026-11-25'), (4, 5, '2026-11-26'),
    (5, 5, '2026-01-15'), (6, 2, '2026-01-16'),
    (7, 5, '2026-11-25'), (8, 2, '2026-11-26'),
    (9, 4, '2026-06-15'), (10, 5, '2026-06-16'),
    (11, 5, '2026-11-24'), (12, 4, '2026-11-27'),
    (13, 3, '2026-11-25'), (14, 2, '2026-11-26');
