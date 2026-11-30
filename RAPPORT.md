# Rapport de TP – CI/CD M1

Nom(s) : OMPHALIUS Valentin
Dépôt :

## Jour 1 – Contrôle des changements et premier pipeline

### TP 1A – Contrôle des changements

- **Fonctionnalité ajoutée** : champ `priority` (`basse`, `normale`, `haute`, défaut `normale`) sur les tâches, avec validation (400 si la valeur est invalide) et 2 tests (`test_priorite_par_defaut`, `test_priorite_invalide`).
- **Conventions** : commits au format Conventional Commits, travail sur des branches de fonctionnalité, jamais sur `main`.
- **Gouvernance** : fichier `CODEOWNERS` et template de PR (`.github/pull_request_template.md`) avec les sections Pourquoi / Quoi / Comment tester / Impact sécurité.

### TP 1B – Premier pipeline

- Workflow `.github/workflows/ci.yml` déclenché sur `push` vers `main` et sur `pull_request` vers `main`.
- Il installe les dépendances, lance `ruff check .` puis `pytest`.

### Règles de protection choisies et justification

- **Restrict deletions** : empêche la suppression accidentelle de la branche `main`.
- **Block force pushes** : interdit l'écrasement de l'historique Git, ce qui garantit la traçabilité des commits.
- **Require a pull request before merging** (1 approbation requise) : toute modification passe par une PR relue, donc pas de code non relu sur `main`.
- **Dismiss stale pull request approvals when new commits are pushed** : une approbation devient invalide si le code change après la revue, ce qui force une nouvelle validation.
- **Require conversation resolution before merging** : tous les commentaires de revue doivent être traités avant la fusion.
- **Require status checks to pass** : `Lint (ruff)`, `Test (Python 3.11)` et `Test (Python 3.12)` doivent être verts avant tout merge, donc le pipeline est obligatoire et non contournable.
- **Require branches to be up to date before merging** : la branche est testée avec le dernier état de `main`, ce qui évite qu'un merge « vert » casse `main` après coup.
- **CODEOWNERS** : `.github/workflows/` est placé sous la responsabilité du propriétaire, car modifier le pipeline revient à modifier les règles de sécurité de la CI.

### Preuve du refus de push direct

![alt text](image-1.png)

### Preuve du blocage d'une PR avec test cassé

![alt text](image-2.png)

![alt text](image-3.png)

Une PR dont un test est volontairement cassé (branche `test/ci-bloquante`) ne peut pas être fusionnée : les checks `Test (Python 3.11)` et `Test (Python 3.12)` sont rouges et le bouton Merge est grisé.

### Pipeline CI (GitHub Actions)

- Job `lint` (ruff), puis job `test` qui en dépend (`needs: lint`), avec une matrice Python 3.11 / 3.12.
- Rapport JUnit archivé en artefact (`if: always()`, donc conservé même en cas d'échec).
- `concurrency` : une exécution en cours est annulée quand un nouveau commit est poussé sur la même branche.
- Badge CI en haut du `README.md`.

### Durée du pipeline avant / après cache

Durée de l'étape `pip install -r requirements-dev.txt` :

| Passage | Durée |
|---|---|
| Sans cache | 3 s |
| Premier passage avec cache (cache créé) | 4 s |
| Second passage avec cache (cache trouvé) | 2 s |

Analyse : le premier passage avec cache n'apporte aucun gain, puisqu'il installe les paquets puis crée le cache. Le second passage gagne environ 1 s. Le gain est faible car les dépendances (Flask, pytest, ruff) sont légères, et un écart de 1 à 2 s reste proche de la variabilité des runners GitHub. Le cache devient réellement rentable sur des projets avec des dépendances lourdes (numpy, pandas, etc.).

### Boucle de rétroaction (étape 9)

Entre le push d'une modification et le résultat du pipeline, il s'écoule environ 2 minutes. Ce délai court permet de corriger vite et de garder le contexte en tête. Plus la boucle est courte, plus l'équipe avance vite et moins les erreurs s'accumulent.

### Difficultés rencontrées

- **Syntaxe SQL dans `db.py`** : parenthèse fermée trop tôt et virgule mal placée dans le `CREATE TABLE`.
- **`db.execute` mal appelé** : une virgule entre deux chaînes les transformait en deux arguments au lieu d'une seule requête.
- **`VALUES (?)` dans `routes.py`** : un seul `?` pour deux colonnes, corrigé en `VALUES (?, ?)`.
- **Revue de PR** : le collaborateur devait d'abord accepter l'invitation GitHub pour pouvoir approuver.
- **YAML de `ci.yml`** : erreurs d'indentation (tabulations), corrigées avec une indentation stricte de 2 espaces.
- **Ruff** : E501 (ligne trop longue, corrigée à la main) et W291/W292 (espaces et fin de fichier, corrigés avec `ruff check --fix`).
- **Conflit de merge sur `ci.yml`** : résolu en gardant la version correcte de la branche `ci/premier-pipeline`.

## Jour 2 – Build, versionnement et déploiement continu

## Jour 3 – Sécurité dans le pipeline (secrets, SAST, SCA)

## Jour 4 – DAST, non-régression, performance du pipeline
