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

## Jour 2 — Build, versionnement et déploiement continu

### TP 2A — Construire et publier l'image

#### Dockerfile

L'image est construite en multi-stage :
- **Étape `build`** : installe les dépendances dans `/install` via `pip install --prefix`.
- **Image finale** : repart de `python:3.12-slim`, copie uniquement `/install`, le code applicatif et `wsgi.py`.
- Utilisateur non root (UID 10001), gunicorn sur le port 8000, `HEALTHCHECK` sur `/health`, `APP_VERSION` passé en `ARG` et recopié en `ENV`.

#### Comparaison des tailles d'images

![alt text](image-4.png)

| Image | Taille |
|---|---|
| `vincitasks:local` (python:3.12-slim, multi-stage) | 196 MB |
| `vincitasks:full` (python:3.12, sans slim) | 1.63 GB |

L'image slim est environ 8× plus légère grâce à l'absence des outils de compilation et des librairies système non nécessaires à l'exécution.

#### Publication sur GHCR

Le workflow `cd.yml` se déclenche sur chaque push dans `main` et sur les tags `v*.*.*`. Le job `image` construit l'image et la pousse sur `ghcr.io/valentinsdv/vincitasks` avec deux tags :
- `sha-<commit>` : identifie précisément le commit source.
- `1.0.0` : version sémantique lisible.

Le cache de build GHA (`cache-from/cache-to: type=gha`) évite de réinstaller les dépendances à chaque run.

![alt text](image-6.png)

#### Tag vs Digest

Un **tag** (`1.0.0`) est un pointeur mutable : il peut être réassigné à une autre image à tout moment. Un **digest** (`sha256:32dcbe130391e28dda40321e6ed4f7b48aa72aa819c07c5d7d94b5f6b097e5e7`) est une empreinte cryptographique immuable du contenu exact de l'image — déployer par digest garantit qu'on déploie toujours exactement la même image, même si le tag est modifié ou réécrasé.

![alt text](image-5.png)

### TP 2B — Déploiement continu

#### Environnements

| Environnement | Protection |
|---|---|
| `recette` | Aucune ; branches autorisées : `main` et `v*` |
| `production` | Approbation obligatoire (nesschtn, alissersdv) ; branches autorisées : `main` et `v*` |

#### Pipeline de déploiement

Trois jobs enchaînés dans `cd.yml` :
1. **`image`** : build et push de l'image, expose `version` et `digest` en outputs.
2. **`deploy-recette`** : tire l'image par digest, lance le conteneur, vérifie `/health` avec `smoke-test.sh`.
3. **`deploy-production`** : identique, mais nécessite une approbation manuelle (environnement `production`) et écrit un résumé dans `$GITHUB_STEP_SUMMARY`.

Le déploiement par digest (et non par tag) garantit l'immutabilité : on déploie exactement l'image construite dans le même pipeline.

![alt text](image-8.png)

#### Captures

![Attente approbation production](image-7.png)

![Pipeline CD succès complet](image-8.png)

### TP 2C — Release et retour arrière

#### Release v1.1.0

La version `v1.1.0` est un **incrément mineur** (MINOR) car le champ `priorite` est une nouvelle fonctionnalité ajoutée de façon rétrocompatible : l'API existante n'est pas modifiée et une valeur par défaut (`normale`) est fournie. Selon semver, MINOR = nouvelle fonctionnalité rétrocompatible.

![alt text](image-9.png)

#### Retour arrière

Le workflow `rollback.yml` se déclenche manuellement (`workflow_dispatch`) avec une entrée `version`. Il s'exécute dans l'environnement `production` (approbation requise), tire l'image par tag, la déploie et vérifie `/health`.

**Exercice d'incident (v1.1.0 → v1.0.0) :**

| Étape | Heure |
|---|---|
| Décision de rollback | 16h54 |
| Smoke test réussi | 16h55 |
| **Temps de restauration** | **1 minute** |

![alt text](image-7.png)

**Deux pistes pour réduire le temps de restauration :**
1. Pré-télécharger l'image précédente sur le runner (évite le `docker pull` au moment du rollback).
2. Supprimer l'approbation manuelle pour les rollbacks (ou prévoir un "break glass" sans review en cas d'incident critique).

## Jour 3 – Sécurité dans le pipeline (secrets, SAST, SCA)

## Jour 4 – DAST, non-régression, performance du pipeline
