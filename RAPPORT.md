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

### Étape 1 – Inventaire des secrets

#### gitleaks

| Fichier et ligne | Règle gitleaks | Vrai secret ou faux positif ? | Justification |
|---|---|---|---|
| `app/config.py:10` | `generic-api-key` | Vrai secret | `STORAGE_SECRET_ACCESS_KEY` contient une clé d'accès stockage avec une entropie élevée (5.13), committée le 2026-11-30. Valeur en clair dans le code source et présente dans l'historique Git (commit `100be43`). |

#### bandit

| Fichier et ligne | Règle bandit | Sévérité | Vrai problème ou faux positif ? | Justification |
|---|---|---|---|---|
| `app/config.py:8` | B105 hardcoded_password_string | Low | Vrai problème | `SECRET_KEY = "vinci-super-secret-key-2026"` — clé Flask en clair dans le code source |
| `app/config.py:10` | B105 hardcoded_password_string | Low | Vrai problème | `STORAGE_SECRET_ACCESS_KEY` en clair — même secret détecté par gitleaks |
| `wsgi.py:6` | B104 hardcoded_bind_all_interfaces | Medium | Faux positif partiel | `host="0.0.0.0"` est volontaire dans un conteneur Docker, mais `debug=True` est dangereux en production |
| `app/routes.py:67` | B608 hardcoded_sql_expressions | Medium | Vrai problème | Concaténation de chaîne dans une requête SQL — injection SQL possible via le paramètre `q` |
| `app/routes.py:75` | B506 yaml_load | Medium | Vrai problème | `yaml.load()` avec `Loader=yaml.Loader` permet l'instanciation d'objets arbitraires — utiliser `yaml.safe_load()` |

#### Les deux outils trouvent-ils les mêmes choses ?

Non, leurs périmètres sont complémentaires. gitleaks détecte les secrets par **entropie et expressions régulières sur l'historique Git complet** : il remonterait un secret supprimé du fichier actuel mais présent dans un ancien commit. bandit analyse **le code Python statiquement via l'AST** : il détecte les secrets en dur (B105) mais aussi des vulnérabilités sans rapport avec les secrets (injection SQL B608, yaml non sécurisé B506, binding réseau B104). Sur les secrets, les deux se recoupent sur `STORAGE_SECRET_ACCESS_KEY`, mais bandit trouve en plus `SECRET_KEY` que gitleaks n'a pas remonté (entropie trop faible pour la regex `generic-api-key`).

---

### Étape 2 – Procédure de remédiation

**Que faire en premier ?**
Révoquer immédiatement les secrets exposés — avant toute autre action :
- Régénérer la `SECRET_KEY` Flask
- Invalider et remplacer `STORAGE_ACCESS_KEY_ID` / `STORAGE_SECRET_ACCESS_KEY`
  auprès du fournisseur de stockage.
Le délai maximal selon la PSSI (R1) est de 24 heures.

**Dans quel ordre ?**
1. Révoquer les clés compromises (fournisseur de stockage + framework)
2. Générer de nouvelles valeurs et les stocker dans le gestionnaire de secrets (GitHub Secrets)
3. Mettre à jour le code : remplacer les valeurs en dur par `os.environ.get()`
4. Pousser le correctif sur une branche, ouvrir une PR, la faire relire et fusionner
5. Vérifier que le pipeline CI/CD passe avec les nouvelles variables d'environnement
6. Ajouter les empreintes des secrets révoqués dans `.gitleaksignore`

**Qui prévenir ?**
- Le RSSI (obligation PSSI R1 — signalement sous 24 h)
- Le responsable du fournisseur de stockage pour l'invalidation des clés
- L'équipe de développement pour bloquer tout déploiement jusqu'au correctif

**Comment vérifier l'absence d'usage frauduleux ?**
Consulter les journaux d'accès du fournisseur de stockage sur la période d'exposition
(depuis le commit du 2026-11-30) : vérifier l'absence de requêtes inhabituelles
(IP inconnues, volumes anormaux, heures atypiques) et activer les alertes de détection
d'anomalies si disponibles.

**Faut-il réécrire l'historique Git ?**
La réécriture (via `git filter-repo` ou BFG Repo Cleaner) supprime les commits
contenant les secrets, ce qui empêche leur

contenant les secrets, ce qui empêche leur lecture directe dans l'historique.

*Avantages* : réduit la surface d'exposition si le dépôt devient public ; satisfait
formellement R1.

