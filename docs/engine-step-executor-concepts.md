# Concepts Engine — StepExecutor et ExecutionContext

## Definition rapide

- Un **step** est une action atomique d'une recipe.
- Un **StepExecutor** est un contrat commun pour executer un step.
- Un **ExecutionContext** est le contexte partage pendant l'execution.

## C'est quoi un step

Un step correspond a une operation unique dans une recipe JSON.

Exemples de steps dans WorkPal:
- `local.shell`
- `local.http`
- `local.open`
- `local.notify`

Un step ne decrit qu'une seule action, avec ses parametres.

## C'est quoi le protocole commun StepExecutor

Un protocole commun veut dire: tous les executors suivent la meme interface.

Objectif:
- savoir si un executor peut traiter un step donne
- executer ce step avec le meme type d'entree (`ExecutionContext`)

En pratique, chaque type de step aura son executor:
- `ShellStepExecutor`
- `HTTPStepExecutor`
- `OpenStepExecutor`
- `NotifyStepExecutor`

Le runner n'a plus besoin d'encoder toute la logique dans un gros `switch`.
Il orchestre, et les executors font le travail specialise.

## C'est quoi le contexte d'execution partage

`ExecutionContext` transporte les informations communes a tous les executors pendant un run.

Exemples de donnees utiles dans ce contexte:
- recipe courante
- index du step courant
- timeout par defaut
- metadonnees runtime (timestamps, trace id, etc.)

Interet:
- eviter de passer 10 parametres differents partout
- garder un contrat stable quand le moteur evolue
- simplifier les tests (on construit un contexte et on teste un executor)

## Pourquoi c'est utile pour WorkPal

1. Modularite
- chaque primitive est isolee dans son fichier/classe

2. Evolutivite
- ajouter un nouveau step = ajouter un nouvel executor, sans casser le runner

3. Lisibilite
- le runner devient un orchestrateur clair

4. AI-friendly
- une IA sait exactement ou coder selon le type de step

5. Testabilite
- tests unitaire par executor + tests orchestration du runner

## Rattachement au plan

Ces concepts correspondent a la phase C du plan:
- T08: definir `StepExecutor` et `ExecutionContext`
- T09-T11: extraire les executors par primitive
- T12: transformer `LocalRecipeRunner` en orchestrateur pur
