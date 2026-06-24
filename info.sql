----------- 1-------------
CREATE OR REPLACE FUNCTION get_student_age(student_id INT)
RETURNS INT AS $$
DECLARE
    birth_date DATE;
    age INT;
BEGIN
    SELECT birth_date INTO birth_date
    FROM students
    WHERE id = student_id;

    age := EXTRACT(YEAR FROM AGE(CURRENT_DATE, birth_date));
    RETURN age;
END;
$$ LANGUAGE plpgsql;

-- Ishlatish:
SELECT id, name, get_student_age(id) AS yosh
FROM students;



CREATE OR REPLACE PROCEDURE enroll_students(
    p_course_id INT,
    p_student_ids INT[]
)
AS $$
DECLARE
    student_id INT;
BEGIN
    FOREACH student_id IN ARRAY p_student_ids
    LOOP
        INSERT INTO enrollments (course_id, student_id, enrolled_at)
        VALUES (p_course_id, student_id, CURRENT_TIMESTAMP);
    END LOOP;
END;
$$ LANGUAGE plpgsql;

-- Ishlatish:
CALL enroll_students(3, ARRAY[1, 2, 5, 8]);


CREATE OR REPLACE FUNCTION notify_grade_decrease()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.grade < OLD.grade THEN
        INSERT INTO notifications (student_id, message, created_at)
        VALUES (NEW.student_id, 'Sizning baho pastlashdi', CURRENT_TIMESTAMP);
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_grade_decrease
AFTER UPDATE ON grades
FOR EACH ROW
EXECUTE FUNCTION notify_grade_decrease();



CREATE OR REPLACE FUNCTION get_average_grade(p_student_id INT)
RETURNS NUMERIC AS $$
DECLARE
    avg_grade NUMERIC;
BEGIN
    SELECT AVG(grade) INTO avg_grade
    FROM grades
    WHERE student_id = p_student_id;

    RETURN ROUND(avg_grade, 2);
END;
$$ LANGUAGE plpgsql;

SELECT
    s.id,
    s.name,
    c.title AS kurs,
    get_average_grade(s.id) AS ortacha_baho
FROM students s
JOIN enrollments e ON s.id = e.student_id
JOIN courses c ON e.course_id = c.id;



CREATE OR REPLACE FUNCTION check_duplicate_enrollment()
RETURNS TRIGGER AS $$
DECLARE
    already_enrolled INT;
BEGIN
    SELECT COUNT(*) INTO already_enrolled
    FROM enrollments
    WHERE student_id = NEW.student_id
      AND course_id = NEW.course_id;

    IF already_enrolled > 0 THEN
        RAISE EXCEPTION 'Talaba bu kursga allaqachon ro''yxatdan o''tgan!';
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_check_duplicate
BEFORE INSERT ON enrollments
FOR EACH ROW
EXECUTE FUNCTION check_duplicate_enrollment();

---------- 2-Topshiriq ----------

--------1-------

CREATE OR REPLACE FUNCTION get_top_student(p_course_id INT)
RETURNS TABLE(
    student_name VARCHAR,
    grade        NUMERIC,
    enrolled_at  TIMESTAMP
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        s.name,
        g.grade,
        e.enrolled_at
    FROM students s
    JOIN enrollments e ON s.id = e.student_id
    JOIN grades     g ON s.id = g.student_id
                      AND e.course_id = g.course_id
    WHERE e.course_id = p_course_id
    ORDER BY g.grade DESC
    LIMIT 1;
END;
$$ LANGUAGE plpgsql;

-- Ishlatish:
SELECT * FROM get_top_student(2);

------------2--------------

CREATE OR REPLACE PROCEDURE count_enrolled_students(
    p_course_id  IN  INT,
    p_count      OUT INT
)
AS $$
BEGIN
    SELECT COUNT(*) INTO p_count
    FROM enrollments
    WHERE course_id = p_course_id;
END;
$$ LANGUAGE plpgsql;

-- Ishlatish:
DO $$
DECLARE
    talabalar_soni INT;
BEGIN
    CALL count_enrolled_students(2, talabalar_soni);
    RAISE NOTICE 'Kursga ro''yxatdan o''tgan talabalar soni: %', talabalar_soni;
END;
$$;


----------3--------
CREATE OR REPLACE FUNCTION notify_enrollment_success()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO notifications (student_id, message, created_at)
    VALUES (
        NEW.student_id,
        'Sizning ro''yxatdan o''tishingiz muvaffaqiyatli amalga oshdi',
        CURRENT_TIMESTAMP
    );
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_enrollment_success
AFTER INSERT ON enrollments
FOR EACH ROW
EXECUTE FUNCTION notify_enrollment_success();

-- Tekshirish (trigger avtomatik ishlaydi):
INSERT INTO enrollments (course_id, student_id, enrolled_at)
VALUES (2, 5, CURRENT_TIMESTAMP);

-- Natijani ko'rish:
SELECT * FROM notifications ORDER BY created_at DESC LIMIT 5;