*Risques* : opération destructive — elle réécrit tous les SHA suivants, force un
`push --force` sur toutes les branches, casse les PR et forks ouverts, et oblige
chaque collaborateur à re-cloner le dépôt.

*Ce que ça ne résout pas* : si les secrets ont déjà été lus (attaquant, fork, mirror,
logs GitHub), la réécriture n'a aucun effet rétroactif. **La révocation des clés
reste l'action prioritaire et suffisante** ; la réécriture est un complément optionnel,
à décider avec le RSSI selon la sensibilité des données.

---

### Étape 3 – Externalisation des secrets

Les trois valeurs en dur dans `app/config.py` ont été remplacées par `os.environ.get()` :

- `SECRET_KEY`
- `STORAGE_ACCESS_KEY_ID`
- `STORAGE_SECRET_ACCESS_KEY`

Le secret `SECRET_KEY` est désormais stocké dans GitHub Secrets (environnement `production`)
et injecté dans le conteneur via `-e SECRET_KEY` dans `scripts/deploy.sh`.

Les tests CI passent avec les nouvelles variables d'environnement.

---

### Étape 4 – gitleaks en CI et en pre-commit

Un workflow `.github/workflows/security.yml` a été créé avec deux jobs :
- `secrets` : scan gitleaks sur tout l'historique Git à chaque push/PR
- `bandit` : analyse statique SAST, rapport uploadé en artifact (rétention 90 jours)

Le fichier `.gitleaksignore` liste l'empreinte du secret révoqué :
```
100be4349385341c9c9ca27015124e6bc78bdbdb:app/config.py:generic-api-key:10  # Révoqué le 2026-12-02
```

**Pourquoi le job gitleaks échoue-t-il même après suppression des secrets ?**
Parce que gitleaks scanne **tout l'historique Git**, pas seulement le code actuel.
Le secret `STORAGE_SECRET_ACCESS_KEY` a été committé le 2026-11-30 (commit `100be43`)
et reste présent dans l'historique même après sa suppression du fichier actuel.
Le `.gitleaksignore` permet de déclarer ces empreintes comme révoquées et connues,
pour que le job passe sans ignorer les futurs secrets.

Le hook pre-commit a été installé via `.pre-commit-config.yaml`. Test de blocage :
un commit contenant `GITHUB_TOKEN = "ghp_A1b2C3d4E5f6G7h8I9j0K1l2M3n4O5p6Q7r8"`
a été **refusé** par gitleaks (règle `github-pat`, exit code 1).

![blocage](image-10.png)

---

### Étape 5 – Durcissement des workflows

Les trois workflows (`ci.yml`, `cd.yml`, `security.yml`) ont été durcis :

- `permissions: {}` au niveau workflow — aucun droit par défaut
- Droits minimaux déclarés job par job (`contents: read`, `packages: write`, etc.)
- `persist-credentials: false` sur tous les `actions/checkout` dont le job n'a pas besoin de pousser
- Actions épinglées par tag de version (`@v4`, `@v5`, etc.)
- Aucun `run:` n'utilise directement `${{ github.event... }}`

---

### Étape 6 – Dependabot

Le fichier `.github/dependabot.yml` a été créé pour trois écosystèmes (fréquence hebdomadaire) :
- `pip` — dépendances Python
- `github-actions` — actions des workflows
- `docker` — image de base du Dockerfile

Dependabot a immédiatement ouvert 11 PR de mise à jour :
- Python : Flask, Werkzeug, PyYAML, gunicorn, ruff
- GitHub Actions : setup-python, build-push-action, login-action, gitleaks-action, metadata-action
- Docker : python 3.12-slim → 3.15-slim

![PR Dependabot](image-11.png)

Ces PR n'ont pas été fusionnées — elles seront traitées après validation en recette.

---

## Étape 7 — Compléter security.yml

