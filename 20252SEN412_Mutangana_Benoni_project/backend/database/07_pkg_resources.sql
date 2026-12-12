-- Learning resources: search, CRUD with owner checks, ratings, bookmarks, download counter.

CREATE OR REPLACE PACKAGE pkg_resources AS
  PROCEDURE list_resources(
    p_search   VARCHAR2,
    p_subject  VARCHAR2,
    p_type     VARCHAR2,
    p_level    VARCHAR2,
    p_category VARCHAR2,
    p_page     NUMBER,
    p_limit    NUMBER,
    p_sort     VARCHAR2,
    p_result   OUT CLOB);

  -- Also counts a view
  PROCEDURE get_resource(p_id VARCHAR2, p_result OUT CLOB);

  PROCEDURE create_resource(
    p_user_id        VARCHAR2,
    p_title          VARCHAR2,
    p_description    VARCHAR2,
    p_type           VARCHAR2,
    p_subject        VARCHAR2,
    p_category       VARCHAR2,
    p_level          VARCHAR2,
    p_author         VARCHAR2,
    p_publisher      VARCHAR2,
    p_published_date TIMESTAMP WITH TIME ZONE,
    p_url            VARCHAR2,
    p_file_url       VARCHAR2,
    p_thumbnail_url  VARCHAR2,
    p_tags           VARCHAR2,
    p_study_group_id VARCHAR2,
    p_is_public      NUMBER,
    p_metadata       CLOB,
    p_result         OUT CLOB);

  PROCEDURE update_resource(
    p_id             VARCHAR2,
    p_user_id        VARCHAR2,
    p_title          VARCHAR2,
    p_description    VARCHAR2,
    p_type           VARCHAR2,
    p_subject        VARCHAR2,
    p_category       VARCHAR2,
    p_level          VARCHAR2,
    p_author         VARCHAR2,
    p_publisher      VARCHAR2,
    p_published_date TIMESTAMP WITH TIME ZONE,
    p_url            VARCHAR2,
    p_file_url       VARCHAR2,
    p_thumbnail_url  VARCHAR2,
    p_tags           VARCHAR2,
    p_study_group_id VARCHAR2,
    p_is_public      NUMBER,
    p_metadata       CLOB,
    p_result         OUT CLOB);

  PROCEDURE delete_resource(p_id VARCHAR2, p_user_id VARCHAR2);
  PROCEDURE add_rating(p_id VARCHAR2, p_user_id VARCHAR2, p_rating NUMBER, p_review VARCHAR2, p_result OUT CLOB);
  PROCEDURE toggle_bookmark(p_id VARCHAR2, p_user_id VARCHAR2, p_result OUT CLOB);
  PROCEDURE record_download(p_id VARCHAR2);
END pkg_resources;
/

