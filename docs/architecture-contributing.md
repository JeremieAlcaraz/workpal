# Guide de contribution architecture

Ce guide explique comment faire evoluer WorkPal sans casser la modularite.

## Objectif

- garder des frontieres claires entre modules
- limiter le couplage
- faciliter les modifications par un humain ou par une IA

## Frontieres des modules

- `App/`: lifecycle macOS et composition root (`AppDelegate`, `ApplicationCoordinator`)
- `CommandPalette/`: feature palette (façade + controller + liste)
- `Search/`: logique de ranking/search, sans dependance AppKit
- `Recipes/`: modeles, decoding, validation, store
- `Engine/`: orchestration d'execution et executors par type de step
- `Input/`: capture clavier globale, mode space-hold
- `Domain/`: logique metier independante de l'UI
- `UI/`: composants AppKit et style

## Regles de dependances

- `App` peut depender de tous les modules (wiring uniquement)
- `Search` ne depend pas de `AppKit`
- `Engine` ne depend pas de composants UI
- `Recipes` ne depend ni de `AppKit` ni de `Engine`
- eviter les references circulaires entre dossiers

## Workflow recommande pour une modification

1. Identifier la zone de responsabilite (module cible).
2. Changer le minimum de fichiers necessaires.
3. Ajouter/mettre a jour tests unitaires dans `Tests/WorkPalTests`.
4. Executer `swift build` puis `swift test`.
5. Mettre a jour la doc si une frontiere change.
6. Faire un commit unique et cible.

## Comment ajouter un nouveau step recipe

1. Etendre la validation dans `Recipes/RecipeValidator.swift`.
2. Ajouter un executor dans `Engine/` qui implemente `StepExecutor`.
3. Enregistrer l'executor dans `LocalRecipeRunner`.
4. Ajouter des tests unitaires (validator + engine).
5. Ajouter une fixture JSON dans `recipes/` si utile.

## Comment faire evoluer la recherche

1. Modifier `Search/RecipeSearchEngine.swift`.
2. Garder `CommandPaletteController` sans logique de scoring lourde.
3. Ajouter tests de ranking dans `RecipeSearchEngineTests.swift`.

## Convention commentaires

- commenter seulement les fonctions non triviales
- eviter les commentaires redondants avec le code
- utiliser des commentaires courts et operationnels

## Definition of Done (architecture)

Une tache est consideree terminee si:
- la responsabilite est placee dans le bon module
- `swift build` passe
- `swift test` passe
- la tache est cochee dans `plans/tasks-plan-refactor.md`
- le commit et le push sont faits
