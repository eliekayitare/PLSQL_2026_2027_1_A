
# SAPEMS
## Student Academic Performance and Enrollment Management System
### Final project – Database development with PL/SQL (INSY 8311)

![Student information](docs/img/00_cover_student.png)
<img width="1083" height="506" alt="00_cover_student" src="https://github.com/user-attachments/assets/4e44c4e9-d514-4d08-81d5-d716c67ca493" />


**README · Start guide, step-by-step use guide, key terms and references** · Version 9 · 10th December 2026

---

# SAPEMS – Student Academic Performance and Enrollment Management System
### Final project · INSY 8311 · Student 29496 – Daniel DUSHIMIMANA · Version 9
### Start guide, step-by-step use guide, key terms and references

**Mission:** To improve student academic performance to become excellent at all (95% and above).
**Vision:** Our good future depend on our hard working today.

This document takes a person who has **only the zip file** to a **running website**, and then guides him or her through **every main user role** (Registrar → Lecturer → Registrar → Student → Registrar) until the whole cycle is done.

**Quick summary – two ways to open the website**

| | **Option A – sample data (easy test)** | **Option B – your real Oracle database** |
|---|---|---|
| Needs Oracle? | No | Yes (Oracle 21c XE, schema `DANIEL`) |
| Command | `python app.py` | `set SAPEMS_DB=oracle` + the three `ORACLE_…` settings + `python app.py` |
| Data | 10,000 sample students in the file `demo.db` | The tables of your own Oracle database |
| Use it for | First try, demonstration, learning the screens | Real test and the final evaluation |

**Contents**

- **Part 1** – The package: what is in the zip and what you need
- **Part 2** – Open the website: **Option A** (sample data) and **Option B** (Oracle)
- **Part 3** – Use the website until every main role is done (Registrar, Lecturer, Student, phone)
- **Part 4** – Other things to know: accounts, phone (USSD), optional keys, rules, troubleshooting, limits
- **Part 5** – Key terms explained
- **Part 6** – References

---

# Part 1 – The package

## 1.1 What you receive

You receive one zip file called **`29496_Daniel_DUSHIMIMANA_Final project.zip`**. After you extract it you get the folder structure below. The website itself is in the folder **`sapems`**, and the program that starts it is **`app.py`**.

![Folder structure](docs/img/t0_tree.png)

<img width="1800" height="648" alt="t0_tree" src="https://github.com/user-attachments/assets/51ef9369-17c7-481f-a2de-32c04458b6ce" />

## 1.2 What you need

| Need | Details |
|---|---|
| Computer | Windows 10/11 (Mac and Linux also work – see the note at the end of Part 2) |
| Python | Version **3.10 or newer** – free from https://www.python.org/downloads/ |
| Internet | Only **once**, to install the Python packages (step 2.3). Afterwards the site runs on your own computer without internet (the real Course AI and videos need internet, see 4.3). |
| Browser | Chrome, Edge or Firefox |
| Oracle | **Only for Option B:** Oracle Database 21c XE running on your computer, and SQL Developer to run the scripts. |

---

# Part 2 – Open the website

Do steps 2.1 to 2.3 **once**. Then choose **Option A** or **Option B**.

## 2.1 Install Python (skip if `python --version` already shows 3.10 or newer)
1. Download Python from https://www.python.org/downloads/ and run the installer.
2. **Tick "Add python.exe to PATH"** on the first screen, then click *Install Now*.

## 2.2 Unzip the project and open a Command Prompt in the `sapems` folder
1. Right-click **`29496_Daniel_DUSHIMIMANA_Final project.zip`** → **Extract All…** → **Extract**. (Never run the website from inside the zip.)
2. Open the extracted folder `29496_Daniel_DUSHIMIMANA_Final project`, then open the folder **`sapems`**. You must see `app.py`, `run.py` and `requirements.txt` there.
3. Click the **address bar** of File Explorer, type `cmd` and press **Enter**. A black window opens already inside `sapems`.

![Command Prompt opened in the sapems folder](docs/img/t1_cmd.png)
<img width="1720" height="306" alt="t1_cmd" src="https://github.com/user-attachments/assets/c5fd5e93-826b-4205-abd3-fea17de2ca6d" />


Check Python: type `python --version`. You should see `Python 3.x.x` (3.10 or higher). If Windows says *"python is not recognized"*, try `py --version`; if that works, write `py` instead of `python` in every command of this guide. If neither works, repeat 2.1 and tick *Add python.exe to PATH*.

## 2.3 Install the packages (once only)
```
pip install -r requirements.txt
```
Wait for *Successfully installed …* (1–3 minutes, internet needed). If `pip` is not recognized, use `python -m pip install -r requirements.txt`.

![pip install finished](docs/img/t2_pip.png)
<img width="1720" height="388" alt="t2_pip" src="https://github.com/user-attachments/assets/ba20cbb1-41a8-4769-a7c7-02fc02197373" />

---

## OPTION A – Sample data (the easy way to test)