CREATE OR REPLACE PACKAGE BODY pkg_resources AS

  FUNCTION fetch_resource(p_id VARCHAR2) RETURN resources%ROWTYPE IS
    r resources%ROWTYPE;
  BEGIN
    SELECT * INTO r FROM resources WHERE id = p_id;
    RETURN r;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      pkg_util.fail(pkg_util.c_not_found, 'Resource not found');
      RETURN r;
  END fetch_resource;

  -- Small user object ({_id, firstName, lastName, avatar[, email]})
  FUNCTION user_ref(p_user_id VARCHAR2, p_with_email BOOLEAN DEFAULT FALSE) RETURN JSON_OBJECT_T IS
    u        users%ROWTYPE;
    l_obj    JSON_OBJECT_T := JSON_OBJECT_T();
    l_avatar JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    SELECT * INTO u FROM users WHERE id = p_user_id;
    pkg_util.put_str(l_obj, '_id', u.id);
    pkg_util.put_str(l_obj, 'firstName', u.first_name);
    pkg_util.put_str(l_obj, 'lastName', u.last_name);
    pkg_util.put_str(l_avatar, 'url', u.avatar_url);
    pkg_util.put_str(l_avatar, 'public_id', u.avatar_public_id);
    l_obj.put('avatar', l_avatar);
    IF p_with_email THEN
      pkg_util.put_str(l_obj, 'email', u.email);
    END IF;
    RETURN l_obj;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END user_ref;

  FUNCTION resource_obj(r resources%ROWTYPE, p_detail BOOLEAN) RETURN JSON_OBJECT_T IS
    o         JSON_OBJECT_T := JSON_OBJECT_T();
    l_uploader JSON_OBJECT_T;
    l_ratings JSON_ARRAY_T := JSON_ARRAY_T();
    l_marks   JSON_ARRAY_T := JSON_ARRAY_T();
    l_rating  JSON_OBJECT_T;
    l_user    JSON_OBJECT_T;
  BEGIN
    pkg_util.put_str(o, '_id', r.id);
    pkg_util.put_str(o, 'title', r.title);
    pkg_util.put_str(o, 'description', r.description);
    pkg_util.put_str(o, 'type', r.res_type);
    pkg_util.put_str(o, 'subject', r.subject);
    pkg_util.put_str(o, 'category', r.category);
    pkg_util.put_str(o, 'level', r.res_level);
    pkg_util.put_str(o, 'author', r.author);
    pkg_util.put_str(o, 'publisher', r.publisher);
    pkg_util.put_ts (o, 'publishedDate', r.published_date);
    pkg_util.put_str(o, 'url', r.url);
    pkg_util.put_str(o, 'fileUrl', r.file_url);
    pkg_util.put_str(o, 'thumbnailUrl', r.thumbnail_url);
    pkg_util.put_json(o, 'tags', r.tags, '[]');

    l_uploader := user_ref(r.uploaded_by, p_detail);
    IF l_uploader IS NULL THEN
      pkg_util.put_str(o, 'uploadedBy', r.uploaded_by);
    ELSE
      o.put('uploadedBy', l_uploader);
    END IF;

    pkg_util.put_str (o, 'studyGroup', r.study_group_id);
    pkg_util.put_bool(o, 'isPublic', r.is_public);
    pkg_util.put_num (o, 'averageRating', r.average_rating);
    pkg_util.put_num (o, 'totalRatings', r.total_ratings);
    pkg_util.put_num (o, 'views', r.view_count);
    pkg_util.put_num (o, 'downloads', r.downloads);

    IF p_detail THEN
      FOR x IN (SELECT user_id, rating, review, created_at
                  FROM resource_ratings WHERE resource_id = r.id ORDER BY created_at) LOOP
        l_rating := JSON_OBJECT_T();
        l_user   := user_ref(x.user_id);
        IF l_user IS NULL THEN
          pkg_util.put_str(l_rating, 'user', x.user_id);
        ELSE
          l_rating.put('user', l_user);
        END IF;
        pkg_util.put_num(l_rating, 'rating', x.rating);
        pkg_util.put_str(l_rating, 'review', x.review);
        pkg_util.put_ts (l_rating, 'createdAt', x.created_at);
        l_ratings.append(l_rating);
      END LOOP;
      o.put('ratings', l_ratings);
    END IF;

    FOR b IN (SELECT user_id FROM resource_bookmarks WHERE resource_id = r.id) LOOP
      l_marks.append(b.user_id);
    END LOOP;
    o.put('bookmarks', l_marks);

    pkg_util.put_json(o, 'metadata', r.metadata, '{}');
    pkg_util.put_ts  (o, 'createdAt', r.created_at);
    pkg_util.put_ts  (o, 'updatedAt', r.updated_at);
    RETURN o;
  END resource_obj;

  ----------------------------------------------------------------------------------------
  PROCEDURE list_resources(
    p_search   VARCHAR2,
    p_subject  VARCHAR2,
    p_type     VARCHAR2,
    p_level    VARCHAR2,
    p_category VARCHAR2,
    p_page     NUMBER,
    p_limit    NUMBER,
    p_sort     VARCHAR2,
    p_result   OUT CLOB)
  IS
    l_page    NUMBER := GREATEST(NVL(TRUNC(p_page), 1), 1);
    l_limit   NUMBER := TRUNC(pkg_util.clamp(p_limit, 1, 100, 20));
    l_search  VARCHAR2(600) := pkg_util.like_pattern(p_search);
    l_subject VARCHAR2(600) := pkg_util.like_pattern(p_subject);
    l_sort    VARCHAR2(50)  := NVL(p_sort, '-createdAt');
    l_dir     VARCHAR2(4)   := 'ASC';
    l_col     VARCHAR2(30);
    l_where   CONSTANT VARCHAR2(2000) :=
      ' WHERE is_public = 1' ||
      ' AND (:s0 IS NULL OR LOWER(title) LIKE :s1 ESCAPE ''\'' OR LOWER(description) LIKE :s2 ESCAPE ''\'' OR LOWER(tags) LIKE :s3 ESCAPE ''\'')' ||
      ' AND (:b0 IS NULL OR LOWER(subject) LIKE :b1 ESCAPE ''\'')' ||
      ' AND (:t0 IS NULL OR res_type = :t1)' ||
      ' AND (:l0 IS NULL OR res_level IN (:l1, ''all''))' ||
      ' AND (:c0 IS NULL OR category = :c1)';
    l_total   NUMBER;
    l_cur     SYS_REFCURSOR;
    l_id      VARCHAR2(32);
    l_docs    JSON_ARRAY_T := JSON_ARRAY_T();
    l_out     JSON_OBJECT_T := JSON_OBJECT_T();
    r         resources%ROWTYPE;
  BEGIN
    IF SUBSTR(l_sort, 1, 1) = '-' THEN
      l_dir  := 'DESC';
      l_sort := SUBSTR(l_sort, 2);
    END IF;
    l_col := CASE l_sort
               WHEN 'createdAt'     THEN 'created_at'
               WHEN 'updatedAt'     THEN 'updated_at'
               WHEN 'averageRating' THEN 'average_rating'
               WHEN 'views'         THEN 'view_count'
               WHEN 'downloads'     THEN 'downloads'
               WHEN 'title'         THEN 'title'
               ELSE 'created_at'
             END;

    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM resources' || l_where
      INTO l_total
      USING l_search, l_search, l_search, l_search,
            l_subject, l_subject, p_type, p_type, p_level, p_level, p_category, p_category;

    OPEN l_cur FOR
      'SELECT id FROM (SELECT id, ROW_NUMBER() OVER (ORDER BY ' || l_col || ' ' || l_dir || ', id) AS rn FROM resources' ||
      l_where || ') WHERE rn > :lo AND rn <= :hi ORDER BY rn'
      USING l_search, l_search, l_search, l_search,
            l_subject, l_subject, p_type, p_type, p_level, p_level, p_category, p_category,
            (l_page - 1) * l_limit, l_page * l_limit;
    LOOP
      FETCH l_cur INTO l_id;
      EXIT WHEN l_cur%NOTFOUND;
      r := fetch_resource(l_id);
      l_docs.append(resource_obj(r, FALSE));
    END LOOP;
    CLOSE l_cur;

    l_out.put('docs', l_docs);
    l_out.put('total', l_total);
    l_out.put('page', l_page);
    l_out.put('pages', CEIL(l_total / l_limit));
    p_result := l_out.to_clob();
  END list_resources;

  PROCEDURE get_resource(p_id VARCHAR2, p_result OUT CLOB) IS
    r resources%ROWTYPE;
  BEGIN
    UPDATE resources SET view_count = view_count + 1 WHERE id = p_id;
    IF SQL%ROWCOUNT = 0 THEN
      pkg_util.fail(pkg_util.c_not_found, 'Resource not found');
    END IF;
    r := fetch_resource(p_id);
    p_result := resource_obj(r, TRUE).to_clob();
  END get_resource;

  PROCEDURE create_resource(
    p_user_id        VARCHAR2,
    p_title          VARCHAR2,
    p_description    VARCHAR2,
    p_type           VARCHAR2,
    p_subject        VARCHAR2,
    p_category       VARCHAR2,
    p_level          VARCHAR2,
    p_author         VARCHAR2,
    p_publisher      VARCHAR2,
    p_published_date TIMESTAMP WITH TIME ZONE,
    p_url            VARCHAR2,
    p_file_url       VARCHAR2,
    p_thumbnail_url  VARCHAR2,
    p_tags           VARCHAR2,
    p_study_group_id VARCHAR2,
    p_is_public      NUMBER,
    p_metadata       CLOB,
    p_result         OUT CLOB)
  IS
    l_id VARCHAR2(32);
    r    resources%ROWTYPE;
  BEGIN
    IF p_title IS NULL OR TRIM(p_title) IS NULL THEN
      pkg_util.fail(pkg_util.c_validation, 'Resource title is required');
    END IF;
    IF p_type IS NULL THEN
      pkg_util.fail(pkg_util.c_validation, 'Resource type is required');
    END IF;
    IF p_subject IS NULL OR TRIM(p_subject) IS NULL THEN
      pkg_util.fail(pkg_util.c_validation, 'Subject is required');
    END IF;

    INSERT INTO resources (title, description, res_type, subject, category, res_level, author, publisher,
                           published_date, url, file_url, thumbnail_url, tags, uploaded_by, study_group_id,
                           is_public, metadata)
    VALUES (TRIM(p_title), p_description, p_type, TRIM(p_subject), NVL(p_category, 'study_material'),
            NVL(p_level, 'all'), p_author, p_publisher, p_published_date, p_url, p_file_url, p_thumbnail_url,
            NVL(p_tags, '[]'), p_user_id, p_study_group_id, NVL(p_is_public, 1),
            NVL(p_metadata, TO_CLOB('{"language":"English"}')))
    RETURNING id INTO l_id;

    r := fetch_resource(l_id);
    p_result := resource_obj(r, TRUE).to_clob();
  END create_resource;

  PROCEDURE update_resource(
    p_id             VARCHAR2,
    p_user_id        VARCHAR2,
    p_title          VARCHAR2,
    p_description    VARCHAR2,
    p_type           VARCHAR2,
    p_subject        VARCHAR2,
    p_category       VARCHAR2,
    p_level          VARCHAR2,
    p_author         VARCHAR2,
    p_publisher      VARCHAR2,
    p_published_date TIMESTAMP WITH TIME ZONE,
    p_url            VARCHAR2,
    p_file_url       VARCHAR2,
    p_thumbnail_url  VARCHAR2,
    p_tags           VARCHAR2,
    p_study_group_id VARCHAR2,
    p_is_public      NUMBER,
    p_metadata       CLOB,
    p_result         OUT CLOB)
  IS
    r resources%ROWTYPE;
  BEGIN
    r := fetch_resource(p_id);
    IF r.uploaded_by <> p_user_id THEN
      pkg_util.fail(pkg_util.c_forbidden, 'Not authorized to update this resource');
    END IF;

    UPDATE resources
       SET title          = NVL(TRIM(p_title), title),
           description    = NVL(p_description, description),
           res_type       = NVL(p_type, res_type),
           subject        = NVL(TRIM(p_subject), subject),
           category       = NVL(p_category, category),
           res_level      = NVL(p_level, res_level),
           author         = NVL(p_author, author),
           publisher      = NVL(p_publisher, publisher),
           published_date = NVL(p_published_date, published_date),
           url            = NVL(p_url, url),
           file_url       = NVL(p_file_url, file_url),
           thumbnail_url  = NVL(p_thumbnail_url, thumbnail_url),
           tags           = NVL(p_tags, tags),
           study_group_id = NVL(p_study_group_id, study_group_id),
           is_public      = NVL(p_is_public, is_public),
           metadata       = NVL(p_metadata, metadata),
           updated_at     = SYSTIMESTAMP
     WHERE id = p_id;

    r := fetch_resource(p_id);
    p_result := resource_obj(r, TRUE).to_clob();
  END update_resource;

  PROCEDURE delete_resource(p_id VARCHAR2, p_user_id VARCHAR2) IS
    r resources%ROWTYPE;
  BEGIN
    r := fetch_resource(p_id);
    IF r.uploaded_by <> p_user_id THEN
      pkg_util.fail(pkg_util.c_forbidden, 'Not authorized to delete this resource');
    END IF;
    DELETE FROM resources WHERE id = p_id;
  END delete_resource;

  PROCEDURE add_rating(p_id VARCHAR2, p_user_id VARCHAR2, p_rating NUMBER, p_review VARCHAR2, p_result OUT CLOB) IS
    r resources%ROWTYPE;
  BEGIN
    IF p_rating IS NULL OR p_rating < 1 OR p_rating > 5 THEN
      pkg_util.fail(pkg_util.c_validation, 'Rating must be between 1 and 5');
    END IF;
    r := fetch_resource(p_id);

    MERGE INTO resource_ratings t
    USING (SELECT p_id AS resource_id, p_user_id AS user_id FROM dual) d
       ON (t.resource_id = d.resource_id AND t.user_id = d.user_id)
     WHEN MATCHED THEN UPDATE SET t.rating = TRUNC(p_rating), t.review = p_review
     WHEN NOT MATCHED THEN INSERT (resource_id, user_id, rating, review)
          VALUES (d.resource_id, d.user_id, TRUNC(p_rating), p_review);

    UPDATE resources
       SET average_rating = (SELECT ROUND(AVG(rating), 2) FROM resource_ratings WHERE resource_id = p_id),
           total_ratings  = (SELECT COUNT(*) FROM resource_ratings WHERE resource_id = p_id),
           updated_at     = SYSTIMESTAMP
     WHERE id = p_id;

    r := fetch_resource(p_id);
    p_result := resource_obj(r, TRUE).to_clob();
  END add_rating;

  PROCEDURE toggle_bookmark(p_id VARCHAR2, p_user_id VARCHAR2, p_result OUT CLOB) IS
    r     resources%ROWTYPE;
    l_out JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    r := fetch_resource(p_id);
    DELETE FROM resource_bookmarks WHERE resource_id = p_id AND user_id = p_user_id;
    IF SQL%ROWCOUNT > 0 THEN
      l_out.put('isBookmarked', FALSE);
    ELSE
      INSERT INTO resource_bookmarks (resource_id, user_id) VALUES (p_id, p_user_id);
      l_out.put('isBookmarked', TRUE);
    END IF;
    p_result := l_out.to_clob();
  END toggle_bookmark;

  PROCEDURE record_download(p_id VARCHAR2) IS
  BEGIN
    UPDATE resources SET downloads = downloads + 1 WHERE id = p_id;
    IF SQL%ROWCOUNT = 0 THEN
      pkg_util.fail(pkg_util.c_not_found, 'Resource not found');
    END IF;
  END record_download;

END pkg_resources;
/
