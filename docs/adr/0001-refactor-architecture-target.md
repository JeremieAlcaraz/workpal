# ADR 0001 — Cible architecture refactor WorkPal

- Date: 2026-02-26
- Statut: Accepted
- Décideur: WorkPal project

## Contexte

WorkPal est un MVP macOS déjà fonctionnel avec:
- Command Palette (hotkey global)
- chargement local de recipes JSON
- exécution locale de steps (`local.shell`, `local.http`, `local.open`, `local.notify`)
- mode Space hold / Which-Key

La base est saine, mais certains points ralentissent l’évolution:
- responsabilités mélangées dans certains contrôleurs
- frontière Search incomplète
- moteur d’exécution encore monolithique
- composition globale concentrée dans `AppDelegate`

Objectif produit principal: faire évoluer l’app très facilement, y compris via des demandes IA (ex: “ajoute une recipe X”) avec un comportement prévisible et sûr.

## Décision

Nous adoptons une architecture modulaire par capacités avec des contrats explicites:

1. `App` (bootstrap/lifecycle)
- `AppDelegate` gère le lifecycle macOS uniquement.
- un `ApplicationCoordinator` orchestre le wiring des features.

2. `CommandPalette` (UI feature)
- gère uniquement le rendu + interactions UI.
- délègue la recherche au module `Search`.
- délègue l’exécution au module `Engine`.

3. `Search` (domaine de ranking)
- expose un moteur stable (`RecipeSearchEngine`) indépendant de l’UI.
- prend des `RecipeSearchDocument` en entrée et retourne des résultats scorés.

4. `Recipes` (contrat + ingestion)
- contient les modèles, le décodage, et la validation métier.
- `RecipeStore` charge + valide avant indexation/exécution.

5. `Engine` (orchestration d’exécution)
- `LocalRecipeRunner` orchestre la séquence.
- chaque primitive est implémentée par un `StepExecutor` dédié.

6. `Input` et `WhichKey` (feature séparée)
- le mode Space hold est encapsulé dans une frontière dédiée.
- communication explicite vers les autres features.

## Règles de dépendances

- `App` peut dépendre de tous les modules (composition root).
- `CommandPalette` dépend de `Search`, `Recipes`, `Engine`, `UI`.
- `Search` dépend de `Recipes` (ou documents dérivés), jamais de `AppKit`.
- `Engine` dépend de `Recipes`, jamais de composants UI.
- `Recipes` ne dépend ni de UI ni d’Engine.
- `Input`/`WhichKey` ne dépend pas de `CommandPalette` internals (communication via interfaces).

## Règles d’évolution (AI-friendly)

Pour permettre une évolution pilotée par IA avec faible ambiguïté:

1. Contrats stables et documentés
- chaque module expose une API minimale et testée.
- les formats de recipes sont versionnés/validés.

2. Ajout de capabilities par extension locale
- nouveau type de step = nouvel `Executor` + validation + tests.
- pas de modification diffuse dans plusieurs contrôleurs UI.

3. Erreurs explicites
- erreurs de validation et d’exécution codifiées.
- messages actionnables pour corriger rapidement une recipe.

4. Tests orientés comportement
- tests unitaires sur `Search`, `Recipes` et `Engine`.
- cas de non-régression pour le ranking et la validation.

5. Refactor incrémental
- petites tâches indépendantes.
- comportement utilisateur inchangé par défaut.

## Conséquences

Positives:
- meilleure lisibilité des responsabilités
- ajout de features/recipes plus rapide
- meilleur guidage pour humains et IA
- réduction du risque de régressions

Coûts:
- plus de types/fichiers (complexité structurelle initiale)
- besoin de maintenir des tests et docs à jour

## Non-objectifs (court terme)

- migration multi-package SwiftPM immédiate
- backend remote/n8n
- DSL conditionnel avancé pour recipes

## Liens

- Plan d’exécution: `plans/tasks-plan-refactor.md`
- Vue architecture: `docs/architecture-actuelle.md`