Use this to try the website at once. It needs **no Oracle**. The 10,000 students (24 departments, 350 lecturers, 112 courses, 10,000 study-habit records, 64,501 enrolments with grades) come from `data/sample_data_10000.sql` and are stored in the small file `demo.db`. **Your Oracle database is not touched.**

**A1.** In the Command Prompt inside `sapems`, type:
```
python app.py
```
(`python run.py` does the same.)

**A2.** You should see the message **"OPTION A – using the SAMPLE data … SAPEMS is running. Open http://127.0.0.1:5000"**. **Leave the window open** – closing it stops the website.

![Option A started](docs/img/t5_optA.png)
<img width="1800" height="354" alt="t5_optA" src="https://github.com/user-attachments/assets/3b297e02-89a5-4369-8b85-ef274b6a76ce" />

**A3.** Open your browser and go to **http://127.0.0.1:5000** (or `localhost:5000`). The login page appears:

![Login page](docs/img/01_login.png)
<img width="1280" height="800" alt="01_login" src="https://github.com/user-attachments/assets/14a1aff1-da55-4806-b201-fd2c8654f5d2" />

**A4.** Log in with an account of **section 2.4**, for example `registrar` / `registrar123`, and continue with **Part 3**.

**Stop / start again / reset.** Stop: click the black window and press **Ctrl + C**. Start again: open a Command Prompt in `sapems` (2.2 step 3) and run `python app.py`. Reset the sample data to its original state (this changes only `demo.db`): stop the site, then `python seed_demo.py` and `python create_users.py --students 40`.

---

## OPTION B – Your real Oracle database

Use this to run the website on **your own Oracle database** (21c XE, schema `DANIEL`, service `localhost:1521/XEPDB1`). Do **B1 once**, then B2–B5 each time.

### B1. Prepare the database (once)
In **SQL Developer**, connected as `DANIEL`, open each file of the `sapems\sql` folder and run it with **Run Script (F5)**, in this order:

1. `oracle_setup.sql`  2. `oracle_setup_v3.sql`  3. `oracle_setup_v4.sql`  4. `oracle_setup_v5.sql`  5. `oracle_setup_v6.sql`  6. `oracle_setup_v8.sql`  7. `oracle_setup_v9.sql`

If you ran the older ones before, run only those you have not run (at least v8 and v9). Scripts v8 and v9 are safe to run twice.

*Optional – put the 10,000-student sample data into Oracle:* `data/sample_data_10000.sql` has two traps: (1) 150 duplicated enrolment rows (same student, course and semester) break its own UNIQUE rule – delete the duplicates, keeping the lowest `enroll_id`; (2) many 2026S1 enrolments exceed the course capacity – load the data before the capacity trigger exists, or disable the trigger while loading. Afterwards you may run `sql/oracle_fix_data_v8.sql`.

### B2. Tell the website where your database is
In the Command Prompt inside `sapems`, type these four lines (press Enter after each). Replace `USER_NAME` with your Oracle user (for example `DANIEL`) and `YOUR_PASSWORD` with **your own** password:

```
set SAPEMS_DB=oracle
set ORACLE_USER=USER_NAME
set ORACLE_PASSWORD=YOUR_PASSWORD
set ORACLE_DSN=localhost:1521/XEPDB1
```

* The settings are valid **only in this window**. If you close it, type them again.
* Do not share a screenshot of this window, and never save the password in a file.
* PowerShell uses another syntax: `$env:SAPEMS_DB="oracle"`, `$env:ORACLE_USER="USER_NAME"`, `$env:ORACLE_PASSWORD="YOUR_PASSWORD"`, `$env:ORACLE_DSN="localhost:1521/XEPDB1"`.
* Mac/Linux: `export SAPEMS_DB=oracle` (and the same for the other three).
* Prefer not to type the password in the command? Run `python run.py oracle` instead – it asks for it hidden.

### B3. Create the website accounts (once) – in the same window
```
python create_users.py
```
It creates `registrar`, one `lect<ID>` account for every lecturer and 20 student accounts in your Oracle table `APP_USER` (use `--students 40` for 40). Passwords: see 2.4.

### B4. Check the database (read-only)
```
python tools/check_oracle.py
```
It tests the connection, every table and column, row counts, views and triggers, data quality, the GPA / recommendation / capacity calculations and a reconnect, and prints **PASS** or **FAIL** per section (a FAIL line says which script to run). It changes nothing. **If a line fails, send me the printout.**

![Oracle check](docs/img/t7_check.png)
<img width="1800" height="606" alt="t7_check" src="https://github.com/user-attachments/assets/4763a1c6-820e-4313-9a00-3640a4a7a82c" />

### B5. Start the website on Oracle
```
python app.py
```
You should see **"OPTION B – connected to your Oracle database as …"** and then "SAPEMS is running". Open **http://127.0.0.1:5000**.

![Option B started](docs/img/t6_optB.png)
<img width="1800" height="438" alt="t6_optB" src="https://github.com/user-attachments/assets/a0bdc289-a48c-4de4-b185-56fccfbf719f" />

