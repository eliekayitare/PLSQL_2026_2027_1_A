# What to push

| Item | Where | Status |
|---|---|---|
| Approved proposal, same branch as the project | `docs/proposal/` | Add your file |
| Oracle `.sql` files (tables, PL/SQL, data loading, cleaning) | `backend/database/` (+ `analysis/findings_queries.sql`) | Done |
| Website source (Option A) | `backend/`, `frontend/` | Done |
| Notebook | `analysis/marks_analysis.ipynb` | Done (re-run after `npm run dataset:load` to compare with Oracle) |
| README with screenshots | `README.md`, `docs/screenshots/` | README done, add the screenshots |
| Short PDF report | `docs/RAP_report.pdf` | Done |

Before pushing: make sure no `.env` file is staged (`git status`), and that the screenshots exist under the names in `docs/screenshots/README.md`.
