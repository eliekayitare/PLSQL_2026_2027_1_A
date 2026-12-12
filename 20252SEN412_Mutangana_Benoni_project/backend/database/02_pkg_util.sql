-- Shared helpers: error codes, JSON builders, formatting.
--
-- Every application error is raised with RAISE_APPLICATION_ERROR in the range -20001..-20006.
-- The Node layer (src/config/database.js) maps these codes to HTTP statuses:
--   -20001 validation -> 400   -20002 not found -> 404   -20003 forbidden -> 403
--   -20004 conflict   -> 400   -20005 locked    -> 423   -20006 unauthorized -> 401

CREATE OR REPLACE PACKAGE pkg_util AS
  c_validation   CONSTANT PLS_INTEGER := -20001;
  c_not_found    CONSTANT PLS_INTEGER := -20002;
  c_forbidden    CONSTANT PLS_INTEGER := -20003;
  c_conflict     CONSTANT PLS_INTEGER := -20004;
  c_locked       CONSTANT PLS_INTEGER := -20005;
  c_unauthorized CONSTANT PLS_INTEGER := -20006;

  PROCEDURE fail(p_code PLS_INTEGER, p_message VARCHAR2);

  -- UTC ISO-8601 string (or NULL) for a timestamp
  FUNCTION iso(p_ts TIMESTAMP WITH TIME ZONE) RETURN VARCHAR2;

  -- '%text%' lower-cased with LIKE wildcards escaped (use with ESCAPE '\')
  FUNCTION like_pattern(p_text VARCHAR2) RETURN VARCHAR2;

  -- 1 when the lock is still in the future
  FUNCTION is_locked(p_lock_until TIMESTAMP WITH TIME ZONE) RETURN NUMBER;

  -- p_val limited to [p_min, p_max]; p_default when NULL
  FUNCTION clamp(p_val NUMBER, p_min NUMBER, p_max NUMBER, p_default NUMBER) RETURN NUMBER;

  PROCEDURE put_str (p_obj IN OUT NOCOPY JSON_OBJECT_T, p_key VARCHAR2, p_val VARCHAR2);
  PROCEDURE put_num (p_obj IN OUT NOCOPY JSON_OBJECT_T, p_key VARCHAR2, p_val NUMBER);
  PROCEDURE put_bool(p_obj IN OUT NOCOPY JSON_OBJECT_T, p_key VARCHAR2, p_val NUMBER);
  PROCEDURE put_ts  (p_obj IN OUT NOCOPY JSON_OBJECT_T, p_key VARCHAR2, p_val TIMESTAMP WITH TIME ZONE);
  PROCEDURE put_json(p_obj IN OUT NOCOPY JSON_OBJECT_T, p_key VARCHAR2, p_json CLOB, p_default VARCHAR2 DEFAULT '{}');

  -- Copy every key of a JSON object (given as text) into p_obj, overwriting existing keys.
  PROCEDURE merge_into(p_obj IN OUT NOCOPY JSON_OBJECT_T, p_json CLOB);

  -- Paged result shape: docs, totalDocs, limit, page, totalPages, hasNextPage, hasPrevPage
  FUNCTION page_obj(p_docs JSON_ARRAY_T, p_total NUMBER, p_page NUMBER, p_limit NUMBER) RETURN JSON_OBJECT_T;
END pkg_util;
/

CREATE OR REPLACE PACKAGE BODY pkg_util AS

  PROCEDURE fail(p_code PLS_INTEGER, p_message VARCHAR2) IS
  BEGIN
    RAISE_APPLICATION_ERROR(p_code, p_message);
  END fail;

  FUNCTION iso(p_ts TIMESTAMP WITH TIME ZONE) RETURN VARCHAR2 IS
  BEGIN
    IF p_ts IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN TO_CHAR(SYS_EXTRACT_UTC(p_ts), 'YYYY-MM-DD"T"HH24:MI:SS.FF3"Z"');
  END iso;

  FUNCTION like_pattern(p_text VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    IF p_text IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN '%' || REPLACE(REPLACE(REPLACE(LOWER(p_text), '\', '\\'), '%', '\%'), '_', '\_') || '%';
  END like_pattern;

  FUNCTION is_locked(p_lock_until TIMESTAMP WITH TIME ZONE) RETURN NUMBER IS
  BEGIN
    IF p_lock_until IS NOT NULL AND p_lock_until > SYSTIMESTAMP THEN
      RETURN 1;
    END IF;
    RETURN 0;
  END is_locked;

  FUNCTION clamp(p_val NUMBER, p_min NUMBER, p_max NUMBER, p_default NUMBER) RETURN NUMBER IS
  BEGIN
    IF p_val IS NULL THEN
      RETURN p_default;
    END IF;
    RETURN LEAST(GREATEST(p_val, p_min), p_max);
  END clamp;

  PROCEDURE put_str(p_obj IN OUT NOCOPY JSON_OBJECT_T, p_key VARCHAR2, p_val VARCHAR2) IS
  BEGIN
    IF p_val IS NULL THEN
      p_obj.put_null(p_key);
    ELSE
      p_obj.put(p_key, p_val);
    END IF;
  END put_str;

  PROCEDURE put_num(p_obj IN OUT NOCOPY JSON_OBJECT_T, p_key VARCHAR2, p_val NUMBER) IS
  BEGIN
    IF p_val IS NULL THEN
      p_obj.put_null(p_key);
    ELSE
      p_obj.put(p_key, p_val);
    END IF;
  END put_num;

  PROCEDURE put_bool(p_obj IN OUT NOCOPY JSON_OBJECT_T, p_key VARCHAR2, p_val NUMBER) IS
  BEGIN
    IF p_val IS NULL THEN
      p_obj.put_null(p_key);
    ELSIF p_val = 1 THEN
      p_obj.put(p_key, TRUE);
    ELSE
      p_obj.put(p_key, FALSE);
    END IF;
  END put_bool;

  PROCEDURE put_ts(p_obj IN OUT NOCOPY JSON_OBJECT_T, p_key VARCHAR2, p_val TIMESTAMP WITH TIME ZONE) IS
  BEGIN
    put_str(p_obj, p_key, iso(p_val));
  END put_ts;

  PROCEDURE put_json(p_obj IN OUT NOCOPY JSON_OBJECT_T, p_key VARCHAR2, p_json CLOB, p_default VARCHAR2 DEFAULT '{}') IS
  BEGIN
    IF p_json IS NULL OR DBMS_LOB.GETLENGTH(p_json) = 0 THEN
      p_obj.put(p_key, JSON_ELEMENT_T.parse(p_default));
    ELSE
      p_obj.put(p_key, JSON_ELEMENT_T.parse(p_json));
    END IF;
  END put_json;

  PROCEDURE merge_into(p_obj IN OUT NOCOPY JSON_OBJECT_T, p_json CLOB) IS
    l_src  JSON_OBJECT_T;
    l_keys JSON_KEY_LIST;
  BEGIN
    IF p_json IS NULL OR DBMS_LOB.GETLENGTH(p_json) = 0 THEN
      RETURN;
    END IF;
    l_src  := JSON_OBJECT_T(p_json);
    l_keys := l_src.get_keys;
    FOR i IN 1 .. l_keys.COUNT LOOP
      IF p_obj.has(l_keys(i)) THEN
        p_obj.remove(l_keys(i));
      END IF;
      p_obj.put(l_keys(i), l_src.get(l_keys(i)));
    END LOOP;
  END merge_into;

  FUNCTION page_obj(p_docs JSON_ARRAY_T, p_total NUMBER, p_page NUMBER, p_limit NUMBER) RETURN JSON_OBJECT_T IS
    l_obj   JSON_OBJECT_T := JSON_OBJECT_T();
    l_pages NUMBER := CASE WHEN p_limit > 0 THEN CEIL(p_total / p_limit) ELSE 0 END;
  BEGIN
    l_obj.put('docs', p_docs);
    l_obj.put('totalDocs', p_total);
    l_obj.put('limit', p_limit);
    l_obj.put('page', p_page);
    l_obj.put('totalPages', l_pages);
    IF p_page < l_pages THEN
      l_obj.put('hasNextPage', TRUE);
    ELSE
      l_obj.put('hasNextPage', FALSE);
    END IF;
    IF p_page > 1 THEN
      l_obj.put('hasPrevPage', TRUE);
    ELSE
      l_obj.put('hasPrevPage', FALSE);
    END IF;
    RETURN l_obj;
  END page_obj;

END pkg_util;
/
