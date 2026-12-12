-- Public practice quizzes anyone can take. Owned by the disabled library account created in 21_seed_resources.sql.
DECLARE
  v_owner users.id%TYPE;
  v_quiz  quizzes.id%TYPE;
  v_n     NUMBER;

  PROCEDURE new_quiz(p_title VARCHAR2, p_desc VARCHAR2, p_subject VARCHAR2, p_level VARCHAR2, p_tags VARCHAR2) IS
  BEGIN
    INSERT INTO quizzes (title, description, subject, quiz_level, created_by, is_public, status, category, tags)
    VALUES (p_title, p_desc, p_subject, p_level, v_owner, 1, 'published', 'practice', p_tags)
    RETURNING id INTO v_quiz;
    v_n := 0;
  END new_quiz;

  PROCEDURE add_q(p_question VARCHAR2, p_expl VARCHAR2, p_body VARCHAR2) IS
  BEGIN
    INSERT INTO quiz_questions (quiz_id, sort_order, q_type, question, explanation, points, difficulty, body)
    VALUES (v_quiz, v_n, 'multiple_choice', p_question, p_expl, 1, 'medium', p_body);
    v_n := v_n + 1;
  END add_q;

  PROCEDURE done_quiz IS
  BEGIN
    UPDATE quizzes
       SET total_questions = (SELECT COUNT(*) FROM quiz_questions WHERE quiz_id = v_quiz),
           total_points    = (SELECT NVL(SUM(points), 0) FROM quiz_questions WHERE quiz_id = v_quiz)
     WHERE id = v_quiz;
  END done_quiz;
