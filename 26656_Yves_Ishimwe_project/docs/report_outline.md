# Report outline (export to PDF when finished)

1. **Problem** - paste your problem statement with the Rwanda Mental Health Survey figures and source.
2. **Users and roles** - citizen, counsellor, admin: what each can do.
3. **Data** - DASS-42, link, 39,775 rows x 172 columns. Limitation: no Rwanda rows in the dataset (Rwanda comes from chatbot users); most rows are from Malaysia and the US.
4. **Design** - ERD (`docs/erd.mmd`, render at mermaid.live), table list, constraints.
5. **Data cleaning** - paste `SELECT * FROM v_load_report`. Explain each decision: answers 1-4 stored as 0-3, country NONE -> UNKNOWN, gender/education 0 -> NULL, age outside 10-100 rejected (7 rows over 100), answering under 60 s or over 3 h rejected, rejected rows kept with reasons.
6. **Business rules, roles, triggers** - list from `chatbot_pkg`, `staff_pkg`, `06_triggers.sql`, `13_prediction.sql`.
7. **Results** - charts from `docs/screenshots/` for the 5 questions.
8. **Three findings** - printed by the last cell of `analysis.ipynb`.
9. **Prediction** - the two methods, the metrics table, why linear regression was kept, how the trigger uses it.
10. **Ask your system** - how the AI is limited to read-only views.
11. **Interface** - screenshots of the chatbot, results page and staff pages.
