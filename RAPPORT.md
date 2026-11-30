# Rapport de TP – CI/CD M1

Nom(s) :
Dépôt :

## Jour 1 – Contrôle des changements et premier pipeline
- Règles de protection choisies et justification :
 **Restrict deletions** : empêche la suppression accidentelle de la branche principale en production.
- **Block force pushes** : interdit l'écrasement de l'historique Git, garantissant la traçabilité des commits.
- **Require a pull request before merging** : oblige toute modification à passer par une PR et une revue, évitant le code non relu en production.
- **Dismiss stale pull request approvals when new commits are pushed** : invalide les approbations si le code change après la revue, forçant une nouvelle validation.
- **Require conversation resolution before merging** : oblige à traiter tous les commentaires avant de fusionner.

- Preuve du refus de push direct (capture) : 
![alt text](image.png)


- Durée du pipeline avant / après cache :

- Difficultés rencontrées :

    - Syntaxe SQL dans db.py : virgule manquante entre les colonnes du CREATE TABLE.
    - Paramètre VALUES (?) dans routes.py : un seul ? pour deux colonnes.
    - Revue de PR : collaborateur devait accepter l'invitation avant de pouvoir approuver.


## Jour 2 – Build, versionnement et déploiement continu

## Jour 3 – Sécurité dans le pipeline (secrets, SAST, SCA)

## Jour 4 – DAST, non-régression, performance du pipeline