If it says **"could not connect to Oracle"**: check that the database service (Windows service *OracleServiceXE*) and the listener (`lsnrctl status`) are running, and that the four settings of B2 were typed in this same window. **DPY-4011** ("the database or network closed the connection") is handled by the code: connections are tested before use, dead ones are replaced, reads are retried once, and the Registrar's approval is one single transaction.

**Mac / Linux (both options):** use `python3` and `pip3`; open Terminal and `cd` into the `sapems` folder.

## 2.4 Accounts and passwords

| Role | Username | Password | Notes |
|---|---|---|---|
| **Registrar** (administrator) | `registrar` | `registrar123` | Sees and controls everything |
| **Lecturer** | `lect13` | `lect123` | Teaches *Business Database Systems* (used in Part 3). Every lecturer is `lect<ID>`, e.g. `lect121`, `lect301`. Only 95 of the 350 sample lecturers teach a course; the others see an empty *My classes*. |
| **Student** | `s1`, `s2` … `s40` | `student123` | `s1` = Emmanuel Dusabe (used in Part 3). Other students have no login yet; they can use **Sign up**. |

* These are **test passwords**. Change them under **My profile** before showing the site to other people.
* **Sign up (first use):** on the login page click **Sign up**, choose Student or Lecturer, enter your **ID number** and the **e-mail registered** for you in the database, then choose a username and a strong password. The Registrar account cannot be created this way.
* After 5 wrong passwords an account is locked for about 10 minutes.

![Sign up page](docs/img/30_signup.png)
<img width="1280" height="800" alt="30_signup" src="https://github.com/user-attachments/assets/844fd6be-75c4-485f-bc28-87d9bc2c5411" />

---

# Part 3 – Use the website until every main role is done

This is one complete test round. It follows the real life of a semester: the Registrar prepares, the lecturer enters marks, the Registrar ends the semester, the student registers and asks for changes, and the Registrar decides. **Use the names in the guide.** They are real in the sample data (Option A). With Option B (your Oracle data) pick any lecturer and any student of that lecturer's course.

> **Tip:** use a normal browser window for one role and a **private/incognito window** for another, so that you can stay logged in as two roles at once.
> **Start over:** (Option A only) stop the site, run `python seed_demo.py` and `python create_users.py --students 40`, start again.

## Round 1 – Registrar prepares the semester
Log in as **`registrar` / `registrar123`**.

![Registrar home](docs/img/07_registrar_home.png)
<img width="1280" height="800" alt="07_registrar_home" src="https://github.com/user-attachments/assets/d50b6ee3-8449-4e32-b07b-eb9dd5cc3c5e" />

1. **Home** – read the 3 key updates and the numbers of students, lecturers and courses.
2. **Settings → Business rules** – every rule of the system is listed. Switchable rules show a **Switch off / Switch on** button; rules fixed by the database show no button. Leave them as they are for this round.

   ![Business rules](docs/img/22_rules.png)
   <img width="1280" height="800" alt="22_rules" src="https://github.com/user-attachments/assets/6ade920b-a724-4b3c-885f-dd2c71a69039" />

4. **News** – write a title and a message and publish it. Every account will see it on its **News** tab.

   ![News](docs/img/13_news.png)
   <img width="1280" height="800" alt="13_news" src="https://github.com/user-attachments/assets/37464e0b-313b-4c70-8c82-ca4f99354aad" />

6. **Staff chat** – send a message to *All lecturers* (group) or open one lecturer for a private conversation.

   ![Staff chat](docs/img/17_staff_chat.png)
<img width="1280" height="800" alt="17_staff_chat" src="https://github.com/user-attachments/assets/af27931b-ad67-4a86-b26d-5403bbf87b4b" />

## Round 2 – Lecturer enters and submits the marks
Open a second window (private window) and log in as **`lect13` / `lect123`** (Didier Nsanzimana, *Business Database Systems*).

1. **Courses** (or *My classes*) → open **Business Database Systems**. The page lists the students with boxes for each mark. The maximum points are in the column headings: Mid /20, Final /40, Quiz /10, Assign /10, Proj /10, Partic /5, Attend /5 (total 100).
2. Find **Emmanuel Dusabe #1**, type for example **15, 30, 8, 8, 8, 4, 5** and press **Save** on that row.

   ![Entering marks](docs/img/40_lect_marks.png)
   <img width="1280" height="800" alt="40_lect_marks" src="https://github.com/user-attachments/assets/f881883d-4fb5-4c01-a81c-7c8fa4da565d" />

4. The message *"Marks saved. Total recalculated automatically."* appears and the **Total** becomes **78** (the database computes it).

   ![Saved](docs/img/41_lect_saved.png)
   <img width="1280" height="800" alt="41_lect_saved" src="https://github.com/user-attachments/assets/b808c6f8-54ae-4716-af75-bab0f4f82851" />

