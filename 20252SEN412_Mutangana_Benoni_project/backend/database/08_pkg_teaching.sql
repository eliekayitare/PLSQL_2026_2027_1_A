-- Teaching tools: rubrics, classrooms and assignments.

CREATE OR REPLACE PACKAGE pkg_rubrics AS
  PROCEDURE list_rubrics(p_user_id VARCHAR2, p_genre VARCHAR2, p_result OUT CLOB);

  PROCEDURE create_rubric(
    p_user_id   VARCHAR2,
    p_title     VARCHAR2,
    p_genre     VARCHAR2,
    p_subject   VARCHAR2,
    p_standards VARCHAR2,
    p_criteria  CLOB,
    p_is_public NUMBER,
    p_result    OUT CLOB);

  PROCEDURE update_rubric(
    p_id        VARCHAR2,
    p_user_id   VARCHAR2,
    p_user_role VARCHAR2,
    p_title     VARCHAR2,
    p_genre     VARCHAR2,
    p_subject   VARCHAR2,
    p_standards VARCHAR2,
    p_criteria  CLOB,
    p_is_public NUMBER,
    p_result    OUT CLOB);

  PROCEDURE delete_rubric(p_id VARCHAR2, p_user_id VARCHAR2, p_user_role VARCHAR2);
END pkg_rubrics;
/

CREATE OR REPLACE PACKAGE BODY pkg_rubrics AS

  FUNCTION fetch_rubric(p_id VARCHAR2) RETURN rubrics%ROWTYPE IS
    r rubrics%ROWTYPE;
  BEGIN
    SELECT * INTO r FROM rubrics WHERE id = p_id;
    RETURN r;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      pkg_util.fail(pkg_util.c_not_found, 'Not found');
      RETURN r;
  END fetch_rubric;

  FUNCTION rubric_obj(r rubrics%ROWTYPE) RETURN JSON_OBJECT_T IS
    o JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    pkg_util.put_str (o, '_id', r.id);
    pkg_util.put_str (o, 'title', r.title);
    pkg_util.put_str (o, 'genre', r.genre);
    pkg_util.put_str (o, 'subject', r.subject);
    pkg_util.put_json(o, 'standards', r.standards, '[]');
    pkg_util.put_json(o, 'criteria', r.criteria, '[]');
    pkg_util.put_str (o, 'createdBy', r.created_by);
    pkg_util.put_bool(o, 'isPublic', r.is_public);
    pkg_util.put_ts  (o, 'createdAt', r.created_at);
    pkg_util.put_ts  (o, 'updatedAt', r.updated_at);
    RETURN o;
  END rubric_obj;

  PROCEDURE list_rubrics(p_user_id VARCHAR2, p_genre VARCHAR2, p_result OUT CLOB) IS
    l_docs JSON_ARRAY_T := JSON_ARRAY_T();
    l_out  JSON_OBJECT_T := JSON_OBJECT_T();
    r      rubrics%ROWTYPE;
  BEGIN
    FOR x IN (SELECT id FROM rubrics
               WHERE (is_public = 1 OR created_by = p_user_id)
                 AND (p_genre IS NULL OR genre = p_genre)
               ORDER BY created_at DESC
               FETCH FIRST 100 ROWS ONLY) LOOP
      r := fetch_rubric(x.id);
      l_docs.append(rubric_obj(r));
    END LOOP;
    l_out.put('docs', l_docs);
    p_result := l_out.to_clob();
  END list_rubrics;

  PROCEDURE create_rubric(
    p_user_id   VARCHAR2,
    p_title     VARCHAR2,
    p_genre     VARCHAR2,
    p_subject   VARCHAR2,
    p_standards VARCHAR2,
    p_criteria  CLOB,
    p_is_public NUMBER,
    p_result    OUT CLOB)
  IS
    l_id VARCHAR2(32);
    r    rubrics%ROWTYPE;
  BEGIN
    IF p_title IS NULL OR TRIM(p_title) IS NULL THEN
      pkg_util.fail(pkg_util.c_validation, 'Title is required');
    END IF;
    IF p_criteria IS NULL OR DBMS_LOB.GETLENGTH(p_criteria) = 0 THEN
      pkg_util.fail(pkg_util.c_validation, 'At least one criterion is required');
    END IF;

    INSERT INTO rubrics (title, genre, subject, standards, criteria, created_by, is_public)
    VALUES (TRIM(p_title), NVL(p_genre, 'other'), p_subject, NVL(p_standards, '[]'), p_criteria,
            p_user_id, NVL(p_is_public, 1))
    RETURNING id INTO l_id;

    r := fetch_rubric(l_id);
    p_result := rubric_obj(r).to_clob();
  END create_rubric;

  PROCEDURE update_rubric(
    p_id        VARCHAR2,
    p_user_id   VARCHAR2,
    p_user_role VARCHAR2,
    p_title     VARCHAR2,
    p_genre     VARCHAR2,
    p_subject   VARCHAR2,
    p_standards VARCHAR2,
    p_criteria  CLOB,
    p_is_public NUMBER,
    p_result    OUT CLOB)
  IS
    r rubrics%ROWTYPE;
  BEGIN
    r := fetch_rubric(p_id);
    IF r.created_by <> p_user_id AND p_user_role <> 'admin' THEN
      pkg_util.fail(pkg_util.c_forbidden, 'Forbidden');
    END IF;

    UPDATE rubrics
       SET title      = NVL(TRIM(p_title), title),
           genre      = NVL(p_genre, genre),
           subject    = NVL(p_subject, subject),
           standards  = NVL(p_standards, standards),
           criteria   = NVL(p_criteria, criteria),
           is_public  = NVL(p_is_public, is_public),
           updated_at = SYSTIMESTAMP
     WHERE id = p_id;

    r := fetch_rubric(p_id);
    p_result := rubric_obj(r).to_clob();
  END update_rubric;

  PROCEDURE delete_rubric(p_id VARCHAR2, p_user_id VARCHAR2, p_user_role VARCHAR2) IS
    r rubrics%ROWTYPE;
  BEGIN
    r := fetch_rubric(p_id);
    IF r.created_by <> p_user_id AND p_user_role <> 'admin' THEN
      pkg_util.fail(pkg_util.c_forbidden, 'Forbidden');
    END IF;
    DELETE FROM rubrics WHERE id = p_id;
  END delete_rubric;

