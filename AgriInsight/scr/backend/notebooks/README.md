# Yield model notebooks

Run these in VS Code, in order. Each one starts with what it does and what to check before running it.

| Notebook | What it does |
|---|---|
| `01_load_and_explore.ipynb` | Loads the training data from Oracle and looks at crops, yields, missing values and households |
| `02_prepare.ipynb` | Final inputs, types, the household split and the 5 folds |
| `03_baseline_and_ridge.ipynb` | The yardsticks: a lookup baseline and a linear model, scored on 5 folds |
| `04_gradient_boosting.ipynb` | The main model: tuning, comparison, important inputs, fertilizer effect by crop |
| `05_ranges_and_test.ipynb` | Low and high predictions (80% range), then the one-time score on the locked test set |
| `06_save_and_register.ipynb` | Retrain on all rows, save the model file and model card, register and activate the version in Oracle |

## Setup (once)

1. In SQL Developer, as **AGRI**, run `database/12_ml_training_view.sql`.
2. In the backend folder, with the `.venv` active:
   ```
   pip install -r notebooks/requirements-ml.txt
   ```
3. Open `notebooks/01_load_and_explore.ipynb` in VS Code, click **Select Kernel** and choose the `.venv` Python.

The notebooks read `backend/.env`, the same settings as the API. They log in as AGRI_APP and act for
the application user in `ML_ACTOR` (default `admin`), who must be an Administrator, because the
training data is only open to that role.

`agri_ml.py` holds the code that every notebook shares (connection, cache, rule 17 check).
`data/` keeps the training data and the prepared train and test sets; `models/` will hold the trained models.
