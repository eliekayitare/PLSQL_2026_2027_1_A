-- Sample learning content: Mathematics (2 levels) and Biology (2 levels).
-- Teachers and administrators can add more through the API (pkg_learning.create_*).

DECLARE
  l_math    VARCHAR2(32);
  l_bio     VARCHAR2(32);
  l_lvl     VARCHAR2(32);
  l_lvl2    VARCHAR2(32);
  l_topic   VARCHAR2(32);

  FUNCTION add_subject(p_code VARCHAR2, p_name VARCHAR2, p_desc VARCHAR2) RETURN VARCHAR2 IS
    l_id VARCHAR2(32);
  BEGIN
    INSERT INTO subjects (code, name, description) VALUES (p_code, p_name, p_desc) RETURNING id INTO l_id;
    RETURN l_id;
  END add_subject;

  FUNCTION add_level(p_subject VARCHAR2, p_no NUMBER, p_name VARCHAR2, p_req NUMBER) RETURN VARCHAR2 IS
    l_id VARCHAR2(32);
  BEGIN
    INSERT INTO learning_levels (subject_id, level_no, name, required_mastery)
    VALUES (p_subject, p_no, p_name, p_req) RETURNING id INTO l_id;
    RETURN l_id;
  END add_level;

  FUNCTION add_topic(p_subject VARCHAR2, p_level VARCHAR2, p_name VARCHAR2, p_sort NUMBER) RETURN VARCHAR2 IS
    l_id VARCHAR2(32);
  BEGIN
    INSERT INTO topics (subject_id, level_id, name, sort_order)
    VALUES (p_subject, p_level, p_name, p_sort) RETURNING id INTO l_id;
    RETURN l_id;
  END add_topic;

  PROCEDURE add_lesson(p_topic VARCHAR2, p_title VARCHAR2, p_summary VARCHAR2, p_content VARCHAR2, p_example VARCHAR2) IS
  BEGIN
    INSERT INTO lessons (topic_id, title, summary, content, example_text)
    VALUES (p_topic, p_title, p_summary, p_content, p_example);
  END add_lesson;

  PROCEDURE add_q(p_topic VARCHAR2, p_question VARCHAR2, p_a VARCHAR2, p_b VARCHAR2, p_c VARCHAR2,
                  p_d VARCHAR2, p_correct NUMBER, p_hint VARCHAR2, p_expl VARCHAR2) IS
    l_arr  JSON_ARRAY_T := JSON_ARRAY_T();
    l_json CLOB;
  BEGIN
    l_arr.append(p_a);
    l_arr.append(p_b);
    l_arr.append(p_c);
    l_arr.append(p_d);
    l_json := l_arr.to_clob();
    INSERT INTO topic_questions (topic_id, question, choices, correct_index, hint, explanation)
    VALUES (p_topic, p_question, l_json, p_correct, p_hint, p_expl);
  END add_q;