BEGIN
  SELECT id INTO v_owner FROM users WHERE email = 'library@revision-assistant.local';

  new_quiz('Algebra Basics', 'Equations, expressions and simple geometry formulas.', 'Mathematics', 'beginner', '["mathematics", "algebra"]');
  add_q('Solve: 2x + 5 = 13', 'Subtract 5 from both sides: 2x = 8, then divide by 2: x = 4.', '{"options": [{"text": "x = 3", "isCorrect": false}, {"text": "x = 4", "isCorrect": true}, {"text": "x = 5", "isCorrect": false}, {"text": "x = 6", "isCorrect": false}]}');
  add_q('What is the value of 3² + 4²?', '3² = 9 and 4² = 16, and 9 + 16 = 25.', '{"options": [{"text": "14", "isCorrect": false}, {"text": "25", "isCorrect": true}, {"text": "49", "isCorrect": false}, {"text": "7", "isCorrect": false}]}');
  add_q('Simplify: 3(x + 2)', 'Multiply both terms inside the bracket by 3: 3x + 6.', '{"options": [{"text": "3x + 2", "isCorrect": false}, {"text": "x + 6", "isCorrect": false}, {"text": "3x + 6", "isCorrect": true}, {"text": "3x + 5", "isCorrect": false}]}');
  add_q('Solve: x/4 = 6', 'Multiply both sides by 4: x = 24.', '{"options": [{"text": "x = 1.5", "isCorrect": false}, {"text": "x = 10", "isCorrect": false}, {"text": "x = 24", "isCorrect": true}, {"text": "x = 2", "isCorrect": false}]}');
  add_q('A rectangle is 8 cm long and 5 cm wide. What is its perimeter?', 'Perimeter = 2 × (8 + 5) = 26 cm.', '{"options": [{"text": "13 cm", "isCorrect": false}, {"text": "26 cm", "isCorrect": true}, {"text": "40 cm", "isCorrect": false}, {"text": "30 cm", "isCorrect": false}]}');
  add_q('What is the area of a triangle with base 10 cm and height 6 cm?', 'Area = ½ × base × height = ½ × 10 × 6 = 30 cm².', '{"options": [{"text": "60 cm²", "isCorrect": false}, {"text": "16 cm²", "isCorrect": false}, {"text": "30 cm²", "isCorrect": true}, {"text": "32 cm²", "isCorrect": false}]}');
  add_q('What is 15% of 200?', '15/100 × 200 = 30.', '{"options": [{"text": "15", "isCorrect": false}, {"text": "20", "isCorrect": false}, {"text": "30", "isCorrect": true}, {"text": "45", "isCorrect": false}]}');
  add_q('Expand: (x + 3)(x + 2)', 'x·x + 2x + 3x + 6 = x² + 5x + 6.', '{"options": [{"text": "x² + 5x + 6", "isCorrect": true}, {"text": "x² + 6", "isCorrect": false}, {"text": "x² + 5x + 5", "isCorrect": false}, {"text": "2x + 5", "isCorrect": false}]}');
  add_q('What is the gradient of the line y = 3x + 2?', 'In y = mx + c the gradient is m, so it is 3.', '{"options": [{"text": "2", "isCorrect": false}, {"text": "3", "isCorrect": true}, {"text": "5", "isCorrect": false}, {"text": "1/3", "isCorrect": false}]}');
  add_q('Which values of x satisfy x² = 49?', 'Both 7 and −7 give 49 when squared.', '{"options": [{"text": "x = 7 only", "isCorrect": false}, {"text": "x = −7 only", "isCorrect": false}, {"text": "x = 7 or x = −7", "isCorrect": true}, {"text": "x = 24.5", "isCorrect": false}]}');
  done_quiz;

  new_quiz('Numbers and Geometry', 'Primes, factors, averages, angles and measurement.', 'Mathematics', 'intermediate', '["mathematics", "geometry", "numbers"]');
  add_q('The angles of a triangle add up to:', 'The interior angles of any triangle sum to 180°.', '{"options": [{"text": "90°", "isCorrect": false}, {"text": "180°", "isCorrect": true}, {"text": "270°", "isCorrect": false}, {"text": "360°", "isCorrect": false}]}');
  add_q('A right-angled triangle has shorter sides 3 cm and 4 cm. How long is the hypotenuse?', 'Pythagoras: 3² + 4² = 25, and √25 = 5.', '{"options": [{"text": "5 cm", "isCorrect": true}, {"text": "6 cm", "isCorrect": false}, {"text": "7 cm", "isCorrect": false}, {"text": "12 cm", "isCorrect": false}]}');
  add_q('Using π = 22/7, what is the circumference of a circle of radius 7 cm?', 'C = 2πr = 2 × 22/7 × 7 = 44 cm.', '{"options": [{"text": "22 cm", "isCorrect": false}, {"text": "44 cm", "isCorrect": true}, {"text": "154 cm", "isCorrect": false}, {"text": "49 cm", "isCorrect": false}]}');
  add_q('Which of these numbers is prime?', '17 has only two factors: 1 and 17.', '{"options": [{"text": "15", "isCorrect": false}, {"text": "21", "isCorrect": false}, {"text": "17", "isCorrect": true}, {"text": "27", "isCorrect": false}]}');
  add_q('What is the lowest common multiple (LCM) of 4 and 6?', 'Multiples of 4: 4, 8, 12. Multiples of 6: 6, 12. The first common one is 12.', '{"options": [{"text": "10", "isCorrect": false}, {"text": "12", "isCorrect": true}, {"text": "24", "isCorrect": false}, {"text": "2", "isCorrect": false}]}');
  add_q('What is the highest common factor (HCF) of 12 and 18?', 'The largest number dividing both 12 and 18 is 6.', '{"options": [{"text": "3", "isCorrect": false}, {"text": "6", "isCorrect": true}, {"text": "9", "isCorrect": false}, {"text": "36", "isCorrect": false}]}');
  add_q('What is the mean of 4, 6, 8, 10 and 12?', 'Sum = 40, and 40 ÷ 5 = 8.', '{"options": [{"text": "6", "isCorrect": false}, {"text": "7", "isCorrect": false}, {"text": "8", "isCorrect": true}, {"text": "10", "isCorrect": false}]}');
  add_q('What is the median of 3, 7, 5, 9, 1?', 'In order: 1, 3, 5, 7, 9. The middle value is 5.', '{"options": [{"text": "3", "isCorrect": false}, {"text": "5", "isCorrect": true}, {"text": "7", "isCorrect": false}, {"text": "9", "isCorrect": false}]}');
  add_q('What is the volume of a cuboid 5 cm long, 4 cm wide and 3 cm high?', 'Volume = 5 × 4 × 3 = 60 cm³.', '{"options": [{"text": "12 cm³", "isCorrect": false}, {"text": "47 cm³", "isCorrect": false}, {"text": "60 cm³", "isCorrect": true}, {"text": "94 cm³", "isCorrect": false}]}');
  add_q('Angles on a straight line add up to:', 'Angles on a straight line sum to 180°.', '{"options": [{"text": "90°", "isCorrect": false}, {"text": "180°", "isCorrect": true}, {"text": "270°", "isCorrect": false}, {"text": "360°", "isCorrect": false}]}');
  done_quiz;

  new_quiz('Cells and the Human Body', 'Basic biology: cells, plants, blood and nutrition.', 'Biology', 'beginner', '["biology", "cells"]');
  add_q('What is the basic unit of life?', 'All living things are made of cells.', '{"options": [{"text": "Atom", "isCorrect": false}, {"text": "Cell", "isCorrect": true}, {"text": "Organ", "isCorrect": false}, {"text": "Tissue", "isCorrect": false}]}');
  add_q('Which part of a plant cell carries out photosynthesis?', 'Chloroplasts contain chlorophyll, which captures light.', '{"options": [{"text": "Nucleus", "isCorrect": false}, {"text": "Mitochondrion", "isCorrect": false}, {"text": "Chloroplast", "isCorrect": true}, {"text": "Vacuole", "isCorrect": false}]}');
  add_q('Which organelle releases energy from food in respiration?', 'Mitochondria are where aerobic respiration releases energy.', '{"options": [{"text": "Mitochondrion", "isCorrect": true}, {"text": "Ribosome", "isCorrect": false}, {"text": "Cell wall", "isCorrect": false}, {"text": "Chloroplast", "isCorrect": false}]}');
  add_q('The cell wall of a plant cell is made mainly of:', 'Cellulose gives the plant cell wall its strength.', '{"options": [{"text": "Protein", "isCorrect": false}, {"text": "Cellulose", "isCorrect": true}, {"text": "Fat", "isCorrect": false}, {"text": "Starch", "isCorrect": false}]}');
  add_q('Which blood vessels carry blood away from the heart?', 'Arteries carry blood away from the heart.', '{"options": [{"text": "Veins", "isCorrect": false}, {"text": "Capillaries", "isCorrect": false}, {"text": "Arteries", "isCorrect": true}, {"text": "Nerves", "isCorrect": false}]}');
  add_q('Which gas do plants take in for photosynthesis?', 'Plants use carbon dioxide and water to make glucose.', '{"options": [{"text": "Oxygen", "isCorrect": false}, {"text": "Nitrogen", "isCorrect": false}, {"text": "Carbon dioxide", "isCorrect": true}, {"text": "Hydrogen", "isCorrect": false}]}');
  add_q('The loss of water vapour from the leaves of a plant is called:', 'Water evaporates from leaf surfaces through stomata.', '{"options": [{"text": "Transpiration", "isCorrect": true}, {"text": "Respiration", "isCorrect": false}, {"text": "Digestion", "isCorrect": false}, {"text": "Excretion", "isCorrect": false}]}');
  add_q('Which organs are used for gas exchange in humans?', 'Oxygen enters the blood and carbon dioxide leaves through the lungs.', '{"options": [{"text": "Kidneys", "isCorrect": false}, {"text": "Lungs", "isCorrect": true}, {"text": "Liver", "isCorrect": false}, {"text": "Stomach", "isCorrect": false}]}');
  add_q('Which nutrient is needed mainly for growth and repair?', 'Proteins build and repair body tissues.', '{"options": [{"text": "Proteins", "isCorrect": true}, {"text": "Water", "isCorrect": false}, {"text": "Fibre", "isCorrect": false}, {"text": "Vitamin only", "isCorrect": false}]}');
  add_q('Enzymes are:', 'Enzymes speed up chemical reactions in living things.', '{"options": [{"text": "Minerals", "isCorrect": false}, {"text": "Biological catalysts", "isCorrect": true}, {"text": "Hormones only", "isCorrect": false}, {"text": "Vitamins", "isCorrect": false}]}');
  done_quiz;

  new_quiz('Chemistry Basics', 'Elements, acids, bases and simple reactions.', 'Chemistry', 'beginner', '["chemistry", "acids", "elements"]');
  add_q('What is the chemical symbol for sodium?', 'Sodium comes from the Latin natrium, symbol Na.', '{"options": [{"text": "S", "isCorrect": false}, {"text": "So", "isCorrect": false}, {"text": "Na", "isCorrect": true}, {"text": "N", "isCorrect": false}]}');
  add_q('What is the chemical formula of water?', 'A water molecule has two hydrogen atoms and one oxygen atom.', '{"options": [{"text": "HO", "isCorrect": false}, {"text": "H₂O", "isCorrect": true}, {"text": "H₂O₂", "isCorrect": false}, {"text": "OH₂", "isCorrect": false}]}');
  add_q('What is the pH of a neutral solution such as pure water?', 'pH 7 is neutral; below 7 is acidic and above 7 is alkaline.', '{"options": [{"text": "0", "isCorrect": false}, {"text": "7", "isCorrect": true}, {"text": "10", "isCorrect": false}, {"text": "14", "isCorrect": false}]}');
  add_q('Which gas is produced when a metal such as zinc reacts with dilute acid?', 'Metal + acid gives a salt and hydrogen gas.', '{"options": [{"text": "Oxygen", "isCorrect": false}, {"text": "Carbon dioxide", "isCorrect": false}, {"text": "Hydrogen", "isCorrect": true}, {"text": "Nitrogen", "isCorrect": false}]}');
  add_q('The atomic number of an element is the number of:', 'The atomic number equals the number of protons in the nucleus.', '{"options": [{"text": "Neutrons", "isCorrect": false}, {"text": "Protons", "isCorrect": true}, {"text": "Electrons plus neutrons", "isCorrect": false}, {"text": "Shells", "isCorrect": false}]}');
  add_q('Which of these is a noble gas?', 'Neon is in Group 18, the noble gases.', '{"options": [{"text": "Oxygen", "isCorrect": false}, {"text": "Neon", "isCorrect": true}, {"text": "Nitrogen", "isCorrect": false}, {"text": "Chlorine", "isCorrect": false}]}');
  add_q('What is the chemical name of common salt, NaCl?', 'NaCl is made of sodium and chlorine: sodium chloride.', '{"options": [{"text": "Sodium chloride", "isCorrect": true}, {"text": "Sodium carbonate", "isCorrect": false}, {"text": "Potassium chloride", "isCorrect": false}, {"text": "Sodium oxide", "isCorrect": false}]}');
  add_q('Which two things are needed for iron to rust?', 'Iron rusts when it is in contact with both oxygen and water.', '{"options": [{"text": "Oxygen and water", "isCorrect": true}, {"text": "Nitrogen and water", "isCorrect": false}, {"text": "Hydrogen and oxygen", "isCorrect": false}, {"text": "Carbon dioxide and heat", "isCorrect": false}]}');
  add_q('Which method best separates salt from a salt solution?', 'Heating evaporates the water and leaves the salt behind.', '{"options": [{"text": "Filtration", "isCorrect": false}, {"text": "Evaporation", "isCorrect": true}, {"text": "Magnet", "isCorrect": false}, {"text": "Sieving", "isCorrect": false}]}');
  add_q('An acid turns blue litmus paper:', 'Acids turn blue litmus red.', '{"options": [{"text": "Red", "isCorrect": true}, {"text": "Green", "isCorrect": false}, {"text": "Colourless", "isCorrect": false}, {"text": "Purple", "isCorrect": false}]}');
  done_quiz;

  new_quiz('Physics Basics', 'Forces, energy, electricity and waves.', 'Physics', 'beginner', '["physics", "forces", "electricity"]');
  add_q('What is the SI unit of force?', 'Force is measured in newtons (N).', '{"options": [{"text": "Joule", "isCorrect": false}, {"text": "Watt", "isCorrect": false}, {"text": "Newton", "isCorrect": true}, {"text": "Pascal", "isCorrect": false}]}');
  add_q('Speed is calculated as:', 'Speed = distance ÷ time.', '{"options": [{"text": "Distance × time", "isCorrect": false}, {"text": "Distance ÷ time", "isCorrect": true}, {"text": "Time ÷ distance", "isCorrect": false}, {"text": "Mass × distance", "isCorrect": false}]}');
  add_q('What is the SI unit of electric current?', 'Current is measured in amperes (A).', '{"options": [{"text": "Volt", "isCorrect": false}, {"text": "Ohm", "isCorrect": false}, {"text": "Ampere", "isCorrect": true}, {"text": "Watt", "isCorrect": false}]}');
  add_q('Which of these is a vector quantity?', 'Velocity has both size and direction.', '{"options": [{"text": "Speed", "isCorrect": false}, {"text": "Mass", "isCorrect": false}, {"text": "Velocity", "isCorrect": true}, {"text": "Time", "isCorrect": false}]}');
  add_q('Ohm''s law states that:', 'Voltage = current × resistance.', '{"options": [{"text": "V = I × R", "isCorrect": true}, {"text": "V = I ÷ R", "isCorrect": false}, {"text": "I = V × R", "isCorrect": false}, {"text": "R = V × I", "isCorrect": false}]}');
  add_q('What is the SI unit of energy?', 'Energy and work are measured in joules (J).', '{"options": [{"text": "Newton", "isCorrect": false}, {"text": "Joule", "isCorrect": true}, {"text": "Ampere", "isCorrect": false}, {"text": "Hertz", "isCorrect": false}]}');
  add_q('Sound cannot travel through:', 'Sound needs particles to vibrate, so it cannot travel through empty space.', '{"options": [{"text": "Water", "isCorrect": false}, {"text": "Steel", "isCorrect": false}, {"text": "Air", "isCorrect": false}, {"text": "A vacuum", "isCorrect": true}]}');
  add_q('The image formed by a plane mirror is:', 'A plane mirror gives a virtual image the same size as the object.', '{"options": [{"text": "Real and inverted", "isCorrect": false}, {"text": "Virtual and the same size as the object", "isCorrect": true}, {"text": "Magnified and real", "isCorrect": false}, {"text": "Smaller and real", "isCorrect": false}]}');
  add_q('A body has a mass of 5 kg. Taking g = 10 N/kg, what is its weight?', 'Weight = mass × g = 5 × 10 = 50 N.', '{"options": [{"text": "5 N", "isCorrect": false}, {"text": "15 N", "isCorrect": false}, {"text": "50 N", "isCorrect": true}, {"text": "0.5 N", "isCorrect": false}]}');
  add_q('What is the approximate speed of light in a vacuum?', 'Light travels at about 300 000 000 m/s.', '{"options": [{"text": "3 × 10⁸ m/s", "isCorrect": true}, {"text": "3 × 10⁵ m/s", "isCorrect": false}, {"text": "340 m/s", "isCorrect": false}, {"text": "3 × 10³ m/s", "isCorrect": false}]}');
  done_quiz;

  new_quiz('English Grammar and Vocabulary', 'Tenses, word classes, punctuation and meaning.', 'English', 'beginner', '["english", "grammar", "vocabulary"]');
  add_q('What is the plural of ''child''?', '''Child'' has an irregular plural: children.', '{"options": [{"text": "Childs", "isCorrect": false}, {"text": "Children", "isCorrect": true}, {"text": "Childes", "isCorrect": false}, {"text": "Childrens", "isCorrect": false}]}');
  add_q('What is the past tense of ''go''?', 'The simple past of ''go'' is ''went''.', '{"options": [{"text": "Goed", "isCorrect": false}, {"text": "Gone", "isCorrect": false}, {"text": "Went", "isCorrect": true}, {"text": "Going", "isCorrect": false}]}');
  add_q('Choose the correct word: She ___ to school every day.', 'With ''she'' in the present simple we add -es: goes.', '{"options": [{"text": "go", "isCorrect": false}, {"text": "goes", "isCorrect": true}, {"text": "going", "isCorrect": false}, {"text": "gone", "isCorrect": false}]}');
  add_q('Which word means the same as ''happy''?', '''Joyful'' is a synonym of ''happy''.', '{"options": [{"text": "Sad", "isCorrect": false}, {"text": "Joyful", "isCorrect": true}, {"text": "Angry", "isCorrect": false}, {"text": "Tired", "isCorrect": false}]}');
  add_q('What is the opposite of ''ancient''?', '''Ancient'' means very old; its opposite is ''modern''.', '{"options": [{"text": "Old", "isCorrect": false}, {"text": "Modern", "isCorrect": true}, {"text": "Broken", "isCorrect": false}, {"text": "Huge", "isCorrect": false}]}');
  add_q('A noun is a word that:', 'Nouns name people, places, things and ideas.', '{"options": [{"text": "Describes an action", "isCorrect": false}, {"text": "Names a person, place or thing", "isCorrect": true}, {"text": "Describes a noun", "isCorrect": false}, {"text": "Joins two sentences", "isCorrect": false}]}');
  add_q('Which sentence is correct?', 'With ''he'' we use ''doesn''t'' followed by the base verb.', '{"options": [{"text": "He don''t like tea.", "isCorrect": false}, {"text": "He doesn''t likes tea.", "isCorrect": false}, {"text": "He doesn''t like tea.", "isCorrect": true}, {"text": "He not like tea.", "isCorrect": false}]}');
  add_q('In the sentence ''She runs quickly'', the word ''quickly'' is a(n):', '''Quickly'' tells how she runs, so it is an adverb.', '{"options": [{"text": "Noun", "isCorrect": false}, {"text": "Adjective", "isCorrect": false}, {"text": "Verb", "isCorrect": false}, {"text": "Adverb", "isCorrect": true}]}');
  add_q('Which punctuation mark ends a question?', 'Questions end with a question mark.', '{"options": [{"text": "Full stop", "isCorrect": false}, {"text": "Comma", "isCorrect": false}, {"text": "Question mark", "isCorrect": true}, {"text": "Colon", "isCorrect": false}]}');
  add_q('Choose the correct word: I have lived here ___ 2015.', '''Since'' is used with a starting point in time.', '{"options": [{"text": "for", "isCorrect": false}, {"text": "since", "isCorrect": true}, {"text": "from", "isCorrect": false}, {"text": "during", "isCorrect": false}]}');
  done_quiz;

  new_quiz('Geography of Africa and Rwanda', 'Countries, rivers, mountains and physical geography.', 'Geography', 'beginner', '["geography", "africa", "rwanda"]');
  add_q('What is the capital city of Rwanda?', 'Kigali is the capital and largest city of Rwanda.', '{"options": [{"text": "Butare", "isCorrect": false}, {"text": "Kigali", "isCorrect": true}, {"text": "Gisenyi", "isCorrect": false}, {"text": "Musanze", "isCorrect": false}]}');
  add_q('Which is the longest river in Africa?', 'The Nile is the longest river in Africa.', '{"options": [{"text": "Congo", "isCorrect": false}, {"text": "Niger", "isCorrect": false}, {"text": "Nile", "isCorrect": true}, {"text": "Zambezi", "isCorrect": false}]}');
  add_q('Which is the largest continent?', 'Asia is the largest continent by area and population.', '{"options": [{"text": "Africa", "isCorrect": false}, {"text": "Asia", "isCorrect": true}, {"text": "Europe", "isCorrect": false}, {"text": "North America", "isCorrect": false}]}');
  add_q('The imaginary line at 0° latitude is called the:', 'The Equator is at 0° latitude.', '{"options": [{"text": "Prime Meridian", "isCorrect": false}, {"text": "Equator", "isCorrect": true}, {"text": "Tropic of Cancer", "isCorrect": false}, {"text": "Arctic Circle", "isCorrect": false}]}');
  add_q('Which is the highest mountain in Africa?', 'Kilimanjaro in Tanzania is the highest mountain in Africa.', '{"options": [{"text": "Mount Kenya", "isCorrect": false}, {"text": "Mount Kilimanjaro", "isCorrect": true}, {"text": "Mount Meru", "isCorrect": false}, {"text": "Mount Karisimbi", "isCorrect": false}]}');
  add_q('Which is the largest lake in Africa?', 'Lake Victoria is Africa''s largest lake by area.', '{"options": [{"text": "Lake Kivu", "isCorrect": false}, {"text": "Lake Tanganyika", "isCorrect": false}, {"text": "Lake Victoria", "isCorrect": true}, {"text": "Lake Malawi", "isCorrect": false}]}');
  add_q('Which instrument measures rainfall?', 'A rain gauge collects and measures rainfall.', '{"options": [{"text": "Thermometer", "isCorrect": false}, {"text": "Barometer", "isCorrect": false}, {"text": "Rain gauge", "isCorrect": true}, {"text": "Anemometer", "isCorrect": false}]}');
  add_q('The breaking down of rocks by weather is called:', 'Weathering breaks rocks down where they are.', '{"options": [{"text": "Weathering", "isCorrect": true}, {"text": "Deposition", "isCorrect": false}, {"text": "Erosion by ice only", "isCorrect": false}, {"text": "Sedimentation", "isCorrect": false}]}');
  add_q('Which national park in Rwanda is famous for mountain gorillas?', 'Volcanoes National Park, in the Virunga mountains, is home to mountain gorillas.', '{"options": [{"text": "Akagera National Park", "isCorrect": false}, {"text": "Nyungwe National Park", "isCorrect": false}, {"text": "Volcanoes National Park", "isCorrect": true}, {"text": "Gishwati-Mukura National Park", "isCorrect": false}]}');
  add_q('A map scale of 1:50 000 means 1 cm on the map represents:', '50 000 cm = 500 m.', '{"options": [{"text": "50 m on the ground", "isCorrect": false}, {"text": "500 m on the ground", "isCorrect": true}, {"text": "5 km on the ground", "isCorrect": false}, {"text": "50 km on the ground", "isCorrect": false}]}');
  done_quiz;

  new_quiz('History: Rwanda, Africa and the World', 'Key dates and events in Rwandan, African and world history.', 'History', 'intermediate', '["history", "rwanda", "africa"]');
  add_q('In which year did Rwanda become independent?', 'Rwanda became independent on 1 July 1962.', '{"options": [{"text": "1960", "isCorrect": false}, {"text": "1962", "isCorrect": true}, {"text": "1965", "isCorrect": false}, {"text": "1972", "isCorrect": false}]}');
  add_q('On which date is Liberation Day celebrated in Rwanda?', 'Liberation Day, 4 July, marks the end of the Genocide against the Tutsi in 1994.', '{"options": [{"text": "1 July", "isCorrect": false}, {"text": "4 July", "isCorrect": true}, {"text": "7 April", "isCorrect": false}, {"text": "1 February", "isCorrect": false}]}');
  add_q('In which year did the First World War begin?', 'The First World War began in 1914.', '{"options": [{"text": "1905", "isCorrect": false}, {"text": "1914", "isCorrect": true}, {"text": "1918", "isCorrect": false}, {"text": "1939", "isCorrect": false}]}');
  add_q('In which year did the Second World War end?', 'The Second World War ended in 1945.', '{"options": [{"text": "1939", "isCorrect": false}, {"text": "1943", "isCorrect": false}, {"text": "1945", "isCorrect": true}, {"text": "1950", "isCorrect": false}]}');
  add_q('The Berlin Conference, which set rules for the colonisation of Africa, began in:', 'The conference met in 1884 to 1885.', '{"options": [{"text": "1884", "isCorrect": true}, {"text": "1914", "isCorrect": false}, {"text": "1960", "isCorrect": false}, {"text": "1800", "isCorrect": false}]}');
  add_q('Who was the first president of independent Kenya?', 'Jomo Kenyatta led Kenya after independence in 1963.', '{"options": [{"text": "Julius Nyerere", "isCorrect": false}, {"text": "Jomo Kenyatta", "isCorrect": true}, {"text": "Kwame Nkrumah", "isCorrect": false}, {"text": "Milton Obote", "isCorrect": false}]}');
  add_q('Which ancient civilisation built the pyramids at Giza?', 'The pyramids at Giza were built by ancient Egyptians.', '{"options": [{"text": "Romans", "isCorrect": false}, {"text": "Greeks", "isCorrect": false}, {"text": "Egyptians", "isCorrect": true}, {"text": "Persians", "isCorrect": false}]}');
  add_q('The Industrial Revolution began in:', 'It began in Britain in the 18th century.', '{"options": [{"text": "Britain", "isCorrect": true}, {"text": "Rwanda", "isCorrect": false}, {"text": "Japan", "isCorrect": false}, {"text": "Brazil", "isCorrect": false}]}');
  add_q('The African Union replaced which organisation?', 'The AU replaced the Organisation of African Unity in 2002.', '{"options": [{"text": "League of Nations", "isCorrect": false}, {"text": "Organisation of African Unity", "isCorrect": true}, {"text": "East African Community", "isCorrect": false}, {"text": "NATO", "isCorrect": false}]}');
  add_q('In which year did Nelson Mandela become president of South Africa?', 'Mandela was elected president after the 1994 elections.', '{"options": [{"text": "1990", "isCorrect": false}, {"text": "1994", "isCorrect": true}, {"text": "1999", "isCorrect": false}, {"text": "1980", "isCorrect": false}]}');
  done_quiz;

  COMMIT;
END;
/