END pkg_rubrics;
/

------------------------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_classrooms AS
  PROCEDURE list_classrooms(p_teacher_id VARCHAR2, p_result OUT CLOB);
  PROCEDURE create_classroom(p_teacher_id VARCHAR2, p_name VARCHAR2, p_subject VARCHAR2, p_students CLOB, p_result OUT CLOB);
  PROCEDURE update_classroom(p_id VARCHAR2, p_teacher_id VARCHAR2, p_name VARCHAR2, p_subject VARCHAR2, p_students CLOB, p_result OUT CLOB);
  PROCEDURE delete_classroom(p_id VARCHAR2, p_teacher_id VARCHAR2);

  PROCEDURE list_assignments(p_classroom_id VARCHAR2, p_teacher_id VARCHAR2, p_result OUT CLOB);
  PROCEDURE create_assignment(
    p_classroom_id VARCHAR2,
    p_teacher_id   VARCHAR2,
    p_title        VARCHAR2,
    p_description  VARCHAR2,
    p_due_date     TIMESTAMP WITH TIME ZONE,
    p_rubric_id    VARCHAR2,
    p_result       OUT CLOB);
END pkg_classrooms;
/

CREATE OR REPLACE PACKAGE BODY pkg_classrooms AS

  FUNCTION classroom_obj(c classrooms%ROWTYPE) RETURN JSON_OBJECT_T IS
    o         JSON_OBJECT_T := JSON_OBJECT_T();
    l_students JSON_ARRAY_T := JSON_ARRAY_T();
  BEGIN
    pkg_util.put_str(o, '_id', c.id);
    pkg_util.put_str(o, 'name', c.name);
    pkg_util.put_str(o, 'subject', c.subject);
    pkg_util.put_str(o, 'teacher', c.teacher_id);
    FOR s IN (SELECT student_id FROM classroom_students WHERE classroom_id = c.id ORDER BY student_id) LOOP
      l_students.append(s.student_id);
    END LOOP;
    o.put('students', l_students);
    pkg_util.put_ts(o, 'createdAt', c.created_at);
    pkg_util.put_ts(o, 'updatedAt', c.updated_at);
    RETURN o;
  END classroom_obj;

  -- Classroom owned by the teacher, or "Not found"
  FUNCTION fetch_owned(p_id VARCHAR2, p_teacher_id VARCHAR2) RETURN classrooms%ROWTYPE IS
    c classrooms%ROWTYPE;
  BEGIN
    SELECT * INTO c FROM classrooms WHERE id = p_id AND teacher_id = p_teacher_id;
    RETURN c;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      pkg_util.fail(pkg_util.c_not_found, 'Not found');
      RETURN c;
  END fetch_owned;

  PROCEDURE replace_students(p_classroom_id VARCHAR2, p_students CLOB) IS
    l_arr JSON_ARRAY_T;
    l_sid VARCHAR2(32);
  BEGIN
    DELETE FROM classroom_students WHERE classroom_id = p_classroom_id;
    IF p_students IS NULL OR DBMS_LOB.GETLENGTH(p_students) = 0 THEN
      RETURN;
    END IF;
    l_arr := JSON_ARRAY_T(p_students);
    FOR i IN 0 .. l_arr.get_size - 1 LOOP
      l_sid := l_arr.get_string(i);
      INSERT INTO classroom_students (classroom_id, student_id)
      SELECT p_classroom_id, l_sid FROM dual
       WHERE NOT EXISTS (SELECT 1 FROM classroom_students
                          WHERE classroom_id = p_classroom_id AND student_id = l_sid);
    END LOOP;
  END replace_students;

  PROCEDURE list_classrooms(p_teacher_id VARCHAR2, p_result OUT CLOB) IS
    l_docs JSON_ARRAY_T := JSON_ARRAY_T();
    l_out  JSON_OBJECT_T := JSON_OBJECT_T();
    c      classrooms%ROWTYPE;
  BEGIN
    FOR x IN (SELECT id FROM classrooms WHERE teacher_id = p_teacher_id ORDER BY created_at DESC) LOOP
      c := fetch_owned(x.id, p_teacher_id);
      l_docs.append(classroom_obj(c));
    END LOOP;
    l_out.put('docs', l_docs);
    p_result := l_out.to_clob();
  END list_classrooms;

  PROCEDURE create_classroom(p_teacher_id VARCHAR2, p_name VARCHAR2, p_subject VARCHAR2, p_students CLOB, p_result OUT CLOB) IS
    l_id VARCHAR2(32);
    c    classrooms%ROWTYPE;
  BEGIN
    IF p_name IS NULL OR TRIM(p_name) IS NULL THEN
      pkg_util.fail(pkg_util.c_validation, 'Classroom name is required');
    END IF;
    INSERT INTO classrooms (name, subject, teacher_id)
    VALUES (TRIM(p_name), p_subject, p_teacher_id)
    RETURNING id INTO l_id;
    replace_students(l_id, p_students);
    c := fetch_owned(l_id, p_teacher_id);
    p_result := classroom_obj(c).to_clob();
  END create_classroom;

  PROCEDURE update_classroom(p_id VARCHAR2, p_teacher_id VARCHAR2, p_name VARCHAR2, p_subject VARCHAR2, p_students CLOB, p_result OUT CLOB) IS
    c classrooms%ROWTYPE;
  BEGIN
    c := fetch_owned(p_id, p_teacher_id);
    UPDATE classrooms
       SET name       = NVL(TRIM(p_name), name),
           subject    = NVL(p_subject, subject),
           updated_at = SYSTIMESTAMP
     WHERE id = p_id;
    IF p_students IS NOT NULL AND DBMS_LOB.GETLENGTH(p_students) > 0 THEN
      replace_students(p_id, p_students);
    END IF;
    c := fetch_owned(p_id, p_teacher_id);
    p_result := classroom_obj(c).to_clob();
  END update_classroom;

  PROCEDURE delete_classroom(p_id VARCHAR2, p_teacher_id VARCHAR2) IS
  BEGIN
    DELETE FROM classrooms WHERE id = p_id AND teacher_id = p_teacher_id;
  END delete_classroom;

  FUNCTION assignment_obj(a assignments%ROWTYPE) RETURN JSON_OBJECT_T IS
    o JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    pkg_util.put_str(o, '_id', a.id);
    pkg_util.put_str(o, 'title', a.title);
    pkg_util.put_str(o, 'description', a.description);
    pkg_util.put_ts (o, 'dueDate', a.due_date);
    pkg_util.put_str(o, 'rubric', a.rubric_id);
    pkg_util.put_str(o, 'classroom', a.classroom_id);
    pkg_util.put_str(o, 'createdBy', a.created_by);
    pkg_util.put_ts (o, 'createdAt', a.created_at);
    pkg_util.put_ts (o, 'updatedAt', a.updated_at);
    RETURN o;
  END assignment_obj;

  PROCEDURE list_assignments(p_classroom_id VARCHAR2, p_teacher_id VARCHAR2, p_result OUT CLOB) IS
    c      classrooms%ROWTYPE;
    a      assignments%ROWTYPE;
    l_docs JSON_ARRAY_T := JSON_ARRAY_T();
    l_out  JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    c := fetch_owned(p_classroom_id, p_teacher_id);
    FOR x IN (SELECT id FROM assignments WHERE classroom_id = p_classroom_id ORDER BY created_at DESC) LOOP
      SELECT * INTO a FROM assignments WHERE id = x.id;
      l_docs.append(assignment_obj(a));
    END LOOP;
    l_out.put('docs', l_docs);
    p_result := l_out.to_clob();
  END list_assignments;

  PROCEDURE create_assignment(
    p_classroom_id VARCHAR2,
    p_teacher_id   VARCHAR2,
    p_title        VARCHAR2,
    p_description  VARCHAR2,
    p_due_date     TIMESTAMP WITH TIME ZONE,
    p_rubric_id    VARCHAR2,
    p_result       OUT CLOB)
  IS
    c    classrooms%ROWTYPE;
    a    assignments%ROWTYPE;
    l_id VARCHAR2(32);
  BEGIN
    c := fetch_owned(p_classroom_id, p_teacher_id);
    IF p_title IS NULL OR TRIM(p_title) IS NULL THEN
      pkg_util.fail(pkg_util.c_validation, 'Assignment title is required');
    END IF;
    INSERT INTO assignments (title, description, due_date, rubric_id, classroom_id, created_by)
    VALUES (TRIM(p_title), p_description, p_due_date, p_rubric_id, p_classroom_id, p_teacher_id)
    RETURNING id INTO l_id;
    SELECT * INTO a FROM assignments WHERE id = l_id;
    p_result := assignment_obj(a).to_clob();
  END create_assignment;

END pkg_classrooms;
/