6. Press **Submit marks to Registrar (lock)**. The marks that have a final and project mark are locked; students with missing marks are skipped and listed in the message.

   ![Submitted](docs/img/42_lect_submit.png)
   <img width="1280" height="800" alt="42_lect_submit" src="https://github.com/user-attachments/assets/afe9fd3b-88f9-4dc3-9e3e-cf82ed0b7090" />

8. Look at the other lecturer pages: **Assessments** (marks of all previous semesters of *his* students, with filters and CSV download), **Course AI** (ask about the course; *Delete previous chat*), **Requests** (ask the Registrar to change a capacity or unlock marks), **Usage report** (only his own use and his students' habits).

   ![Assessments](docs/img/15_assess_lect.png)
<img width="1280" height="800" alt="15_assess_lect" src="https://github.com/user-attachments/assets/890b3ecf-b445-4ad2-86d9-571e56b6ca98" />

## Round 3 – Registrar ends the semester and prepares the next one
Back in the Registrar window.

1. **Semester** – the page shows how many records the lecturers submitted. Tick **"end anyway (release only the submitted records)"** and press **End 2026S1 and release marks**. Confirm the question.

   ![Semester control](docs/img/43_sem_before.png)
   <img width="1280" height="800" alt="43_sem_before" src="https://github.com/user-attachments/assets/e42427f9-ab8f-47de-adbc-1bba3ddcc19f" />

   ![End anyway](docs/img/44_sem_tick.png)
   <img width="1280" height="800" alt="44_sem_tick" src="https://github.com/user-attachments/assets/6e88dc0b-2d80-4c7e-a687-f1d21e7ae074" />


   Result: pass/fail and the new recommendations are released to all students, and registration for **2026S2** opens.

   ![Semester ended](docs/img/45_sem_ended.png)
   <img width="1280" height="800" alt="45_sem_ended" src="https://github.com/user-attachments/assets/04092d0d-f451-4a24-a86d-131198b5cad6" />

3. **Capacity** – press **Generate / refresh the proposal from student recommendations**. The system counts the students its recommendations send to each course, adds 10 % and proposes a capacity. Press **Approve** (or change the number first). The capacity can never be lower than the students already registered.

   ![Capacity proposal](docs/img/46_capacity.png)
   <img width="1280" height="800" alt="46_capacity" src="https://github.com/user-attachments/assets/4ca892a7-cd0c-45a8-ade7-50b33565de82" />

   ![Capacity approved](docs/img/47_capacity_approved.png)
   <img width="1280" height="800" alt="47_capacity_approved" src="https://github.com/user-attachments/assets/aed00cc4-3cb2-4a76-82a5-7f6087cebb2f" />

5. **Recommendations** – the system recommends courses to every student. Choose a GPA class (*Fail, Pass, Good, Very good*) and the status *Waiting / Approved / Modified*, open a student, then **Approve as it is**, change the **limits**, **add** or **remove** a course. A **reason is required** and the student reads it. **Approve all waiting** approves a whole class at once.

   ![Recommendations](docs/img/23_recs.png)
   <img width="1280" height="800" alt="23_recs" src="https://github.com/user-attachments/assets/b5ea5ddb-fa1e-4c4e-b305-eea6d1f908c5" />

   ![One student](docs/img/24_rec_one.png)
   <img width="1280" height="800" alt="24_rec_one" src="https://github.com/user-attachments/assets/f2a41a01-350c-4d82-a16e-6780bcf66452" />


## Round 4 – Student registers and asks the Registrar
Open a third window (or log out) and log in as **`s1` / `student123`** (Emmanuel Dusabe).

1. **Home** – after the release you see your **GPA out of 20**, your class (*Pass*), the courses you may take (4), the maximum credits (16) and your recommended courses.

   ![Student after release](docs/img/48_student_released.png)
   <img width="1280" height="800" alt="48_student_released" src="https://github.com/user-attachments/assets/11449c88-f9cb-44ad-bafc-266f67b76fe6" />

3. **Register** – the table lists your recommended courses ("Recommended"). Press **Register** on one course; **Drop** deletes the registration. A course that is not recommended cannot be registered, and you cannot go over your limits.

   ![Register](docs/img/49_enroll.png)
   <img width="1280" height="800" alt="49_enroll" src="https://github.com/user-attachments/assets/7fdaed23-5a2d-467f-8bb9-ba726907fbcd" />

   ![Registered](docs/img/50_registered.png)
   <img width="1280" height="800" alt="50_registered" src="https://github.com/user-attachments/assets/e19c4579-099d-44cc-af03-b41ff8cf32bb" />
  
   



5. **Requests** – you need more courses? Enter the **total** number of courses and credits, choose the courses you want (hold Ctrl for several), write your **reason** and press **Send request**.

   ![Request form](docs/img/51_request_form.png)
   <img width="1280" height="800" alt="51_request_form" src="https://github.com/user-attachments/assets/5b8bd1c4-3802-47d0-840e-4602c73c8221" />


   ![Request sent](docs/img/52_request_sent.png)
   <img width="1280" height="800" alt="52_request_sent" src="https://github.com/user-attachments/assets/8cbaae5d-db30-4477-8792-280878734af7" />

7. **Notebook** – create a **private notebook password** (6 or more characters, different from your login). Your documents are encrypted with it. Press **Lock notebook**; if you now "forget" the password, write a reason and press **Ask the Registrar to reset**.

   ![Create notebook](docs/img/53_notebook_new.png)
   <img width="1280" height="800" alt="53_notebook_new" src="https://github.com/user-attachments/assets/186d2940-ff25-4e6c-976e-09155330a5d0" />

   ![Locked notebook and reset request](docs/img/54_notebook_locked.png)
   <img width="1280" height="800" alt="54_notebook_locked" src="https://github.com/user-attachments/assets/99cd77e0-43db-4425-86c4-d74c58cb4507" />

   ![Reset asked](docs/img/55_notebook_asked.png)
   <img width="1280" height="800" alt="55_notebook_asked" src="https://github.com/user-attachments/assets/03a32299-b2af-47df-b0ca-f3b2bba2db99" />

9. Look at the other student pages: **My classes** and **Course AI**, **Timetable** (class timetable + your own events, calendar download), **My grades**, **Advice**, **Predict**, **Ask**, **Life status**, **News**.

   ![Timetable](docs/img/03_timetable.png)
   <img width="1280" height="800" alt="03_timetable" src="https://github.com/user-attachments/assets/9102c3e0-97c1-45ea-9e69-9c9647ee2477" />

   ![Course AI](docs/img/21_study_ai.png)
   <img width="1280" height="800" alt="21_study_ai" src="https://github.com/user-attachments/assets/af340160-49b7-4d93-9bf5-c3f63f291592" />

   ![Predict](docs/img/14_predict.png)
<img width="1280" height="800" alt="14_predict" src="https://github.com/user-attachments/assets/b22c13e4-6db5-4d7c-871c-fb0e0c13b49c" />

## Round 5 – Registrar decides the requests
Back in the Registrar window → **Requests**. The menu badge shows the number of waiting requests.

![Waiting requests](docs/img/56_requests_pending.png)
<img width="1280" height="800" alt="56_requests_pending" src="https://github.com/user-attachments/assets/f3d8c3b6-d80c-4f56-82bf-889505e1a42e" />


1. **Student course request** – check the numbers (total courses, maximum credits) and the courses ticked, write your **reason** (required) and press **Approve** or **Reject**. If approved, the new limits and the added courses are saved together with the decision.

   ![Request card](docs/img/57_request_card.png)
   <img width="996" height="314" alt="57_request_card" src="https://github.com/user-attachments/assets/fc555654-1695-4184-a286-d3e5fd2a3b2e" />

3. **Notebook password reset request** – the Registrar can reset only for a waiting request. Write a reason (required) and press **Reset password** (the student's old notebook documents are deleted because they are encrypted with the forgotten password; the Registrar can never read them) or **Reject**.

   ![Reset card](docs/img/58_nb_card.png)
   <img width="996" height="150" alt="58_nb_card" src="https://github.com/user-attachments/assets/1a0dd75c-daf4-4985-8eb0-a695947eb011" />

   ![All decided](docs/img/59_requests_done.png)
   <img width="1280" height="800" alt="59_requests_done" src="https://github.com/user-attachments/assets/5a2af0e3-020e-4477-bd64-e4fa4845b0f8" />

5. **Lecturer requests** (same page, lower) – approve or reject with a reason, and change the number if needed (for example a capacity).
6. **Assessments**, **Usage report** and **History** – the Registrar sees all marks since the start of the system, what every user did, and every action (each decision above is recorded).

   ![All assessments](docs/img/19_assessment_all.png)
   <img width="1280" height="800" alt="19_assessment_all" src="https://github.com/user-attachments/assets/2c90e52c-194f-4484-992b-d93e7f5edb8e" />
 ![Uploading 51_request_form.png…]()
    <img width="1280" height="800" alt="51_request_form" src="https://github.com/user-attachments/assets/145adf1f-c914-4c26-8e10-2b7fd9e6942f" />
  

 


## Round 6 – Student sees the decisions
Back in the student window (`s1`).
![Uploading 19_assessment_all.png…]()
<img width="1280" height="800" alt="19_assessment_all" src="https://github.com/user-attachments/assets/241e9f50-df64-45b8-a31a-c0d7b8290b21" />



1. **Requests** – the answer and the **Registrar's reason** are shown.

   ![Answer to the request](docs/img/60_request_answer.png)
<img width="1280" height="800" alt="60_request_answer" src="https://github.com/user-attachments/assets/40eb5560-af2e-472a-9d8b-b1993b6a2198" />

   
3. **Register** – a note says **"Changed by the Registrar"** with your new limits and the added course; you can now register it (the system allows exactly what the Registrar approved).

   ![Register after approval](docs/img/61_enroll_after.png)
   <img width="1280" height="800" alt="61_enroll_after" src="https://github.com/user-attachments/assets/ee93b258-2e01-4536-9635-215826877457" />

5. **Notebook** – the reset was approved: create a new private password. The request history shows the Registrar's reason.

   ![Notebook after reset](docs/img/62_notebook_reset_done.png)
   <img width="1280" height="800" alt="62_notebook_reset_done" src="https://github.com/user-attachments/assets/4b207391-13b0-4022-8da3-bb789f19c4ff" />


## Round 7 – The phone (no internet)
Open **http://127.0.0.1:5000/ussd/simulator** (no login needed). Type **`*29496#`**, press **Send**, choose **1** (Student), type the student number **1**, then the password **`student123`**. You see only the **3 key updates** of that role. No password is needed to dial; it is asked after you choose the role.

![Dial](docs/img/63_ussd_1.png)

<img width="700" height="720" alt="63_ussd_1" src="https://github.com/user-attachments/assets/83444476-153c-4a05-9a63-dc0ead6e7461" />



![Password](docs/img/64_ussd_2.png)

 <img width="700" height="720" alt="64_ussd_2" src="https://github.com/user-attachments/assets/20fea991-f8f2-4f32-9f1f-b3fc553ef4c2" />


![The 3 key updates](docs/img/65_ussd_3.png)

 <img width="700" height="720" alt="65_ussd_3" src="https://github.com/user-attachments/assets/e1420ef6-5da0-44df-b44d-9e0f56798642" />


## Round 8 – Finish: checklist
Tick every line. When all are ticked, every main role has been used and the test is complete.

- [ ] Registrar: logged in, read Settings → Business rules, published News, sent a Staff chat message
- [ ] Lecturer: entered and saved marks, submitted (locked) them, opened Assessments and Course AI
- [ ] Registrar: ended the semester, generated and approved a capacity, reviewed a recommendation
- [ ] Student: saw the released result, registered a course, sent a request, created a notebook and asked for a reset
- [ ] Registrar: approved/rejected the request with a reason and reset the notebook for the waiting request
- [ ] Student: read the answer, registered the added course, created a new notebook password
- [ ] Phone: opened the USSD simulator and read the 3 key updates
- [ ] Registrar: opened **History** and found all of the above recorded

---

# Part 4 – Other things to know

## 4.1 What each role can do (summary)

| Role | Main pages |
|---|---|
| **Student** | Home (GPA /20, class, 3 key updates) · My classes + Course AI · Notebook · Timetable (own + class) · My grades · Advice · Register · Requests · Predict · Life status · Ask · News |
| **Lecturer** | My classes (marks, notes, chat) · Course AI · Courses · Assessments (previous semesters) · Requests · At-risk · Life claims · Usage report · Forecast · Ask · News · Staff chat |
| **Registrar** | Semester · Capacity · Enrollment · Recommendations · Requests (student, lecturer, notebook reset) · Assessments (all) · Usage report · History · Users · Database · Forecast · News · Staff chat · **Settings** (rules on/off, how it works, help) |


**Screens you have not met in Part 3**

*Student* – My classes, My grades and Ask:

![My classes](docs/img/05_classes.png)
<img width="1280" height="800" alt="05_classes" src="https://github.com/user-attachments/assets/8461cbb4-9130-4ad4-9ca9-08e2005a929d" />

![My grades](docs/img/34_grades.png)
<img width="1280" height="800" alt="34_grades" src="https://github.com/user-attachments/assets/b6126378-2fd2-400d-aea7-f7c00ead8d11" />

![Ask](docs/img/33_ask.png)
<img width="1280" height="800" alt="33_ask" src="https://github.com/user-attachments/assets/275dfcd7-9edc-4234-aa84-4ce40a981831" />


*Lecturer* – home page:

![Lecturer home](docs/img/06_lecturer_home.png)
<img width="1280" height="800" alt="06_lecturer_home" src="https://github.com/user-attachments/assets/bab4e92e-803a-405b-835c-4d6b499ee546" />


*Registrar* – Users (accounts), History (audit log), Settings and the database diagram:

![Users](docs/img/09_users.png)
<img width="1280" height="800" alt="09_users" src="https://github.com/user-attachments/assets/deeccffb-d38b-4d97-9677-64dbdeb1ed72" />

![History](docs/img/36_audit.png)
<img width="1280" height="800" alt="36_audit" src="https://github.com/user-attachments/assets/76d3fd36-383b-45be-ab3b-02d3171a8f8c" />

![Settings](docs/img/16_settings.png)

<img width="1280" height="800" alt="16_settings" src="https://github.com/user-attachments/assets/36465c88-d60b-4afd-8e49-7928a37e84d9" />

![Database diagram](docs/img/10_erd.png)
<img width="1280" height="800" alt="10_erd" src="https://github.com/user-attachments/assets/b7af679c-f415-4e25-87ed-c7a4d989d8d4" />

*On a phone* – the website adapts to a small screen (menu opens with the ☰ button):

![Phone home](docs/img/11_mobile_home.png)

<img width="390" height="800" alt="11_mobile_home" src="https://github.com/user-attachments/assets/29037b6e-1094-43fc-a365-3bb23f1c22da" />

![Phone menu](docs/img/12_mobile_menu.png)

<img width="390" height="800" alt="12_mobile_menu" src="https://github.com/user-attachments/assets/d00de2bc-a3de-4476-907a-3977123c59e1" />


*Profile* – change your password and picture:

![Profile](docs/img/04_profile.png)
<img width="1280" height="800" alt="04_profile" src="https://github.com/user-attachments/assets/5a5aa4a8-72cc-4151-9b6d-2778f031f09c" />


Recommendation rules (set by your handwritten rules): **Fail** – failed courses are repeated, at most 3 courses; **Pass** – 4 courses related to the previous ones; **Good** – 5 (2 new + 3 related); **Very good** – 7 (3 unrelated + 4 related); **new student** – 3. Students register only recommended courses; only the Registrar changes them.

## 4.2 Phone without internet (USSD)
The code is **`*29496#`** (change it with the variable `USSD_CODE`). The simulator (`/ussd/simulator`) shows what a phone would show. A **real phone** can use it only when a mobile operator or USSD gateway (for example Africa's Talking or MTN Rwanda) is contracted and pointed to `https://your-server/ussd` on a public HTTPS server.

## 4.3 Optional keys (set before `python app.py`, same way as in B2)
| Variable | Effect |
|---|---|
| `ANTHROPIC_API_KEY` | Makes the Course AI a real AI that searches the internet. Without it, it answers from course notes and gives research links. |
| `YOUTUBE_API_KEY` | Enables the study video picks. |
| `USSD_CODE` | Changes the USSD code. |

## 4.4 If something goes wrong

| Problem | What to do |
|---|---|
| `'python' is not recognized` | Reinstall Python and tick *Add python.exe to PATH*, or use `py` instead of `python`. |
| `pip` is not recognized | Use `python -m pip install -r requirements.txt`. |
| `ModuleNotFoundError: No module named 'flask'` | Step 2.3 was not done – run `pip install -r requirements.txt` in the `sapems` folder. |
| `Address already in use` (port 5000) | An old SAPEMS window or another program uses port 5000. Close it and start again. |
| Browser says "can't connect" | The black window was closed or shows an error; start again and keep it open. |
| Option B: "could not connect to Oracle" | Start *OracleServiceXE* and the listener; type the four `set` lines again in the same window; check user, password and `localhost:1521/XEPDB1`. |
| Option B: login fails for every user | Accounts are missing: run `python create_users.py` (B3). |
| "Wrong password" | Passwords are case-sensitive (see 2.4). After 5 tries wait about 10 minutes. |
| Student cannot register | Registration opens only after the Registrar ends the semester (Round 3). The course must also be in the recommended list. |
| Pages look old after an update | Press **Ctrl + F5**. |
| Start from scratch (Option A) | Delete `demo.db`, then `python app.py` rebuilds the sample data and accounts. |

## 4.5 Honest limits
- **Tested:** 72 automated tests (`python -m pytest -q tests`), a crawl of about 200 pages for all three roles without a server error, and the whole cycle of Part 3 on the sample data.
- **Not tested:** the Oracle scripts and queries were never run on a real Oracle during development (none was available); that is why B4 exists.
- The live Course AI was tested only with a simulated reply; it needs your own `ANTHROPIC_API_KEY`.
- USSD works as a gateway + simulator; real phones need an operator.
- In the sample data, study habits and marks are almost unrelated (correlation 0.01–0.1), so **no model can predict marks well**; the Predict page says so.
- The command-window pictures in this guide are illustrations; the website pictures are real screenshots.

---

# Part 5 – Key terms explained

| Term | Meaning in this guide |
|---|---|
| **SAPEMS** | Student Academic Performance and Enrollment Management System – this website. |
| **Registrar** | The administrator account: sets rules, approves capacities, recommendations and requests, ends the semester. |
| **GPA (out of 20)** | Grade point average on a scale of 1 to 20, calculated from all courses learned, weighted by credits. Each course counts total mark ÷ 5 (a mark of 70/100 is 14/20). |
| **GPA class** | Fail 0–11.9 · Pass 12–13.9 · Good 14–16.9 · Very good 17–20. It decides how many courses the system recommends. |
| **Credit** | The weight of a course. A 4-credit course counts twice as much as a 2-credit course in the GPA and in the credit limit. |
| **Semester (2026S1)** | A study period: year + S1/S2. *Current* = marks being entered; *registration semester* = the next one (2026S2). |
| **Release / End semester** | The Registrar's action that makes final marks, pass/fail and recommendations visible to students and opens registration. |
| **Lock / Unlock** | After a lecturer submits, marks are locked; only the Registrar can unlock them (with a reason). |
| **Recommendation** | The list of courses the system proposes for a student next semester, from his GPA class and the courses he has done. |
| **Related course** | A course close to one the student did (same department, college or topic). |
| **Repeat course** | A failed course that must be taken again. |
| **Capacity** | Maximum number of students in a course. The system proposes it; the Registrar approves or modifies it. |
| **Request** | A message with a decision: a student's request for more courses, a lecturer's request (e.g. capacity), or a notebook-password reset request. |
| **Business rule** | A rule of the system (for example "students register only recommended courses"). The Registrar can switch most rules Active/Inactive in Settings; rules enforced by the database are fixed. |
| **Notebook** | A student's private documents, encrypted with a private notebook password that only the student knows. |
| **Encryption** | Scrambling data with a key made from the password, so nobody without the password can read it – not even the Registrar. |
| **Course AI** | A question box inside each course. With an API key it searches the internet; without it it uses the course notes and research links. |
| **At-risk** | Flag set automatically when attendance is under 75 % or progress under 60 %. |
| **USSD** | A way to use a service from any phone by dialling a code like `*29496#`, without internet or a smartphone. A **gateway** is the operator's server that forwards the dial to the website. |
| **Sample data** | The 10,000 test students stored in `demo.db`; fictional, not your Oracle data. |
| **Oracle Database XE** | The free edition of Oracle Database used for the project (version 21c). |
| **Schema** | The set of tables that belongs to one database user (here `DANIEL`). |
| **DSN / service name** | The address of the database: `localhost:1521/XEPDB1` = this computer, port 1521, service `XEPDB1`. |
| **Listener** | The Oracle program that accepts connections on port 1521. |
| **SQL Developer** | Oracle's free tool for running the `.sql` scripts. |
| **Constraint / trigger** | Rules stored inside the database: a *constraint* rejects wrong data (e.g. marks above their maximum), a *trigger* acts automatically (e.g. calculating the total, blocking a full course). |
| **Transaction** | A group of database changes saved together or not at all (used when the Registrar approves a request). |
| **Connection pool** | A set of ready database connections the website reuses; it tests them before use (this fixes error DPY-4011). |
| **Environment variable** | A named setting valid in one Command Prompt window, created with `set NAME=value`. |
| **localhost / 127.0.0.1 / port 5000** | The address of your own computer and the door number the website listens on. |
| **Flask / waitress** | The Python web framework SAPEMS is built with, and the server program that runs it. |
| **SQLite / `demo.db`** | A one-file database used for the sample data. |
| **Audit log (History)** | The list of every important action with who and when. |
| **CSRF** | An attack where another site tricks your browser into sending a form; every SAPEMS form carries a secret token against it. |
| **Password hash** | Passwords are stored only as a one-way scrambled value, never as readable text. |
| **API key** | A secret code that lets the website use an outside service (the AI, YouTube). Keep it private. |
| **ERD** | Entity-relationship diagram: the picture of the tables and their links (Registrar → *Database* page). |
| **DPY-4011 / ORA-…** | Error codes of the Oracle driver (DPY) and the Oracle database (ORA). DPY-4011 = "the database or network closed the connection". |

---

# Part 6 – References

1. Python Software Foundation. *Python 3 documentation* and downloads. https://www.python.org/
2. Pallets Projects. *Flask documentation* (web framework used by SAPEMS). https://flask.palletsprojects.com/
3. Oracle. *python-oracledb documentation* (connection pools, error codes DPY-xxxx). https://python-oracledb.readthedocs.io/
4. Oracle. *Oracle Database 21c documentation* (SQL language, constraints, triggers, transactions) and *Oracle Database Express Edition*. https://docs.oracle.com/en/database/oracle/oracle-database/21/
5. Oracle. *SQL Developer* (running `.sql` scripts). https://www.oracle.com/database/sqldeveloper/
6. Pylons Project. *Waitress WSGI server documentation*. https://docs.pylonsproject.org/projects/waitress/
7. SQLite Consortium. *SQLite documentation*. https://www.sqlite.org/docs.html
8. NumPy developers. *NumPy documentation* (least-squares fit used in Predict). https://numpy.org/doc/
9. ReportLab. *ReportLab PDF Toolkit documentation* (transcripts and slips). https://docs.reportlab.com/
10. OWASP Foundation. *Password Storage Cheat Sheet* and *Cross-Site Request Forgery Prevention Cheat Sheet*. https://cheatsheetseries.owasp.org/
11. 3GPP. *TS 22.090 – Unstructured Supplementary Service Data (USSD); Stage 1* (the USSD service). https://www.3gpp.org/
12. Africa's Talking. *USSD API documentation* (example of a USSD gateway; request fields `sessionId`, `phoneNumber`, `text`). https://developers.africastalking.com/
13. Registrar's rules (GPA scale 1–20, recommendation counts, capacity, public and private chat) – handwritten project specification *Sapems_final_website.pdf*, and the course INSY 8311 final-project brief, AUCA.

*The links are the official home pages of the documentation; open them to search the topic.*
