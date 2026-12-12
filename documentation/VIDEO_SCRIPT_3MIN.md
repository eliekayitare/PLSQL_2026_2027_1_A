# Script de la video (3 minutes) - HumanCare Africa

Preparation (avant d'enregistrer): Oracle demarre, `RUN_ALL.ps1` termine, application lancee (`python application/app.py`), 3 onglets prets:
SQL Developer (HCA_OWNER), navigateur http://localhost:5000, dossier `analytics/charts`. Navigateur en zoom 110 %.

| Temps | Ecran | Ce que vous dites / montrez |
|---|---|---|
| 0:00-0:20 | Page de login | "HumanCare Africa relie la sante et l'assistance sociale pour les populations deplacees, dans une base Oracle PL/SQL. Les donnees reelles viennent de l'UNHCR; les donnees operationnelles sont synthetiques." |
| 0:20-0:50 | SQL Developer: arbre des objets + ERD (`documentation/diagrams/erd.png`) | "27 tables avec cles, contraintes et index; 8 packages; 16 triggers. Les 8 regles sont dans la base, pas dans l'interface." Ouvrir `BUSINESS_RULES_MAP.md` 5 secondes. |
| 0:50-1:15 | SQL Developer: `SELECT rejection_reason, COUNT(*) FROM rejected_records GROUP BY rejection_reason;` puis `SELECT original_rows, accepted_rows, rejected_rows, production_rows FROM data_batches;` | "Nettoyage PL/SQL avec BULK COLLECT et FORALL: lignes originales, acceptees, rejetees avec raison (regle 8)." |
| 1:15-1:50 | Login `analyst1` -> dashboard | Montrer KPIs + graphiques UNHCR (top pays hotes, tendance Grands Lacs, categories). "Q1 et Q2 repondues a partir des vraies donnees." Ouvrir `analytics/forecasting/findings.md`: lire 1 constat. |
| 1:50-2:15 | `analytics/forecasting/forecast_summary.md` ou page Charts: graphique de prevision | "Moyenne mobile contre regression lineaire, backtest sans fuite d'information; la meilleure methode est ... (lire le resultat reel). Ce sont des estimations." |
| 2:15-2:40 | Logout, login `social1` -> Record distribution: quantite -5 (erreur), puis une valeur valide (OK), puis la meme chose (doublon bloque), puis exception avec raison (OK) | "Regles 4 et 5, triggers doublon et statut." |
| 2:40-2:55 | Login `medic1`: tenter de fermer un referral sans resultat (erreur regle 7); logout; `inactive1` (compte bloque) | "Regles 1, 2, 7. Un medecin ne modifie pas le social." |
| 2:55-3:00+ | Page Ask Your System (login `coord1` ou `analyst1`) | Cliquer 2 questions suggerees: "Which country has the largest recorded displaced population?" et "How many assistance requests are pending?". "Lecture seule: vues approuvees, SELECT uniquement, jamais d'invention de chiffres." |

Astuce montage: enregistrer chaque bloc separement (15-40 s), puis assembler. Si une partie depasse, couper l'ERD et le login inactif.
Ne montrez pas les mots de passe de la base (SYS/SYSTEM).

## Questions possibles du professeur (changement de regle en direct)
- Changer le seuil d'alerte: `UPDATE system_settings SET setting_value='5' WHERE setting_key='UNMET_THRESHOLD'; COMMIT;` puis ajouter une demande -> alerte.
- Changer la regle doublon (periode annuelle): voir `BUSINESS_RULES_MAP.md` (colonne period_code).
- Retirer un droit: `DELETE FROM role_permissions WHERE role_id=(SELECT role_id FROM roles WHERE role_code='SOCIAL_WORKER') AND permission_id=(SELECT permission_id FROM permissions WHERE permission_code='DUPLICATE_EXCEPTION'); COMMIT;`
