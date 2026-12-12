# Nouveau site web HumanCare Africa - ce qui a changé

**Aucun objet Oracle n'a été modifié.** Tables, procédures, fonctions, triggers, vues, packages et comptes
(`HCA_OWNER`, `HCA_APP`, `HCA_ASK_RO`) restent exactement les mêmes. Rien à relancer dans SQL Developer.

## Lancer (comme avant)
```
cd C:\Users\HP\Desktop\HumanCare_Africa
.venv\Scripts\Activate.ps1
$env:HCA_DSN="localhost:1521/FREEPDB1"      # le même que d'habitude
$env:HCA_APP_PASSWORD="ChangeMe_App_2026"; $env:HCA_ASK_PASSWORD="ChangeMe_Ask_2026"
python application/app.py                    # http://localhost:5000
```
Ou `.\RUN_ALL.ps1 -SkipDownload` comme avant. Pas de nouvelle dépendance Python.

## Fichiers modifiés
- `application/templates/*.html` : nouvelle interface (connexion, tableau de bord, Grands Lacs, tables, formulaires, IA, graphiques).
- `application/static/` (nouveau) : `css/hca.css`, `js/hca.js`, Chart.js et polices en local -> le site marche **sans internet**.
- `application/app.py` : ajouts seulement (même connexion, mêmes packages, mêmes vues) :
  - `/api/ask` : l'assistant IA répond sans recharger la page (même compte `hca_ask_ro`, même moteur `ask_engine`).
  - `/charts` lit aussi `analytics/forecasting/*.csv` et `findings.md` (fichiers, pas la base) pour l'explorateur de prévisions.
  - pages d'erreur 403 / 404 propres ; `/login` renvoie au tableau de bord si déjà connecté.
- `application/dashboard.py` : seulement les couleurs de la palette (`PAL`).

## Nouveautés visibles
Connexion professionnelle (afficher/masquer le mot de passe, alerte Verr. Maj, se souvenir de l'identifiant),
mode clair/sombre, chiffres animés, carte à bulles des Grands Lacs avec bouton Lecture (années animées),
tendance empilée par catégorie, graphiques agrandissables et téléchargeables (PNG), tables avec recherche/tri/pagination/export CSV,
formulaires avec suggestions de valeurs, assistant IA en mode chat (graphique + table + SQL + CSV), explorateur de prévisions par pays.
