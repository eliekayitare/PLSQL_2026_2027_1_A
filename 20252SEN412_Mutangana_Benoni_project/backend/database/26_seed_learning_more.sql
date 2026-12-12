-- Extra learning content: more Mathematics and Biology topics, plus Chemistry, Physics, English,
-- Geography and History (each topic has a short lesson and four practice questions).
-- Teachers and administrators can add more through Manage Content.

DECLARE
  l_sub   VARCHAR2(32);
  l_lvl   VARCHAR2(32);
  l_topic VARCHAR2(32);

  FUNCTION seeded_already RETURN BOOLEAN IS
    l_n NUMBER;
  BEGIN
    SELECT COUNT(*) INTO l_n FROM topics WHERE name = 'Decimals and Rounding';
    RETURN l_n > 0;
  END seeded_already;

  FUNCTION get_subject(p_code VARCHAR2, p_name VARCHAR2, p_desc VARCHAR2) RETURN VARCHAR2 IS
    l_id VARCHAR2(32);
  BEGIN
    BEGIN
      SELECT id INTO l_id FROM subjects WHERE code = p_code;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        INSERT INTO subjects (code, name, description) VALUES (p_code, p_name, p_desc) RETURNING id INTO l_id;
    END;
    RETURN l_id;
  END get_subject;

  FUNCTION get_level(p_subject VARCHAR2, p_no NUMBER, p_name VARCHAR2) RETURN VARCHAR2 IS
    l_id VARCHAR2(32);
  BEGIN
    BEGIN
      SELECT id INTO l_id FROM learning_levels WHERE subject_id = p_subject AND level_no = p_no;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        INSERT INTO learning_levels (subject_id, level_no, name, required_mastery)
        VALUES (p_subject, p_no, p_name, 70) RETURNING id INTO l_id;
    END;
    RETURN l_id;
  END get_level;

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
  IF seeded_already THEN
    RETURN; -- already installed, nothing to do
  END IF;

  l_sub := get_subject('MATH', 'MATH', NULL);
  l_lvl := get_level(l_sub, 1, 'Level 1');

  l_topic := add_topic(l_sub, l_lvl, 'Decimals and Rounding', 3);
  add_lesson(l_topic, 'Decimals and rounding',
    'A decimal point separates whole numbers from parts of a number.',
    'In a decimal such as 4.37, the digits after the point are tenths (3) and hundredths (7). To add or subtract decimals, line up the decimal points.' || CHR(10) || CHR(10) ||
      'To round to a given number of decimal places, look at the next digit. If it is 5 or more, round up. If it is 4 or less, keep the digit the same.',
    'Round 3.46 to 1 decimal place: the next digit is 6, so round up to 3.5.');
  add_q(l_topic, 'Round 3.46 to 1 decimal place.', '3.4', '3.5', '3.6', '4.0', 1,
        'Look at the second decimal digit.', 'The second decimal digit is 6, so the first digit rises from 4 to 5: 3.5.');
  add_q(l_topic, 'What is 0.5 + 0.25?', '0.30', '0.75', '0.80', '0.55', 1,
        'Line up the decimal points.', '0.50 + 0.25 = 0.75.');
  add_q(l_topic, 'Which number is the largest?', '0.9', '0.09', '0.19', '0.099', 0,
        'Compare the tenths first.', '0.9 has 9 tenths, which is more than the others.');
  add_q(l_topic, 'Round 12.349 to 2 decimal places.', '12.34', '12.35', '12.30', '12.4', 1,
        'Look at the third decimal digit.', 'The third decimal digit is 9, so 12.34 rounds up to 12.35.');

  l_topic := add_topic(l_sub, l_lvl, 'Ratio and Proportion', 4);
  add_lesson(l_topic, 'Sharing in a ratio',
    'A ratio compares quantities; proportion says two ratios are equal.',
    'A ratio such as 2 : 3 compares two quantities. To share an amount in a ratio, add the parts, divide the amount by the total parts to find one part, then multiply.' || CHR(10) || CHR(10) ||
      'Two quantities are in direct proportion when one increases by the same factor as the other. Find the cost of one item first, then multiply.',
    'Share 20 in the ratio 2 : 3. Total parts = 5. One part = 20 / 5 = 4. The shares are 8 and 12.');
  add_q(l_topic, 'Share 20 in the ratio 2 : 3. What is the larger share?', '8', '10', '12', '15', 2,
        'Add the parts first: 2 + 3.', 'One part is 20 / 5 = 4, so the larger share is 3 x 4 = 12.');
  add_q(l_topic, 'Simplify the ratio 12 : 18.', '2 : 3', '3 : 2', '6 : 8', '4 : 5', 0,
        'Divide both numbers by their highest common factor.', 'Dividing both by 6 gives 2 : 3.');
  add_q(l_topic, '3 pens cost 900 RWF. How much do 5 pens cost?', '1,200 RWF', '1,500 RWF', '1,800 RWF', '1,000 RWF', 1,
        'Find the cost of one pen.', 'One pen costs 300 RWF, so 5 pens cost 1,500 RWF.');
  add_q(l_topic, 'A map scale is 1 : 100. A road is 5 cm on the map. What is its real length?', '50 cm', '500 cm', '5 cm', '105 cm', 1,
        'Multiply by the scale number.', '5 x 100 = 500 cm (5 metres).');
  l_sub := get_subject('MATH', 'MATH', NULL);
  l_lvl := get_level(l_sub, 2, 'Level 2');

  l_topic := add_topic(l_sub, l_lvl, 'Angles and Triangles', 3);
  add_lesson(l_topic, 'Angle facts',
    'Angles on a straight line add to 180 degrees and in a triangle to 180 degrees.',
    'A right angle is 90 degrees. Angles on a straight line add up to 180 degrees. Angles around a point add up to 360 degrees.' || CHR(10) || CHR(10) ||
      'The three angles inside any triangle add up to 180 degrees. In an isosceles triangle two sides and two angles are equal. In an equilateral triangle all three sides and angles are equal (60 degrees each).',
    'A triangle has angles 50 and 60 degrees. The third angle is 180 - 50 - 60 = 70 degrees.');
  add_q(l_topic, 'Two angles of a triangle are 50 and 60 degrees. What is the third?', '60', '70', '80', '90', 1,
        'The three angles add to 180.', '180 - 50 - 60 = 70 degrees.');
  add_q(l_topic, 'What do angles on a straight line add up to?', '90 degrees', '180 degrees', '270 degrees', '360 degrees', 1,
        'Think of a half turn.', 'Angles on a straight line add up to 180 degrees.');
  add_q(l_topic, 'Each angle of an equilateral triangle is...', '30 degrees', '45 degrees', '60 degrees', '90 degrees', 2,
        '180 divided by 3.', '180 / 3 = 60 degrees.');
  add_q(l_topic, 'An angle of 90 degrees is called a...', 'acute angle', 'right angle', 'obtuse angle', 'reflex angle', 1,
        'It makes a square corner.', 'A 90 degree angle is a right angle.');

  l_topic := add_topic(l_sub, l_lvl, 'Area and Perimeter', 4);
  add_lesson(l_topic, 'Perimeter and area',
    'Perimeter is the distance around a shape; area is the space inside it.',
    'The perimeter of a shape is the total length of its sides. For a rectangle, perimeter = 2 x (length + width).' || CHR(10) || CHR(10) ||
      'Area is measured in square units. Rectangle: area = length x width. Triangle: area = half x base x height. Always give the correct units, such as cm squared.',
    'A rectangle is 8 cm long and 5 cm wide. Perimeter = 2 x (8 + 5) = 26 cm. Area = 8 x 5 = 40 cm squared.');
  add_q(l_topic, 'A rectangle is 8 cm by 5 cm. What is its area?', '13 cm squared', '26 cm squared', '40 cm squared', '80 cm squared', 2,
        'Multiply length by width.', '8 x 5 = 40 cm squared.');
  add_q(l_topic, 'What is the perimeter of that 8 cm by 5 cm rectangle?', '13 cm', '26 cm', '40 cm', '20 cm', 1,
        'Add all four sides.', '8 + 5 + 8 + 5 = 26 cm.');
  add_q(l_topic, 'A triangle has base 10 cm and height 6 cm. What is its area?', '60 cm squared', '16 cm squared', '30 cm squared', '36 cm squared', 2,
        'Half x base x height.', '0.5 x 10 x 6 = 30 cm squared.');
  add_q(l_topic, 'A square has a side of 7 cm. What is its area?', '14 cm squared', '28 cm squared', '49 cm squared', '21 cm squared', 2,
        'Side x side.', '7 x 7 = 49 cm squared.');
  l_sub := get_subject('BIO', 'BIO', NULL);
  l_lvl := get_level(l_sub, 1, 'Level 1');

  l_topic := add_topic(l_sub, l_lvl, 'Plants and Photosynthesis', 3);
  add_lesson(l_topic, 'How plants make food',
    'Plants use light energy to turn carbon dioxide and water into glucose and oxygen.',
    'Photosynthesis takes place in the chloroplasts of leaf cells. Chlorophyll, the green pigment, absorbs light energy.' || CHR(10) || CHR(10) ||
      'The plant takes in carbon dioxide through tiny holes called stomata and water through the roots. It makes glucose, which is used for energy and growth, and releases oxygen.',
    'Word equation: carbon dioxide + water, in light, gives glucose + oxygen.');
  add_q(l_topic, 'Which gas do plants take in for photosynthesis?', 'Oxygen', 'Carbon dioxide', 'Nitrogen', 'Hydrogen', 1,
        'Animals breathe it out.', 'Plants take in carbon dioxide.');
  add_q(l_topic, 'What is the green pigment that absorbs light?', 'Haemoglobin', 'Chlorophyll', 'Amylase', 'Keratin', 1,
        'It gives leaves their colour.', 'Chlorophyll absorbs light energy.');
  add_q(l_topic, 'Which gas is released by photosynthesis?', 'Carbon dioxide', 'Oxygen', 'Methane', 'Steam', 1,
        'Animals need it to breathe.', 'Oxygen is released.');
  add_q(l_topic, 'Through which structures do gases enter a leaf?', 'Roots', 'Stomata', 'Petals', 'Veins', 1,
        'Tiny pores, mostly on the underside of leaves.', 'Gases pass through stomata.');
  l_sub := get_subject('BIO', 'BIO', NULL);
  l_lvl := get_level(l_sub, 2, 'Level 2');

  l_topic := add_topic(l_sub, l_lvl, 'Circulatory System', 2);
  add_lesson(l_topic, 'The heart and blood',
    'The heart pumps blood around the body through blood vessels.',
    'The heart is a muscular pump with four chambers. Arteries carry blood away from the heart, veins carry blood back to the heart, and tiny capillaries let substances pass between blood and body cells.' || CHR(10) || CHR(10) ||
      'Red blood cells carry oxygen using haemoglobin. White blood cells fight germs. Platelets help blood to clot, and plasma carries dissolved substances.',
    'When you exercise, your heart beats faster to deliver more oxygen to your muscles.');
  add_q(l_topic, 'Which vessels carry blood away from the heart?', 'Veins', 'Arteries', 'Capillaries', 'Nerves', 1,
        'Think of A for away.', 'Arteries carry blood away from the heart.');
  add_q(l_topic, 'Which blood cells carry oxygen?', 'White blood cells', 'Platelets', 'Red blood cells', 'Plasma', 2,
        'They contain haemoglobin.', 'Red blood cells carry oxygen.');
  add_q(l_topic, 'How many chambers does the human heart have?', '2', '3', '4', '6', 2,
        'Two atria and two ventricles.', 'The human heart has four chambers.');
  add_q(l_topic, 'Where does exchange of substances between blood and cells happen?', 'Arteries', 'Veins', 'Capillaries', 'The heart', 2,
        'They have very thin walls.', 'Capillary walls are one cell thick, so substances pass through easily.');

  l_topic := add_topic(l_sub, l_lvl, 'Respiratory System', 3);
  add_lesson(l_topic, 'Breathing and gas exchange',
    'Breathing brings oxygen into the body and removes carbon dioxide.',
    'Air passes through the nose, the trachea (windpipe) and the bronchi into the lungs, where it reaches tiny air sacs called alveoli. Oxygen passes from the alveoli into the blood, and carbon dioxide passes from the blood into the alveoli to be breathed out.' || CHR(10) || CHR(10) ||
      'The diaphragm and rib muscles move to change the volume of the chest, which draws air in and pushes it out.',
    'Inhaled air has more oxygen than exhaled air. Exhaled air has more carbon dioxide.');
  add_q(l_topic, 'Where does gas exchange take place in the lungs?', 'Trachea', 'Bronchi', 'Alveoli', 'Diaphragm', 2,
        'Tiny air sacs.', 'Gas exchange happens across the thin walls of the alveoli.');
  add_q(l_topic, 'Which muscle helps us to breathe in?', 'Biceps', 'Diaphragm', 'Stomach', 'Tongue', 1,
        'It lies under the lungs.', 'The diaphragm contracts and moves down to draw air in.');
  add_q(l_topic, 'Which gas do we breathe out more of than we breathe in?', 'Oxygen', 'Nitrogen', 'Carbon dioxide', 'Helium', 2,
        'It is a waste product of respiration.', 'Exhaled air contains more carbon dioxide.');
  add_q(l_topic, 'What is another name for the windpipe?', 'Oesophagus', 'Trachea', 'Bronchiole', 'Larynx', 1,
        'It carries air to the bronchi.', 'The trachea is the windpipe.');
  l_sub := get_subject('CHEM', 'Chemistry', 'Matter, atoms and chemical reactions for secondary school.');
  l_lvl := get_level(l_sub, 1, 'Matter and Atoms');

  l_topic := add_topic(l_sub, l_lvl, 'States of Matter', 1);
  add_lesson(l_topic, 'Solids, liquids and gases',
    'Matter exists as a solid, a liquid or a gas, depending on how its particles are arranged.',
    'In a solid the particles are packed closely and vibrate in fixed positions. In a liquid they are close but can slide past each other. In a gas they are far apart and move freely.' || CHR(10) || CHR(10) ||
      'Melting turns a solid into a liquid; boiling or evaporation turns a liquid into a gas; condensation turns a gas into a liquid; freezing turns a liquid into a solid.',
    'Ice melts into water, and water boils into steam. Steam condenses on a cold window.');
  add_q(l_topic, 'What is the change from liquid to gas called?', 'Melting', 'Freezing', 'Evaporation', 'Condensation', 2,
        'Wet clothes dry because of it.', 'A liquid changing to a gas is evaporation (or boiling).');
  add_q(l_topic, 'In which state are particles furthest apart?', 'Solid', 'Liquid', 'Gas', 'They are all the same', 2,
        'Gases fill their container.', 'Gas particles are far apart and move freely.');
  add_q(l_topic, 'What is the change from gas to liquid called?', 'Condensation', 'Melting', 'Sublimation', 'Boiling', 0,
        'Water drops form on a cold glass.', 'Condensation turns a gas into a liquid.');
  add_q(l_topic, 'Which state has a fixed shape and fixed volume?', 'Solid', 'Liquid', 'Gas', 'Plasma', 0,
        'Think of a stone.', 'A solid keeps its shape and volume.');

  l_topic := add_topic(l_sub, l_lvl, 'Atoms and the Periodic Table', 2);
  add_lesson(l_topic, 'Inside the atom',
    'Atoms are made of protons, neutrons and electrons.',
    'Every atom has a nucleus containing protons (positive charge) and neutrons (no charge). Electrons (negative charge) move around the nucleus. In a neutral atom the number of protons equals the number of electrons.' || CHR(10) || CHR(10) ||
      'The atomic number is the number of protons. The periodic table arranges elements by atomic number. Elements in the same group (column) have similar properties.',
    'Carbon has atomic number 6, so every carbon atom has 6 protons and, when neutral, 6 electrons.');
  add_q(l_topic, 'Which particle has a negative charge?', 'Proton', 'Neutron', 'Electron', 'Nucleus', 2,
        'It moves around the nucleus.', 'Electrons are negatively charged.');
  add_q(l_topic, 'The atomic number of an element is the number of...', 'neutrons', 'protons', 'electrons plus neutrons', 'shells', 1,
        'It identifies the element.', 'Atomic number equals the number of protons.');
  add_q(l_topic, 'Which particle has no charge?', 'Proton', 'Electron', 'Neutron', 'Ion', 2,
        'Its name suggests neutral.', 'Neutrons are neutral.');
  add_q(l_topic, 'How are elements arranged in the periodic table?', 'By colour', 'By increasing atomic number', 'By alphabet', 'By density', 1,
        'Hydrogen is first, with atomic number 1.', 'The table is ordered by increasing atomic number.');

  l_topic := add_topic(l_sub, l_lvl, 'Acids, Bases and pH', 3);
  add_lesson(l_topic, 'The pH scale',
    'The pH scale measures how acidic or alkaline a solution is.',
    'The pH scale runs from 0 to 14. A pH below 7 is acidic, 7 is neutral (pure water), and above 7 is alkaline. Strong acids have very low pH values, and strong alkalis have values near 14.' || CHR(10) || CHR(10) ||
      'Indicators change colour in acids and alkalis. Litmus turns red in acid and blue in alkali. An acid reacts with an alkali in a neutralisation reaction to form a salt and water.',
    'Lemon juice has a low pH (acidic). Soap solution has a pH above 7 (alkaline).');
  add_q(l_topic, 'A solution has pH 3. It is...', 'acidic', 'neutral', 'alkaline', 'a salt', 0,
        'Below 7.', 'A pH below 7 is acidic.');
  add_q(l_topic, 'What is the pH of pure water?', '0', '7', '10', '14', 1,
        'It is neutral.', 'Pure water is neutral with a pH of 7.');
  add_q(l_topic, 'Blue litmus paper turns what colour in an acid?', 'Red', 'Green', 'Yellow', 'It stays blue', 0,
        'Acid, red.', 'Acids turn blue litmus red.');
  add_q(l_topic, 'What are the products of neutralising an acid with an alkali?', 'Salt and water', 'Hydrogen and oxygen', 'Carbon dioxide only', 'Metal and gas', 0,
        'One is also the most common liquid on Earth.', 'Neutralisation forms a salt and water.');
  l_sub := get_subject('PHYS', 'Physics', 'Motion, forces and energy for secondary school.');
  l_lvl := get_level(l_sub, 1, 'Motion and Energy');

  l_topic := add_topic(l_sub, l_lvl, 'Speed and Motion', 1);
  add_lesson(l_topic, 'Speed, distance and time',
    'Speed tells us how fast an object moves.',
    'Speed = distance divided by time. The unit is metres per second (m/s) or kilometres per hour (km/h). Rearranged: distance = speed x time, and time = distance / speed.' || CHR(10) || CHR(10) ||
      'On a distance-time graph, a straight sloping line means constant speed, and a flat line means the object is at rest.',
    'A bus travels 120 km in 2 hours. Speed = 120 / 2 = 60 km/h.');
  add_q(l_topic, 'A bus travels 120 km in 2 hours. What is its speed?', '30 km/h', '60 km/h', '120 km/h', '240 km/h', 1,
        'Distance divided by time.', '120 / 2 = 60 km/h.');
  add_q(l_topic, 'A runner goes at 5 m/s for 10 seconds. How far does she go?', '2 m', '15 m', '50 m', '500 m', 2,
        'Distance = speed x time.', '5 x 10 = 50 m.');
  add_q(l_topic, 'What does a flat line on a distance-time graph mean?', 'Constant speed', 'Speeding up', 'The object is at rest', 'Slowing down', 2,
        'The distance is not changing.', 'The distance stays the same, so the object is not moving.');
  add_q(l_topic, 'Which is a unit of speed?', 'Kilogram', 'm/s', 'Newton', 'Joule', 1,
        'Distance per time.', 'Metres per second is a unit of speed.');

  l_topic := add_topic(l_sub, l_lvl, 'Forces', 2);
  add_lesson(l_topic, 'Forces and Newton''s laws',
    'A force is a push or a pull, measured in newtons.',
    'Forces can change the speed, direction or shape of an object. Force is measured in newtons (N). When forces on an object are balanced, it stays at rest or keeps moving at constant speed.' || CHR(10) || CHR(10) ||
      'Force = mass x acceleration (F = ma). Weight is the force of gravity on an object: weight = mass x gravitational field strength (about 10 N/kg on Earth). Friction is a force that opposes motion.',
    'A 5 kg mass has a weight of about 5 x 10 = 50 N on Earth.');
  add_q(l_topic, 'What is the unit of force?', 'Joule', 'Watt', 'Newton', 'Pascal', 2,
        'Named after Isaac Newton.', 'Force is measured in newtons.');
  add_q(l_topic, 'A force of 20 N acts on a 4 kg mass. What is its acceleration?', '80 m/s squared', '5 m/s squared', '16 m/s squared', '0.2 m/s squared', 1,
        'a = F / m.', '20 / 4 = 5 m/s squared.');
  add_q(l_topic, 'Which force opposes motion between two surfaces?', 'Gravity', 'Friction', 'Magnetism', 'Upthrust', 1,
        'It makes brakes work.', 'Friction opposes motion.');
  add_q(l_topic, 'What is the weight of a 3 kg mass on Earth (using 10 N/kg)?', '3 N', '13 N', '30 N', '300 N', 2,
        'Weight = mass x 10.', '3 x 10 = 30 N.');

  l_topic := add_topic(l_sub, l_lvl, 'Energy', 3);
  add_lesson(l_topic, 'Forms of energy',
    'Energy cannot be made or destroyed, only changed from one form to another.',
    'Energy is measured in joules (J). Kinetic energy is the energy of movement. Gravitational potential energy is stored in an object because of its height. Other forms include heat, light, sound, chemical and electrical energy.' || CHR(10) || CHR(10) ||
      'The law of conservation of energy says the total energy stays the same. A kettle changes electrical energy to heat, and a falling ball changes potential energy to kinetic energy.',
    'A battery stores chemical energy. In a torch it changes to electrical energy and then to light and heat.');
  add_q(l_topic, 'What is the unit of energy?', 'Newton', 'Joule', 'Metre', 'Kilogram', 1,
        'Named after James Joule.', 'Energy is measured in joules.');
  add_q(l_topic, 'Which energy does a moving car have?', 'Kinetic', 'Chemical', 'Nuclear', 'Sound only', 0,
        'Energy of movement.', 'A moving object has kinetic energy.');
  add_q(l_topic, 'A ball falls from a table. Its potential energy changes mostly into...', 'kinetic energy', 'chemical energy', 'nothing', 'light', 0,
        'It speeds up as it falls.', 'Potential energy changes into kinetic energy.');
  add_q(l_topic, 'The law of conservation of energy says that energy...', 'can be created', 'can be destroyed', 'cannot be created or destroyed', 'is always heat', 2,
        'The total stays the same.', 'Energy is only transferred or changed in form.');
  l_sub := get_subject('ENG', 'English', 'Grammar, vocabulary and writing for secondary school.');
  l_lvl := get_level(l_sub, 1, 'Grammar Foundations');

  l_topic := add_topic(l_sub, l_lvl, 'Parts of Speech', 1);
  add_lesson(l_topic, 'Nouns, verbs, adjectives and adverbs',
    'Every word in a sentence has a job.',
    'A noun names a person, place or thing (teacher, Kigali, book). A verb shows an action or state (run, is). An adjective describes a noun (tall, green). An adverb describes a verb, an adjective or another adverb (quickly, very).' || CHR(10) || CHR(10) ||
      'A pronoun replaces a noun (she, they). A preposition shows position or direction (in, on, under). A conjunction joins words or sentences (and, but, because).',
    'In the sentence The tall boy ran quickly, boy is a noun, tall is an adjective, ran is a verb and quickly is an adverb.');
  add_q(l_topic, 'Which word is a noun in: The students read a book.', 'read', 'a', 'book', 'The', 2,
        'A thing you can hold.', 'Book names a thing, so it is a noun (students is also a noun).');
  add_q(l_topic, 'Which word is an adverb: She spoke softly.', 'She', 'spoke', 'softly', 'none', 2,
        'It tells us how she spoke.', 'Softly describes the verb spoke.');
  add_q(l_topic, 'Choose the adjective: a beautiful garden.', 'a', 'beautiful', 'garden', 'none', 1,
        'It describes the garden.', 'Beautiful describes the noun garden.');
  add_q(l_topic, 'Which word is a conjunction?', 'under', 'but', 'quickly', 'happy', 1,
        'It joins two ideas.', 'But is a conjunction.');

  l_topic := add_topic(l_sub, l_lvl, 'Tenses', 2);
  add_lesson(l_topic, 'Past, present and future',
    'The tense of a verb shows when something happens.',
    'Simple present: I study every day. Simple past: I studied yesterday. Simple future: I will study tomorrow.' || CHR(10) || CHR(10) ||
      'Many past tense verbs end in -ed (walked), but some are irregular (go becomes went, eat becomes ate). The present continuous shows something happening now: I am studying.',
    'Yesterday she walked to school. Today she walks to school. Tomorrow she will walk to school.');
  add_q(l_topic, 'Choose the correct past tense of go.', 'goed', 'went', 'gone', 'going', 1,
        'It is an irregular verb.', 'The simple past of go is went.');
  add_q(l_topic, 'Which sentence is in the future tense?', 'He plays football.', 'He played football.', 'He will play football.', 'He is playing football.', 2,
        'Look for will.', 'He will play football is future tense.');
  add_q(l_topic, 'Choose the correct sentence.', 'She eat rice yesterday.', 'She ate rice yesterday.', 'She eats rice yesterday.', 'She eating rice yesterday.', 1,
        'Yesterday means past.', 'Ate is the past tense of eat.');
  add_q(l_topic, 'Which sentence is in the present continuous tense?', 'I read a book.', 'I am reading a book.', 'I will read a book.', 'I have read a book.', 1,
        'Look for am/is/are + -ing.', 'I am reading uses the present continuous.');

  l_topic := add_topic(l_sub, l_lvl, 'Punctuation', 3);
  add_lesson(l_topic, 'Punctuation marks',
    'Punctuation makes writing clear.',
    'Use a capital letter to begin a sentence and for names. A full stop ends a statement. A question mark ends a question. A comma separates items in a list or a clause. An apostrophe shows possession (Jean''s book) or a missing letter (don''t).' || CHR(10) || CHR(10) ||
      'Speech marks surround the exact words someone says.',
    'Maria bought rice, beans and tomatoes. What did she cook?');
  add_q(l_topic, 'Which mark ends a question?', 'Full stop', 'Comma', 'Question mark', 'Colon', 2,
        'Look at the end of Where are you?', 'A question ends with a question mark.');
  add_q(l_topic, 'What does the apostrophe do in: the teacher''s pen?', 'Shows possession', 'Makes a question', 'Joins sentences', 'Shows speech', 0,
        'The pen belongs to the teacher.', 'An apostrophe followed by s shows possession.');
  add_q(l_topic, 'Which sentence is punctuated correctly?', 'we went to kigali.', 'We went to Kigali.', 'We went to kigali', 'we Went to Kigali.', 1,
        'Capital letters for the start and for names.', 'It has capital letters for We and Kigali and a full stop.');
  add_q(l_topic, 'What do commas do in: I bought pens, books and bags?', 'End the sentence', 'Separate items in a list', 'Show speech', 'Show a question', 1,
        'There are three items.', 'Commas separate items in a list.');
  l_sub := get_subject('GEO', 'Geography', 'Maps, weather and the geography of Rwanda and Africa.');
  l_lvl := get_level(l_sub, 1, 'Rwanda and the World');

  l_topic := add_topic(l_sub, l_lvl, 'Map Skills', 1);
  add_lesson(l_topic, 'Reading maps',
    'Maps use symbols, scale and direction to show places.',
    'A compass has four main points: north, south, east and west. The scale tells you how a distance on the map relates to real distance. A key explains the symbols. Grid references use two numbers: along first, then up.' || CHR(10) || CHR(10) ||
      'Contour lines join places of equal height. Lines close together mean a steep slope.',
    'If a scale is 1 cm to 1 km, then 5 cm on the map is 5 km on the ground.');
  add_q(l_topic, 'Which direction is opposite to north?', 'East', 'West', 'South', 'North-east', 2,
        'It is down on most maps.', 'South is opposite to north.');
  add_q(l_topic, 'What does a map key show?', 'The scale only', 'The meaning of symbols', 'The height of mountains only', 'The weather', 1,
        'It is also called the legend.', 'The key explains the symbols used.');
  add_q(l_topic, 'On a map 1 cm represents 2 km. How far is 4 cm?', '2 km', '6 km', '8 km', '4 km', 2,
        'Multiply 4 by 2.', '4 x 2 = 8 km.');
  add_q(l_topic, 'Contour lines that are very close together show...', 'a flat area', 'a steep slope', 'a lake', 'a road', 1,
        'The height changes quickly.', 'Close contour lines mean a steep slope.');

  l_topic := add_topic(l_sub, l_lvl, 'Weather and Climate', 2);
  add_lesson(l_topic, 'Weather and climate',
    'Weather is day-to-day; climate is the average over many years.',
    'Weather describes conditions such as temperature, rainfall and wind at a given time. Climate is the average weather of a place over many years, usually 30 years or more.' || CHR(10) || CHR(10) ||
      'Rainfall is measured with a rain gauge and temperature with a thermometer. Near the equator the temperature is warm all year, but height above sea level lowers temperature, which is why highland areas can be cooler.',
    'Kigali is cooler than lowland places at the same distance from the equator because it is high above sea level.');
  add_q(l_topic, 'What is climate?', 'Weather today', 'The average weather over many years', 'Only rainfall', 'Wind speed', 1,
        'It is long term.', 'Climate is the average weather over a long period.');
  add_q(l_topic, 'Which instrument measures rainfall?', 'Thermometer', 'Barometer', 'Rain gauge', 'Anemometer', 2,
        'It collects water.', 'A rain gauge measures rainfall.');
  add_q(l_topic, 'Why are high places usually cooler?', 'They are closer to the sea', 'Temperature falls with increasing height', 'They have more rain', 'They have more people', 1,
        'Air gets cooler as you go up.', 'Temperature decreases with altitude.');
  add_q(l_topic, 'Which instrument measures temperature?', 'Thermometer', 'Rain gauge', 'Compass', 'Seismograph', 0,
        'Often in degrees Celsius.', 'A thermometer measures temperature.');

  l_topic := add_topic(l_sub, l_lvl, 'Rwanda: Location and Features', 3);
  add_lesson(l_topic, 'Rwanda at a glance',
    'Rwanda is a landlocked country in East Africa, known as the land of a thousand hills.',
    'Rwanda lies just south of the equator in East and Central Africa. It is landlocked and borders Uganda, Tanzania, Burundi and the Democratic Republic of the Congo. Its capital and largest city is Kigali.' || CHR(10) || CHR(10) ||
      'Important features include Lake Kivu, the Virunga volcanoes (Mount Karisimbi is the highest peak), Nyungwe Forest, Volcanoes National Park and Akagera National Park. Rwanda has typically two rainy seasons and two dry seasons each year.',
    'Kigali is the capital. Volcanoes National Park is home to mountain gorillas.');
  add_q(l_topic, 'What is the capital city of Rwanda?', 'Butare', 'Kigali', 'Gisenyi', 'Musanze', 1,
        'It is in the centre of the country.', 'Kigali is the capital.');
  add_q(l_topic, 'Which of these countries does NOT border Rwanda?', 'Uganda', 'Burundi', 'Kenya', 'Tanzania', 2,
        'Kenya lies further east.', 'Rwanda borders Uganda, Tanzania, Burundi and DR Congo, not Kenya.');
  add_q(l_topic, 'Which large lake lies on Rwanda''s western border?', 'Lake Victoria', 'Lake Kivu', 'Lake Chad', 'Lake Malawi', 1,
        'It shares a border with DR Congo.', 'Lake Kivu lies on the western border.');
  add_q(l_topic, 'What does landlocked mean?', 'Surrounded by sea', 'Has no coast on the sea or ocean', 'Has many islands', 'Has no rivers', 1,
        'Rwanda has no coastline.', 'A landlocked country has no coastline.');
  l_sub := get_subject('HIST', 'History', 'Sources of history and early human societies.');
  l_lvl := get_level(l_sub, 1, 'Understanding the Past');

  l_topic := add_topic(l_sub, l_lvl, 'Sources of History', 1);
  add_lesson(l_topic, 'How we know about the past',
    'Historians use different sources to find out what happened.',
    'Primary sources come from the time being studied, such as letters, photographs, objects and eyewitness accounts. Secondary sources are written later about the past, such as textbooks.' || CHR(10) || CHR(10) ||
      'Oral tradition is history passed down by speaking, and it is very important in African societies. Archaeology studies the remains of the past, such as tools and buildings. Historians check sources for bias and compare several of them.',
    'A diary written by a soldier during a war is a primary source. A textbook about that war is a secondary source.');
  add_q(l_topic, 'A letter written during the event is a...', 'primary source', 'secondary source', 'myth', 'map', 0,
        'It comes from the time itself.', 'A document from the time being studied is a primary source.');
  add_q(l_topic, 'What is oral tradition?', 'History passed down by speaking', 'History written in books only', 'Study of rocks', 'A type of map', 0,
        'Stories told from one generation to the next.', 'Oral tradition passes history on by word of mouth.');
  add_q(l_topic, 'Who studies tools and remains left by people in the past?', 'Archaeologists', 'Meteorologists', 'Economists', 'Pilots', 0,
        'They dig at ancient sites.', 'Archaeologists study physical remains.');
  add_q(l_topic, 'Why do historians compare many sources?', 'To make the work longer', 'To check for bias and find a fuller picture', 'To avoid reading', 'To change the dates', 1,
        'One source may be one-sided.', 'Comparing sources helps to check bias and accuracy.');

  l_topic := add_topic(l_sub, l_lvl, 'Early Humans and the Stone Age', 2);
  add_lesson(l_topic, 'Stone Age societies',
    'Early humans lived by hunting and gathering before they learned to farm.',
    'The Stone Age is named after the stone tools early humans made. In the early period people lived as hunter-gatherers, moving to find food. They learned to control fire, which gave warmth, protection and cooked food.' || CHR(10) || CHR(10) ||
      'Later, in the New Stone Age (Neolithic), people began to farm crops and keep animals. This allowed them to settle in villages. East Africa is important in the study of human origins because many early human fossils have been found there.',
    'Farming allowed people to stay in one place, which led to villages and later towns.');
  add_q(l_topic, 'What did Stone Age hunter-gatherers do?', 'Farmed large fields', 'Hunted animals and gathered wild food', 'Built cities', 'Used money', 1,
        'The name tells you.', 'They hunted animals and gathered plants.');
  add_q(l_topic, 'What was an important advantage of controlling fire?', 'Warmth, protection and cooked food', 'Faster travel', 'Writing', 'Trade by sea', 0,
        'It helped them survive.', 'Fire gave warmth, protection and cooked food.');
  add_q(l_topic, 'What change happened in the New Stone Age (Neolithic)?', 'People began to farm and settle', 'People stopped using tools', 'People invented cars', 'People moved to the moon', 0,
        'Crops and animals.', 'People began farming and settled in villages.');
  add_q(l_topic, 'Why is East Africa important for the study of early humans?', 'It has no fossils', 'Many early human fossils were found there', 'It was the first to use computers', 'It has no history', 1,
        'Archaeologists have dug there for a long time.', 'Many early human fossils have been found in East Africa.');

  COMMIT;
END;
/