BEGIN
  l_math := add_subject('MATH', 'Mathematics', 'Number work, algebra and problem solving for secondary school.');
  l_bio  := add_subject('BIO', 'Biology', 'Living things, cells and the human body.');

  ----------------------------------------------------------------------------- Mathematics, level 1
  l_lvl := add_level(l_math, 1, 'Number Foundations', 70);

  l_topic := add_topic(l_math, l_lvl, 'Fractions', 1);
  add_lesson(l_topic, 'Understanding fractions',
    'A fraction shows a part of a whole.',
    'A fraction has a numerator (top number) and a denominator (bottom number). The denominator tells how many equal parts the whole is cut into and the numerator tells how many of those parts we have.' || CHR(10) || CHR(10) ||
    'To add or subtract fractions, first make the denominators the same. Equivalent fractions are found by multiplying or dividing the top and bottom by the same number. To simplify a fraction, divide the top and bottom by their greatest common factor.',
    '1/2 + 1/4: write 1/2 as 2/4, then 2/4 + 1/4 = 3/4.');
  add_q(l_topic, 'What is 1/2 + 1/4?', '1/6', '2/6', '3/4', '3/6', 2,
        'Make the denominators the same first.', '1/2 = 2/4, so 2/4 + 1/4 = 3/4.');
  add_q(l_topic, 'Which fraction is equivalent to 2/3?', '4/6', '3/4', '2/6', '6/4', 0,
        'Multiply the top and the bottom by the same number.', '2/3 = (2 x 2)/(3 x 2) = 4/6.');
  add_q(l_topic, 'What is 3/5 of 20?', '8', '12', '15', '10', 1,
        'Divide 20 by the denominator, then multiply by the numerator.', '20 / 5 = 4 and 4 x 3 = 12.');
  add_q(l_topic, 'Simplify 12/18.', '2/3', '3/4', '6/8', '4/5', 0,
        'Find a number that divides both 12 and 18.', 'Dividing both numbers by 6 gives 2/3.');

  l_topic := add_topic(l_math, l_lvl, 'Percentages', 2);
  add_lesson(l_topic, 'Working with percentages',
    'A percentage is a fraction out of 100.',
    'Percent means "out of 100". To find a percentage of an amount, divide the percentage by 100 and multiply by the amount. To write a fraction or decimal as a percentage, multiply it by 100.' || CHR(10) || CHR(10) ||
    'For a discount, find the percentage of the price and subtract it from the original price.',
    '25% of 80 = 25/100 x 80 = 20.');
  add_q(l_topic, 'What is 25% of 80?', '15', '20', '25', '30', 1,
        '25% is the same as one quarter.', '25/100 x 80 = 20.');
  add_q(l_topic, 'Write 0.35 as a percentage.', '3.5%', '35%', '350%', '0.35%', 1,
        'Multiply by 100.', '0.35 x 100 = 35%.');
  add_q(l_topic, 'A shirt costs 10,000 RWF and has a 10% discount. What is the new price?', '9,000 RWF', '9,500 RWF', '1,000 RWF', '11,000 RWF', 0,
        'Find 10% of the price first.', '10% of 10,000 is 1,000, so the new price is 10,000 - 1,000 = 9,000 RWF.');
  add_q(l_topic, 'What is 50 as a percentage of 200?', '20%', '25%', '50%', '40%', 1,
        'Divide 50 by 200, then multiply by 100.', '50/200 = 0.25, and 0.25 x 100 = 25%.');

  ----------------------------------------------------------------------------- Mathematics, level 2
  l_lvl2 := add_level(l_math, 2, 'Introduction to Algebra', 70);

  l_topic := add_topic(l_math, l_lvl2, 'Algebraic Expressions', 1);
  add_lesson(l_topic, 'Letters stand for numbers',
    'In algebra a letter represents an unknown or changing number.',
    'An algebraic expression combines numbers and letters, for example 3x + 2. The number in front of a letter is its coefficient. Like terms (the same letter to the same power) can be added or subtracted: 3x + 2x = 5x.' || CHR(10) || CHR(10) ||
    'To substitute, replace the letter by its value and calculate. To expand brackets, multiply every term inside by the number outside.',
    '2(x + 3) = 2 x x + 2 x 3 = 2x + 6.');
  add_q(l_topic, 'Simplify 3x + 2x.', '5x', '6x', '5x squared', 'x', 0,
        'Add the coefficients of like terms.', '3 + 2 = 5, so 3x + 2x = 5x.');
  add_q(l_topic, 'What is the value of 2a + 3 when a = 4?', '9', '11', '14', '24', 1,
        'Replace a with 4.', '2 x 4 + 3 = 8 + 3 = 11.');
  add_q(l_topic, 'Expand 2(x + 3).', '2x + 3', '2x + 6', 'x + 6', '2x + 5', 1,
        'Multiply both terms inside the bracket by 2.', '2 x x = 2x and 2 x 3 = 6, so 2x + 6.');
  add_q(l_topic, 'What is the coefficient of y in 7y - 4?', '7', '-4', '4', 'y', 0,
        'It is the number multiplied by the letter.', 'In 7y the number 7 multiplies y.');

  l_topic := add_topic(l_math, l_lvl2, 'Linear Equations', 2);
  add_lesson(l_topic, 'Solving linear equations',
    'Do the same thing to both sides to find the unknown.',
    'An equation says two expressions are equal. To solve it, get the letter alone on one side by doing the same operation to both sides: add or subtract to remove a number added or subtracted, then multiply or divide to remove the coefficient.' || CHR(10) || CHR(10) ||
    'Always check your answer by putting it back into the original equation.',
    '2x + 4 = 14: subtract 4 to get 2x = 10, then divide by 2 to get x = 5.');
  add_q(l_topic, 'Solve x + 5 = 12.', '7', '17', '5', '60', 0,
        'Subtract 5 from both sides.', '12 - 5 = 7.');
  add_q(l_topic, 'Solve 3x = 18.', '15', '6', '21', '54', 1,
        'Divide both sides by 3.', '18 / 3 = 6.');
  add_q(l_topic, 'Solve 2x + 4 = 14.', '5', '9', '7', '10', 0,
        'Subtract 4 first, then divide by 2.', '2x = 10, so x = 5.');
  add_q(l_topic, 'If x - 3 = 10, what is x?', '7', '13', '30', '-7', 1,
        'Add 3 to both sides.', '10 + 3 = 13.');

  ----------------------------------------------------------------------------- Biology, level 1
  l_lvl := add_level(l_bio, 1, 'Living Things', 70);

  l_topic := add_topic(l_bio, l_lvl, 'Cells', 1);
  add_lesson(l_topic, 'The cell: the unit of life',
    'All living things are made of cells.',
    'The cell is the basic unit of life. Every cell has a cell membrane that controls what enters and leaves, cytoplasm where chemical reactions happen, and a nucleus that controls the cell''s activities.' || CHR(10) || CHR(10) ||
    'Plant cells also have a cell wall for support and chloroplasts where photosynthesis takes place.',
    'A leaf cell contains chloroplasts, but a cheek cell does not.');
  add_q(l_topic, 'Which part controls the activities of the cell?', 'Nucleus', 'Cell wall', 'Vacuole', 'Chloroplast', 0,
        'It holds the genetic material.', 'The nucleus controls the cell''s activities.');
  add_q(l_topic, 'Which structure is found in plant cells but not in animal cells?', 'Cell membrane', 'Cytoplasm', 'Cell wall', 'Nucleus', 2,
        'It gives plant cells a firm shape.', 'Plant cells have a cell wall made of cellulose.');
  add_q(l_topic, 'Where does photosynthesis take place?', 'Mitochondria', 'Chloroplast', 'Ribosome', 'Nucleus', 1,
        'It contains the green pigment chlorophyll.', 'Photosynthesis happens in the chloroplasts.');

  l_topic := add_topic(l_bio, l_lvl, 'Classification', 2);
  add_lesson(l_topic, 'Grouping living things',
    'Scientists group organisms by shared features.',
    'Animals are split into vertebrates (with a backbone) and invertebrates (without one). Vertebrates include fish, amphibians, reptiles, birds and mammals. Birds have feathers and are warm-blooded.' || CHR(10) || CHR(10) ||
    'Insects are invertebrates with three body parts and six legs.',
    'A dog is a mammal and a vertebrate; a butterfly is an insect and an invertebrate.');
  add_q(l_topic, 'Animals with a backbone are called:', 'Invertebrates', 'Vertebrates', 'Insects', 'Arthropods', 1,
        'The prefix "inver-" means without.', 'Vertebrates have a backbone.');
  add_q(l_topic, 'Which group of vertebrates is warm-blooded and has feathers?', 'Reptiles', 'Amphibians', 'Birds', 'Fish', 2,
        'Think of animals that can fly.', 'Birds are the vertebrates with feathers.');
  add_q(l_topic, 'How many legs does an insect have?', '4', '6', '8', '10', 1,
        'Spiders have 8, insects have fewer.', 'Insects have six legs.');

  ----------------------------------------------------------------------------- Biology, level 2
  l_lvl2 := add_level(l_bio, 2, 'The Human Body', 70);

  l_topic := add_topic(l_bio, l_lvl2, 'Digestive System', 1);
  add_lesson(l_topic, 'How food is digested',
    'Digestion breaks food into small molecules the body can absorb.',
    'Digestion starts in the mouth, where the enzyme amylase in saliva begins to break down starch. Food then passes through the oesophagus to the stomach, where acid and enzymes continue the work.' || CHR(10) || CHR(10) ||
    'Most digestion and absorption happens in the small intestine. The liver makes bile, which helps to digest fats. The large intestine absorbs water.',
    'Bread is starch: chewing it for a while makes it taste slightly sweet because amylase is turning it into sugar.');
  add_q(l_topic, 'Where does most digestion and absorption of food happen?', 'Stomach', 'Small intestine', 'Large intestine', 'Oesophagus', 1,
        'It is long and has a very large surface area.', 'Most digestion and absorption takes place in the small intestine.');
  add_q(l_topic, 'Which organ makes bile?', 'Pancreas', 'Stomach', 'Liver', 'Kidney', 2,
        'It is the largest organ inside the body.', 'The liver makes bile, which helps to digest fats.');
  add_q(l_topic, 'Which enzyme in saliva starts the digestion of starch?', 'Amylase', 'Pepsin', 'Lipase', 'Trypsin', 0,
        'Its name sounds like "amyl", from starch.', 'Amylase breaks starch down into sugars.');

  COMMIT;
END;
/
