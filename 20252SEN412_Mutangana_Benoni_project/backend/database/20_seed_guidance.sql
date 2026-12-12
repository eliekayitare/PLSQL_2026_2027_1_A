-- SAMPLE guidance data. The pathway and programme entries below are examples written for this
-- project so the recommendation logic can be shown working. The subject lists and minimum marks
-- are NOT official: replace them with the real criteria from REB, RTB, the University of Rwanda
-- and the Higher Education Council before anyone relies on the advice.

DECLARE
  c_note CONSTANT VARCHAR2(200) := 'SAMPLE data for demonstration. Replace with official criteria.';
  l_id   VARCHAR2(32);

  PROCEDURE alias(p_alias VARCHAR2, p_canon VARCHAR2) IS
  BEGIN
    INSERT INTO subject_aliases (alias, canonical) VALUES (p_alias, p_canon);
  END alias;

  PROCEDURE interest(p_code VARCHAR2, p_name VARCHAR2) IS
  BEGIN
    INSERT INTO interests (code, name) VALUES (p_code, p_name);
  END interest;

  FUNCTION add_pathway(p_code VARCHAR2, p_name VARCHAR2, p_desc VARCHAR2) RETURN VARCHAR2 IS
    l_pid VARCHAR2(32);
  BEGIN
    INSERT INTO pathways (code, name, description, source_note)
    VALUES (p_code, p_name, p_desc, c_note) RETURNING id INTO l_pid;
    RETURN l_pid;
  END add_pathway;

  PROCEDURE pw_req(p_id VARCHAR2, p_subject VARCHAR2, p_min NUMBER, p_weight NUMBER DEFAULT 1) IS
  BEGIN
    INSERT INTO pathway_requirements (pathway_id, subject_name, min_mark, weight)
    VALUES (p_id, p_subject, p_min, p_weight);
  END pw_req;

  PROCEDURE pw_int(p_id VARCHAR2, p_code VARCHAR2) IS
  BEGIN
    INSERT INTO pathway_interests (pathway_id, interest_code) VALUES (p_id, p_code);
  END pw_int;

  FUNCTION add_prog(p_inst VARCHAR2, p_name VARCHAR2, p_level VARCHAR2, p_avg NUMBER, p_desc VARCHAR2)
    RETURN VARCHAR2 IS
    l_pid VARCHAR2(32);
  BEGIN
    INSERT INTO programmes (institution, name, entry_level, min_average, description, source_note)
    VALUES (p_inst, p_name, p_level, p_avg, p_desc, c_note) RETURNING id INTO l_pid;
    RETURN l_pid;
  END add_prog;

  PROCEDURE pg_req(p_id VARCHAR2, p_subject VARCHAR2, p_min NUMBER, p_weight NUMBER DEFAULT 1) IS
  BEGIN
    INSERT INTO programme_requirements (programme_id, subject_name, min_mark, weight)
    VALUES (p_id, p_subject, p_min, p_weight);
  END pg_req;

  PROCEDURE pg_int(p_id VARCHAR2, p_code VARCHAR2) IS
  BEGIN
    INSERT INTO programme_interests (programme_id, interest_code) VALUES (p_id, p_code);
  END pg_int;
