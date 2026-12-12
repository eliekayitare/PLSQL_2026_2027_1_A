-- Study groups: listing, creation and member-only detail.

CREATE OR REPLACE PACKAGE pkg_study_groups AS
  PROCEDURE list_groups(p_user_id VARCHAR2, p_result OUT CLOB);

  PROCEDURE create_group(
    p_user_id     VARCHAR2,
    p_name        VARCHAR2,
    p_subject     VARCHAR2,
    p_level       VARCHAR2,
    p_description VARCHAR2,
    p_result      OUT CLOB);

  PROCEDURE get_group(p_id VARCHAR2, p_user_id VARCHAR2, p_result OUT CLOB);
END pkg_study_groups;
/

CREATE OR REPLACE PACKAGE BODY pkg_study_groups AS

  PROCEDURE list_groups(p_user_id VARCHAR2, p_result OUT CLOB) IS
    l_docs CLOB;
    l_cnt  NUMBER;
    l_out  JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    SELECT NVL(JSON_ARRAYAGG(
             JSON_OBJECT(
               '_id'         VALUE g.id,
               'name'        VALUE g.name,
               'subject'     VALUE g.subject,
               'level'       VALUE g.group_level,
               'memberCount' VALUE (SELECT COUNT(*) FROM study_group_members x
                                     WHERE x.group_id = g.id AND x.is_active = 1)
               RETURNING CLOB) FORMAT JSON
             ORDER BY g.created_at DESC RETURNING CLOB), TO_CLOB('[]')),
           COUNT(*)
      INTO l_docs, l_cnt
      FROM study_groups g
     WHERE g.is_active = 1
       AND (g.creator_id = p_user_id
            OR EXISTS (SELECT 1 FROM study_group_members m
                        WHERE m.group_id = g.id AND m.user_id = p_user_id AND m.is_active = 1));

    l_out.put('docs', JSON_ELEMENT_T.parse(l_docs));
    l_out.put('totalDocs', l_cnt);
    p_result := l_out.to_clob();
  END list_groups;

  PROCEDURE create_group(
    p_user_id     VARCHAR2,
    p_name        VARCHAR2,
    p_subject     VARCHAR2,
    p_level       VARCHAR2,
    p_description VARCHAR2,
    p_result      OUT CLOB)
  IS
    l_id    VARCHAR2(32);
    l_desc  VARCHAR2(500);
    l_out   JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    IF p_name IS NULL OR TRIM(p_name) IS NULL THEN
      pkg_util.fail(pkg_util.c_validation, 'Study group name is required');
    END IF;
    IF p_subject IS NULL OR TRIM(p_subject) IS NULL THEN
      pkg_util.fail(pkg_util.c_validation, 'Subject is required');
    END IF;
    IF p_level IS NULL THEN
      pkg_util.fail(pkg_util.c_validation, 'Level is required');
    END IF;

    l_desc := SUBSTR(NVL(p_description, p_subject || ' ' || p_level || ' group'), 1, 500);

    INSERT INTO study_groups (name, description, subject, group_level, creator_id)
    VALUES (TRIM(p_name), l_desc, TRIM(p_subject), p_level, p_user_id)
    RETURNING id INTO l_id;

    INSERT INTO study_group_members (group_id, user_id, member_role, is_active)
    VALUES (l_id, p_user_id, 'admin', 1);

    pkg_util.put_str(l_out, '_id', l_id);
    pkg_util.put_str(l_out, 'name', TRIM(p_name));
    pkg_util.put_str(l_out, 'subject', TRIM(p_subject));
    pkg_util.put_str(l_out, 'level', p_level);
    pkg_util.put_num(l_out, 'memberCount', 1);
    p_result := l_out.to_clob();
  END create_group;

  PROCEDURE get_group(p_id VARCHAR2, p_user_id VARCHAR2, p_result OUT CLOB) IS
    g         study_groups%ROWTYPE;
    l_member  NUMBER;
    l_members JSON_ARRAY_T := JSON_ARRAY_T();
    l_obj     JSON_OBJECT_T;
    l_avatar  JSON_OBJECT_T;
    l_out     JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    BEGIN
      SELECT * INTO g FROM study_groups WHERE id = p_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        pkg_util.fail(pkg_util.c_not_found, 'Group not found');
    END;

    SELECT COUNT(*) INTO l_member
      FROM study_group_members
     WHERE group_id = p_id AND user_id = p_user_id AND is_active = 1;
    IF g.creator_id <> p_user_id AND l_member = 0 THEN
      pkg_util.fail(pkg_util.c_forbidden, 'Not a member of this group');
    END IF;

    FOR m IN (SELECT u.id, u.first_name, u.last_name, u.avatar_url, u.avatar_public_id, gm.member_role
                FROM study_group_members gm
                JOIN users u ON u.id = gm.user_id
               WHERE gm.group_id = p_id AND gm.is_active = 1
               ORDER BY gm.joined_at) LOOP
      l_obj    := JSON_OBJECT_T();
      l_avatar := JSON_OBJECT_T();
      pkg_util.put_str(l_obj, 'id', m.id);
      pkg_util.put_str(l_obj, 'firstName', m.first_name);
      pkg_util.put_str(l_obj, 'lastName', m.last_name);
      pkg_util.put_str(l_avatar, 'url', m.avatar_url);
      pkg_util.put_str(l_avatar, 'public_id', m.avatar_public_id);
      l_obj.put('avatar', l_avatar);
      pkg_util.put_str(l_obj, 'role', m.member_role);
      l_members.append(l_obj);
    END LOOP;

    pkg_util.put_str(l_out, '_id', g.id);
    pkg_util.put_str(l_out, 'name', g.name);
    pkg_util.put_str(l_out, 'subject', g.subject);
    pkg_util.put_str(l_out, 'level', g.group_level);
    l_out.put('members', l_members);
    p_result := l_out.to_clob();
  END get_group;

END pkg_study_groups;
/