![PR #38 - checks échoués](image-12.png)

Le workflow `security.yml` a été complété avec 5 jobs parallèles déclenchés sur :
- `push` sur `main`
- `pull_request` vers `main`
- `schedule` hebdomadaire (`cron: "0 6 * * 1"`)
- `workflow_dispatch`

| Job | Outil | Configuration | Bloquant |
|---|---|---|---|
| `secrets` | gitleaks-action@v2 | `fetch-depth: 0`, `.gitleaksignore` actif | ✅ |
| `sast` | Semgrep (conteneur `semgrep/semgrep`) | `--config p/python --config p/owasp-top-ten --sarif`, upload SARIF vers Code scanning | ❌ (rapport) |
| `bandit` | Bandit | `bandit -r app wsgi.py --severity-level medium`, rapport JSON archivé 90 jours | ✅ |
| `sca` | pip-audit + Trivy (fs) | `pip-audit -r requirements.txt` ; Trivy `scan-type: fs`, `severity: HIGH,CRITICAL`, `ignore-unfixed: true`, `exit-code: "1"` | ✅ |
| `image` | Trivy (image) + SBOM CycloneDX | `docker build`, scan image mêmes seuils, puis SBOM `format: cyclonedx` archivé 90 jours | ✅ |

**Durcissement appliqué :**
- `permissions: {}` au niveau workflow, droits minimaux job par job
- `persist-credentials: false` sur tous les `actions/checkout`
- Trivy épinglé à `aquasecurity/trivy-action@v0.36.0`

---

## Étape 8 — Rendre les contrôles obligatoires

### Branch protection ruleset `main-protection`

![Ruleset - main protection](image-13.png)

La ruleset `main-protection` a été créée sur GitHub (`Settings › Rules › Rulesets`) et cible la branche `main`. Elle impose les vérifications suivantes avant tout merge :

| Check requis | Workflow | Bloquant |
|---|---|---|
| `Secrets (gitleaks)` | `security.yml` | ✅ |
| `SAST (bandit)` | `security.yml` | ✅ |
| `SCA (pip-audit + Trivy)` | `security.yml` | ✅ |
| `Image (Trivy + SBOM)` | `security.yml` | ✅ |
| `Lint (ruff)` | `ci.yml` | ✅ |
| `Test (Python 3.11)` | `ci.yml` | ✅ |
| `Test (Python 3.12)` | `ci.yml` | ✅ |

Autres règles actives : **Require a pull request before merging** (1 approbation requise), **Block force pushes**, **Restrict deletions**.

### Vulnérabilités détectées — PR #38 (`feat/securite-jour3`)

Le workflow lancé sur le code actuel échoue comme attendu. Tableau des problèmes détectés :

| Outil | Règle / CVE | Fichier / Composant | Sévérité | Bloquant |
|---|---|---|---|---|
| bandit | B104 — Binding to all interfaces | `app/` | MEDIUM | ✅ |
| bandit | B105 — Hardcoded password string (×2) | `app/` | MEDIUM | ✅ |
| bandit | B608 — SQL injection via string formatting | `app/` | MEDIUM | ✅ |
| bandit | B506 — Use of unsafe YAML load | `app/` | MEDIUM | ✅ |
| pip-audit | CVE-2024-49767 | `werkzeug 3.0.3` | HIGH | ✅ |
| pip-audit | CVE-2024-34069 | `werkzeug 3.0.3` | HIGH | ✅ |
| pip-audit | CVE-2024-47081 | `requests 2.31.0` | MEDIUM | ✅ |
| Trivy (image) | CVE-2026-124851 | `libzstd1` | HIGH | ✅ |
| Semgrep | 14 alertes (OWASP Top 10 / python) | — | LOW–MEDIUM | ❌ (non-bloquant) |

**Conclusion :** le pipeline bloque le merge de PR #38 — SAST (bandit), SCA et Image échouent. Les règles PSSI R3, R4, R5, R6 sont couvertes automatiquement.

---

## Étape 9 — TDD : tests de non-régression sécurité

Trois tests ont été écrits dans `tests/test_security.py` pour couvrir les vulnérabilités corrigées, selon le cycle TDD (rouge → vert).

### Cycle TDD

**1. Phase rouge — tests écrits avant correction (échec attendu) :**

![Tests échoués](image-15.png)

Les 3 tests échouent sur le code vulnérable :
- `test_search_no_sql_injection` : la requête SQL par concaténation renvoie des résultats avec une injection `' OR '1'='1`
- `test_import_yaml_safe` : `yaml.load()` avec `Loader=yaml.Loader` exécute le payload malveillant sans erreur
- `test_no_debug_mode` : l'application tourne en mode debug

**2. Corrections appliquées :**

| Vuln | Fichier | Correction |
|------|---------|-----------|
| B608 — injection SQL | `app/routes.py` | Requête paramétrée avec `?` |
| B506 — YAML unsafe | `app/routes.py` | `yaml.safe_load()` à la place de `yaml.load()` |
| B104 — debug/bind | `wsgi.py` | Suppression de `host="0.0.0.0"` et `debug=True` |

**3. Phase verte — tests au vert après correction :**

![Tests corrigés](image-16.png)

```
3 passed in 0.15s
```

---

## Étape 10 — Mise à jour des dépendances (pip-audit)

Après analyse avec `pip-audit`, les dépendances suivantes ont été mises à jour pour corriger les CVE détectées :

| Package | Ancienne version | Nouvelle version |
|---------|-----------------|-----------------|
| Flask | 3.1.1 | 3.1.3 |
| Werkzeug | 3.1.3 | 3.1.9 |
| Jinja2 | 3.1.4 | 3.1.6 |
| requests | 2.32.3 | 2.33.0 |
| gunicorn | 21.2.0 | 22.0.0 |
| PyYAML | 6.0.1 | 6.0.2 |

**Résultat final :** `No known vulnerabilities found`

![pip audit clean](image-17.png)

---

## Étape 11 — Fichier .trivyignore (PSSI R8)

Le fichier `.trivyignore` a été créé à la racine du dépôt pour documenter une dérogation fictive selon la règle PSSI R8 :

```
# .trivyignore
# Exception fictive — format PSSI R8
# Validé par : RSSI VinciTasks
# Date d'expiration : 2027-01-01 (30 jours max)
# Justification : CVE-2026-124851 affecte libzstd1 dans l'image de base.
#   Aucun correctif disponible pour l'image de base utilisée (python:3.12-slim).
#   Impact limité : le service ne traite pas de flux zstd non fiables.
#   Dérogation accordée en attente de mise à jour de l'image de base.
CVE-2026-124851
```

---

## Étape 12 — Matrice de conformité PSSI

| Règle | Intitulé | Contrôle automatisé | Où dans le pipeline | Preuve produite | Limite ou risque résiduel |
|-------|----------|--------------------|--------------------|-----------------|--------------------------|
| R1 | Gestion des secrets | Oui | Job `sast` — Bandit détecte les secrets codés en dur | Rapport Bandit (SARIF) | Les secrets dans les variables d'environnement ne sont pas analysés |
| R2 | Contrôle d'accès au dépôt | Oui | Branch protection ruleset — push direct sur `main` bloqué, PR obligatoire | Ruleset `main-protection` actif sur GitHub | Les droits des collaborateurs externes ne sont pas audités automatiquement |
| R3 | Analyse statique du code (SAST) | Oui | Job `sast` — Bandit (Python) sur chaque PR | Rapport SARIF uploadé dans GitHub Security | Couverture limitée à Python ; pas d'analyse des fichiers de config YAML/JSON |
| R4 | Analyse des dépendances (SCA) | Oui | Job `sca` — pip-audit + Trivy sur `requirements.txt` | Rapport pip-audit et rapport Trivy (SBOM JSON) | Les dépendances transitives non listées dans `requirements.txt` ne sont pas couvertes |
| R5 | Tests de non-régression sécurité | Oui | Job `test` — pytest `tests/test_security.py` | Sortie pytest (3 passed) | Couverture limitée aux 3 vulnérabilités corrigées ; pas de fuzzing |
| R6 | Scan de l'image Docker | Oui | Job `image` — Trivy sur l'image buildée | Rapport Trivy JSON + SBOM | Les vulnérabilités sans correctif disponible dans l'image de base restent présentes |
| R7 | Génération du SBOM | Oui | Job `image` — Trivy génère un SBOM au format JSON | Artefact SBOM publié dans GitHub Actions | Le SBOM n'est pas signé (pas de Cosign configuré) |
| R8 | Gestion des exceptions (dérogations) | Oui | Fichier `.trivyignore` versionné avec justification et date d'expiration | Fichier `.trivyignore` dans le dépôt | La révision des dérogations n'est pas automatisée ; risque d'oubli à l'expiration |
| R9 | Traçabilité des modifications | Oui | Historique Git + logs GitHub Actions sur chaque PR | Commits signés, PR avec checks obligatoires | Pas de signature GPG des commits configurée |
| R10 | Mise à jour des dépendances | Partiel | pip-audit détecte les CVE connues ; mise à jour manuelle | Sortie pip-audit "No known vulnerabilities found" | Pas de Dependabot ou de mise à jour automatique configurée |


## Jour 4 – DAST, non-régression, performance du pipeline

Voir de repository d'Abdallah LISSER : https://github.com/alissersdv/vincitasks/