BEGIN
  -- spellings found on school reports
  alias('maths', 'mathematics');   alias('math', 'mathematics');   alias('mathematic', 'mathematics');
  alias('bio', 'biology');         alias('chem', 'chemistry');     alias('phys', 'physics');
  alias('geo', 'geography');       alias('hist', 'history');       alias('eng', 'english');
  alias('kiny', 'kinyarwanda');    alias('ict', 'computer science'); alias('computing', 'computer science');
  alias('econ', 'economics');      alias('literature in english', 'literature');

  interest('science', 'Science');
  interest('technology', 'Technology and computing');
  interest('engineering', 'Engineering and building');
  interest('health', 'Health and medicine');
  interest('business', 'Business and economics');
  interest('agriculture', 'Agriculture');
  interest('education', 'Teaching and education');
  interest('languages', 'Languages and communication');
  interest('humanities', 'Law, history and society');
  interest('arts', 'Arts and creativity');

  ------------------------------------------------------------------ S3 pathways
  l_id := add_pathway('MPC', 'Mathematics, Physics, Computer Science (MPC)', 'Science combination leading to engineering, computing and technology studies.');
  pw_req(l_id, 'Mathematics', 60, 2); pw_req(l_id, 'Physics', 55, 2); pw_req(l_id, 'Chemistry', 50);
  pw_int(l_id, 'technology'); pw_int(l_id, 'engineering'); pw_int(l_id, 'science');

  l_id := add_pathway('PCB', 'Physics, Chemistry, Biology (PCB)', 'Science combination leading to medicine, health sciences and the natural sciences.');
  pw_req(l_id, 'Physics', 55); pw_req(l_id, 'Chemistry', 55); pw_req(l_id, 'Biology', 55);
  pw_int(l_id, 'health'); pw_int(l_id, 'science');

  l_id := add_pathway('MCB', 'Mathematics, Chemistry, Biology (MCB)', 'Science combination leading to health, agriculture and life sciences.');
  pw_req(l_id, 'Mathematics', 55); pw_req(l_id, 'Chemistry', 55); pw_req(l_id, 'Biology', 55);
  pw_int(l_id, 'health'); pw_int(l_id, 'agriculture'); pw_int(l_id, 'science');

  l_id := add_pathway('MEG', 'Mathematics, Economics, Geography (MEG)', 'Combination for business, economics and planning studies.');
  pw_req(l_id, 'Mathematics', 55, 2); pw_req(l_id, 'Geography', 50); pw_req(l_id, 'English', 50);
  pw_int(l_id, 'business'); pw_int(l_id, 'humanities');

  l_id := add_pathway('HEG', 'History, Economics, Geography (HEG)', 'Combination for social sciences, law and public administration.');
  pw_req(l_id, 'History', 55); pw_req(l_id, 'Geography', 55); pw_req(l_id, 'English', 50);
  pw_int(l_id, 'humanities'); pw_int(l_id, 'business');

  l_id := add_pathway('HEL', 'History, Economics, Literature (HEL)', 'Combination for languages, communication, law and education.');
  pw_req(l_id, 'History', 55); pw_req(l_id, 'English', 60, 2); pw_req(l_id, 'Kinyarwanda', 50);
  pw_int(l_id, 'languages'); pw_int(l_id, 'humanities'); pw_int(l_id, 'arts'); pw_int(l_id, 'education');

  l_id := add_pathway('TVET', 'Technical and vocational education (TVET)', 'Practical trades such as ICT, electricity, construction and agriculture.');
  pw_req(l_id, 'Mathematics', 45); pw_req(l_id, 'Physics', 45); pw_req(l_id, 'English', 40);
  pw_int(l_id, 'technology'); pw_int(l_id, 'engineering');

  l_id := add_pathway('TTC', 'Teacher training (TTC)', 'Training to teach in nursery and primary schools.');
  pw_req(l_id, 'English', 50); pw_req(l_id, 'Kinyarwanda', 50); pw_req(l_id, 'Mathematics', 45);
  pw_int(l_id, 'education'); pw_int(l_id, 'languages');

  ------------------------------------------------------------------ S6 university programmes
  l_id := add_prog('University of Rwanda (sample entry)', 'BSc Computer Science', 'S6', 55, 'Software, data and computing systems.');
  pg_req(l_id, 'Mathematics', 60, 2); pg_req(l_id, 'Physics', 50); pg_req(l_id, 'English', 50);
  pg_int(l_id, 'technology'); pg_int(l_id, 'science');

  l_id := add_prog('University of Rwanda (sample entry)', 'BSc Civil Engineering', 'S6', 60, 'Design and construction of roads, buildings and water systems.');
  pg_req(l_id, 'Mathematics', 65, 2); pg_req(l_id, 'Physics', 60, 2); pg_req(l_id, 'Chemistry', 50);
  pg_int(l_id, 'engineering'); pg_int(l_id, 'technology');

  l_id := add_prog('University of Rwanda (sample entry)', 'Medicine and Surgery', 'S6', 70, 'Training of medical doctors.');
  pg_req(l_id, 'Biology', 70, 2); pg_req(l_id, 'Chemistry', 70, 2); pg_req(l_id, 'Physics', 60);
  pg_int(l_id, 'health'); pg_int(l_id, 'science');

  l_id := add_prog('University of Rwanda (sample entry)', 'Nursing', 'S6', 55, 'Patient care and community health.');
  pg_req(l_id, 'Biology', 60); pg_req(l_id, 'Chemistry', 55); pg_req(l_id, 'English', 50);
  pg_int(l_id, 'health');

  l_id := add_prog('University of Rwanda (sample entry)', 'Bachelor of Business Administration', 'S6', 50, 'Management, finance and entrepreneurship.');
  pg_req(l_id, 'Mathematics', 50); pg_req(l_id, 'English', 55); pg_req(l_id, 'Economics', 55);
  pg_int(l_id, 'business');

  l_id := add_prog('University of Rwanda (sample entry)', 'BSc Agriculture', 'S6', 50, 'Crop and animal production and agribusiness.');
  pg_req(l_id, 'Biology', 55); pg_req(l_id, 'Chemistry', 50); pg_req(l_id, 'Mathematics', 45);
  pg_int(l_id, 'agriculture'); pg_int(l_id, 'science');

  l_id := add_prog('University of Rwanda (sample entry)', 'Bachelor of Education (English)', 'S6', 50, 'Training to teach English in secondary schools.');
  pg_req(l_id, 'English', 65, 2); pg_req(l_id, 'Kinyarwanda', 50); pg_req(l_id, 'History', 45);
  pg_int(l_id, 'education'); pg_int(l_id, 'languages');

  l_id := add_prog('University of Rwanda (sample entry)', 'Bachelor of Laws', 'S6', 60, 'Law, justice and public service.');
  pg_req(l_id, 'English', 65, 2); pg_req(l_id, 'History', 55); pg_req(l_id, 'Kinyarwanda', 50);
  pg_int(l_id, 'humanities'); pg_int(l_id, 'languages');

  ------------------------------------------------------------------ L5 programmes
  l_id := add_prog('Example TVET or polytechnic institution (sample entry)', 'Advanced Diploma in Information Technology', 'L5', 50, 'Networks, software support and web development.');
  pg_req(l_id, 'Mathematics', 50); pg_req(l_id, 'English', 45);
  pg_int(l_id, 'technology');

  l_id := add_prog('Example TVET or polytechnic institution (sample entry)', 'Advanced Diploma in Construction Technology', 'L5', 50, 'Building, surveying and site supervision.');
  pg_req(l_id, 'Mathematics', 50); pg_req(l_id, 'Physics', 45);
  pg_int(l_id, 'engineering');

  l_id := add_prog('Example TVET or polytechnic institution (sample entry)', 'Advanced Diploma in Electrical Technology', 'L5', 50, 'Installation and maintenance of electrical systems.');
  pg_req(l_id, 'Mathematics', 50); pg_req(l_id, 'Physics', 50);
  pg_int(l_id, 'engineering'); pg_int(l_id, 'technology');

  l_id := add_prog('Example TVET or polytechnic institution (sample entry)', 'Advanced Diploma in Crop Production', 'L5', 45, 'Practical crop farming and farm management.');
  pg_req(l_id, 'Biology', 45); pg_req(l_id, 'Chemistry', 40);
  pg_int(l_id, 'agriculture');

  COMMIT;
END;
/
