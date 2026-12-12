# Revision Assistant Platform (RAP)

Course project for INSY 8311 (AUCA), by Mutangana Benoni. **Option A: website** on an Oracle database with PL/SQL.

Secondary school students revise short lessons, practise questions and get a mastery score for every topic. Weak topics are flagged, levels unlock as marks improve, and school reports are checked for missing, duplicate, inconsistent and out-of-range marks before they are used to recommend an S3 pathway or an S6 / L5 programme. Students, teachers and administrators see different screens.

## Screenshots

| | |
|---|---|
| ![Dashboard](docs/screenshots/02-dashboard.png) | ![Learn](docs/screenshots/03-learn-subjects.png) |
| ![Lesson](docs/screenshots/04-learn-lesson.png) | ![Practice](docs/screenshots/05-learn-practice.png) |
| ![Progress](docs/screenshots/06-progress-charts.png) | ![Reports](docs/screenshots/07-reports-integrity.png) |
| ![Guidance](docs/screenshots/08-guidance.png) | ![Admin](docs/screenshots/11-admin-criteria.png) |

More: `docs/screenshots/` (login, resources, admin users, SQL Developer cleaning log).

## What is where

| Folder or file | Content |
|---|---|
| `docs/proposal/` | Approved proposal |
| `backend/database/` | All Oracle SQL: tables (`01`, `09`, `14`, `18`, `27`), PL/SQL packages (`pkg_*`), functions, triggers, seed data and the dataset cleaning (`27_dataset.sql`) |
| `backend/` | Node.js + Express + Socket.IO server that calls the PL/SQL packages |
| `frontend/` | React + TypeScript + Vite website |
| `data/` | Simulated marks dataset and its generator |
| `analysis/` | Notebook (`marks_analysis.ipynb`), SQL for the findings, figures, results |
| `docs/RAP_report.pdf` | Short report: problem, design, cleaning, results, three findings, prediction |

## PL/SQL in this project

* Functions: `fn_mastery_score` (weighted mastery of a topic), `fn_std_subject` (standardises subject names).
* Packages with cursors, named exceptions and error codes: `pkg_learning`, `pkg_reports`, `pkg_guidance`, `pkg_progress`, `pkg_users`, `pkg_quizzes`, `pkg_study_groups`, `pkg_resources`, `pkg_analytics`, `pkg_admin`, `pkg_dataset`.
* Triggers (11): audit of role, status, report and criteria changes; locking of approved marks; guarding of level changes; validation of questions and subjects.
* Roles: student, teacher, manager, admin; every administrator procedure checks the role in the database.

## Run it

Needs Node.js 18+, Oracle Database (tested with Oracle AI Database 26ai Free, service `FREEPDB1`) and, for the AI chat only, [Ollama](https://ollama.com) with `ollama pull mistral`.

1. Create the database user once as SYSTEM (`backend/database/00_create_user.sql`).
2. Backend:
   ```
   cd backend
   copy .env.example .env        (then fill in your own Oracle password and secrets)
   npm install
   npm run db:reset              (creates every table and package, loads the sample data)
   npm run admin:create -- you@example.com "YourPassword1" First Last
   npm run dev
   ```
3. Frontend (second window):
   ```
   cd frontend
   npm install
   npm run dev                   (opens http://localhost:3000)
   ```

To add new SQL files later without wiping users: `npm run db:add -- 26 27`.

Never commit `.env` files. Only the `.env.example` files belong in the repository.

## Analysis (data loading, cleaning, findings, prediction)

The marks used for analysis are **simulated** (real student marks cannot be shared). The generator adds blank marks, impossible values, repeated lines, marks out of 50 and inconsistent subject names.

```
python data/generate_dataset.py     # writes data/raw_marks_simulated.csv
cd backend
npm run dataset:load                # loads into Oracle, runs pkg_dataset.clean_all, exports CSV to analysis/exports
```

Then open `analysis/marks_analysis.ipynb` (it also runs without the Oracle export), and run `analysis/findings_queries.sql` in SQL Developer for the same findings in SQL.

| Cleaning result | Lines |
|---|---|
| Raw | 7,407 |
| Rejected: missing mark | 328 |
| Rejected: out of range | 121 |
| Earlier duplicate replaced | 200 |
| Clean | 6,758 |

These counts come from running `pkg_dataset.clean_all` in Oracle on the full file, and they match the pandas version in the notebook exactly.

Three findings on the simulated data: Physics and Mathematics have the lowest averages (53.2% and 53.9%); weekly study hours correlate with the Term 3 average (r = 0.60); students who study at least 6.1 hours a week gained 2.9 points from Term 1 to Term 3 against 0.3 for the others. A linear regression predicts the Term 3 average with a mean absolute error of 2.15 points on unseen students. These describe the simulated data, not real students; see the report for the limits.

## Known limits

* The S3 pathway and S6 / L5 programme requirements are placeholders until an administrator enters the official criteria (Admin > Entry criteria).
* Scanned (image-only) report PDFs are not read; typed marks work for those.
* The AI chat needs Ollama running on the same computer.
* Older markdown files in the project root (`IMPROVEMENTS.md`, `QUICK_START.md`, deployment notes) come from an earlier MongoDB version of the project.
