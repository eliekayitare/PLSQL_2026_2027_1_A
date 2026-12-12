# DEMARRAGE RAPIDE - HumanCare Africa (Windows + Oracle Free + SQL Developer)

Tout est deja pret. Il suffit de suivre 5 etapes, dans l'ordre. **Chaque etape a un controle.**

## Etape 1 - Comptes (SQL Developer, connexion SYSTEM sur FREEPDB1)
1. SQL Developer -> **File > Open** -> `database\ONE_CLICK\HCA_0_ACCOUNTS_run_as_SYSTEM.sql`
2. En haut a droite choisissez la connexion **SYSTEM**, puis **F5** (Run Script).
3. Controle: `SELECT username FROM dba_users WHERE username LIKE 'HCA%';` -> 3 lignes.
(Si vous aviez deja lance l'ancien script, l'erreur "user already exists" est normale.)

## Etape 2 - Construire toute la base (copier-coller ou F5)
1. Creez la connexion **HCA_OWNER**: user `hca_owner`, mot de passe `ChangeMe_Owner_2026`, host `localhost`, port `1521`, **Service name `FREEPDB1`**.
2. **File > Open** -> `database\ONE_CLICK\HCA_2_FULL_SETUP.sql` (ou copiez tout son contenu dans une feuille de calcul).
3. Connexion **HCA_OWNER** -> **F5**. Duree: 1 a 2 minutes.
4. **Controle** (fin du script): les deux requetes "COMPILE CHECK" ne renvoient **aucune ligne**; le compteur indique 27 tables et 16 triggers.
   - Si des lignes apparaissent, copiez-les-moi (colonnes NAME, TYPE, LINE, TEXT): je corrige.
   - Pour recommencer a zero: ouvrez `HCA_1_RESET_run_as_HCA_OWNER.sql`, F5, puis relancez HCA_2.

## Etape 3 - Donnees reelles + analyses + site (une commande, PowerShell)
PowerShell **normal** (pas Git Bash), dans le dossier du projet, environnement virtuel actif:
```
cd C:\Users\HP\Desktop\HumanCare_Africa
.venv\Scripts\Activate.ps1
.\RUN_ALL.ps1 -OwnerPw "ChangeMe_Owner_2026"
```
Si PowerShell refuse le script: `Set-ExecutionPolicy -Scope Process Bypass` puis relancez.
Ce que fait la commande: telecharge les vraies donnees UNHCR (internet requis, depuis 1990) -> les charge dans Oracle -> nettoyage PL/SQL (BULK COLLECT + FORALL) -> genere les donnees operationnelles **synthetiques** -> graphiques + 3 constats + previsions -> rapport PDF -> **lance le site** sur http://localhost:5000.
Duree: 10 a 25 minutes selon la connexion. Si le telechargement echoue: telechargez `population.csv` sur https://www.unhcr.org/refugee-statistics/download/ puis
`python data_processing/run_pipeline.py --manual-csv "C:\chemin\population.csv"` et relancez `.\RUN_ALL.ps1 -SkipDownload`.

## Etape 4 - Tests de la base (SQL Developer, HCA_OWNER)
Ouvrez `testing\plsql_tests.sql` -> **F5**. Chaque ligne affiche PASS ou FAIL (resultat reel). Copiez-moi les FAIL.

## Etape 5 - Utiliser le site (pour la video)
http://localhost:5000 - mot de passe de tous: `ChangeMe#2026`
`admin1`, `org1`, `medic1`, `social1`, `coord1`, `analyst1`, `inactive1` (compte bloque). Scenario minute par minute: `documentation\VIDEO_SCRIPT_3MIN.md`.

## Problemes frequents
| Message | Solution |
|---|---|
| ORA-12541 no listener | Services Windows: demarrer `OracleOraDB23Home1TNSListener` |
| ORA-01017 | mauvais mot de passe |
| ORA-12514 | service name: `FREEPDB1` |
| `python` introuvable | utiliser le terminal PowerShell de VS Code avec `(.venv)` |
| "Address already in use" | `$env:PORT="5001"` puis relancer, ouvrir le port 5001 |
