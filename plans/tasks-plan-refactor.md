# Tasks Plan — Refactor Architecture WorkPal

Objectif: rendre l’architecture plus claire, modulaire et facile à faire évoluer sans régression produit (palette, recipes, hotkey, space-hold).

Principes:
- Une tâche = un résultat visible et vérifiable.
- Une tâche = un commit.
- Toujours `swift build` vert.
- Refactor incrémental, sans changer le comportement utilisateur sauf mention explicite.

## Phase A — Garde-fous et clarifications

- [x] T01 Ajouter un ADR cible architecture refactor
  Depends on: -
  Changes: `docs/adr/0001-refactor-architecture-target.md`
  Benefits: vision cible claire avant modifications techniques
  Tests: revue doc manuelle (frontières modules + flux)
  Commit: `docs(adr): define target architecture boundaries for refactor`

- [x] T02 Mettre à jour la doc architecture avec conventions module
  Depends on: T01
  Changes: `docs/architecture-actuelle.md`
  Benefits: référence unique pour onboard et décisions de design
  Tests: vérifier cohérence diagramme + sections + chemins
  Commit: `docs(architecture): add module conventions and dependency rules`

- [x] T03 Créer un squelette de tests unitaires
  Depends on: T01
  Changes: `Package.swift`, `Tests/WorkPalTests/SmokeTests.swift`
  Benefits: base de validation automatisée pour les refactors suivants
  Tests: `swift test`
  Commit: `test(setup): add initial swift test target and smoke tests`

## Phase B — Découpler la recherche de la UI

- [x] T04 Introduire `RecipeSearchDocument` et `RecipeSearchResult`
  Depends on: T03
  Changes: `Sources/WorkPal/Search/RecipeSearchDocument.swift`, `Sources/WorkPal/Search/RecipeSearchResult.swift`
  Benefits: contrat search explicite, indépendant de l’UI
  Tests: `swift build`
  Commit: `feat(search): add search document and result domain models`

- [x] T05 Implémenter `RecipeSearchEngine` (scoring baseline)
  Depends on: T04
  Changes: `Sources/WorkPal/Search/RecipeSearchEngine.swift`
  Benefits: logique de ranking centralisée et testable
  Tests: `swift build`
  Commit: `feat(search): implement baseline recipe search engine`

- [x] T06 Brancher `CommandPaletteController` sur `RecipeSearchEngine`
  Depends on: T05
  Changes: `Sources/WorkPal/App/CommandPaletteController.swift`
  Benefits: controller allégé, séparation UI vs domaine search
  Tests: `swift build`, test manuel palette (filtrage + tri)
  Commit: `refactor(palette): delegate filtering and ranking to search engine`

- [x] T07 Ajouter tests unitaires du ranking search
  Depends on: T05
  Changes: `Tests/WorkPalTests/RecipeSearchEngineTests.swift`
  Benefits: protège l’ordre des résultats contre les régressions
  Tests: `swift test`
  Commit: `test(search): add ranking and matching unit tests`

## Phase C — Découpler le moteur d’exécution

- [x] T08 Définir `StepExecutor` et `ExecutionContext`
  Depends on: T03
  Changes: `Sources/WorkPal/Engine/StepExecutor.swift`, `Sources/WorkPal/Engine/ExecutionContext.swift`
  Benefits: architecture engine extensible et lisible
  Tests: `swift build`
  Commit: `feat(engine): define step executor protocol and execution context`

- [x] T09 Extraire `ShellStepExecutor`
  Depends on: T08
  Changes: `Sources/WorkPal/Engine/ShellStepExecutor.swift`, `Sources/WorkPal/Engine/LocalRecipeRunner.swift`
  Benefits: sépare orchestration et exécution shell
  Tests: `swift build`
  Commit: `refactor(engine): extract shell step executor`

- [x] T10 Extraire `HTTPStepExecutor`
  Depends on: T08
  Changes: `Sources/WorkPal/Engine/HTTPStepExecutor.swift`, `Sources/WorkPal/Engine/LocalRecipeRunner.swift`
  Benefits: isolation HTTP et meilleure testabilité
  Tests: `swift build`
  Commit: `refactor(engine): extract http step executor`

- [x] T11 Extraire `OpenStepExecutor` et `NotifyStepExecutor`
  Depends on: T08
  Changes: `Sources/WorkPal/Engine/OpenStepExecutor.swift`, `Sources/WorkPal/Engine/NotifyStepExecutor.swift`, `Sources/WorkPal/Engine/LocalRecipeRunner.swift`
  Benefits: primitives moteur pleinement modulaires
  Tests: `swift build`
  Commit: `refactor(engine): extract open and notify step executors`

- [x] T12 Transformer `LocalRecipeRunner` en orchestrateur pur
  Depends on: T09, T10, T11
  Changes: `Sources/WorkPal/Engine/LocalRecipeRunner.swift`
  Benefits: logique d’enchaînement claire, maintenance simplifiée
  Tests: `swift build`, test manuel recipe multi-steps
  Commit: `refactor(engine): make local recipe runner an orchestrator`

- [x] T13 Ajouter tests unitaires engine (dispatch + erreurs)
  Depends on: T12
  Changes: `Tests/WorkPalTests/LocalRecipeRunnerTests.swift`
  Benefits: réduit le risque de régression runtime
  Tests: `swift test`
  Commit: `test(engine): add local recipe runner orchestration tests`

## Phase D — Validation recipes et fiabilité au chargement

- [x] T14 Introduire `RecipeValidator` + erreurs métier
  Depends on: T03
  Changes: `Sources/WorkPal/Recipes/RecipeValidator.swift`
  Benefits: erreurs explicites en amont, robustesse de l’ingestion
  Tests: `swift build`
  Commit: `feat(recipes): add recipe validator and validation errors`

- [x] T15 Intégrer la validation dans `RecipeStore.loadAll`
  Depends on: T14
  Changes: `Sources/WorkPal/Recipes/RecipeStore.swift`
  Benefits: fichiers invalides bloqués avant exécution
  Tests: `swift build`, test manuel avec fixture invalide
  Commit: `refactor(recipes): validate recipes during store loading`

- [x] T16 Ajouter tests unitaires store + validator
  Depends on: T15
  Changes: `Tests/WorkPalTests/RecipeValidatorTests.swift`, `Tests/WorkPalTests/RecipeStoreTests.swift`
  Benefits: contrat recipes protégé automatiquement
  Tests: `swift test`
  Commit: `test(recipes): add validator and store loading tests`

## Phase E — Composition root et frontières de features

- [x] T17 Introduire `ApplicationCoordinator` (composition root)
  Depends on: T06, T12, T15
  Changes: `Sources/WorkPal/App/ApplicationCoordinator.swift`, `Sources/WorkPal/App/AppDelegate.swift`
  Benefits: `AppDelegate` recentré sur lifecycle macOS
  Tests: `swift build`
  Commit: `refactor(app): add application coordinator and slim app delegate`

- [ ] T18 Encapsuler la palette dans `CommandPaletteFeature`
  Depends on: T17
  Changes: `Sources/WorkPal/CommandPalette/CommandPaletteFeature.swift`, `Sources/WorkPal/App/ApplicationCoordinator.swift`
  Benefits: frontière explicite pour la feature principale
  Tests: `swift build`, test manuel ouverture/fermeture/exécution palette
  Commit: `refactor(palette): introduce command palette feature boundary`

- [ ] T19 Encapsuler space-hold dans `SpaceLeaderFeature`
  Depends on: T17
  Changes: `Sources/WorkPal/Input/SpaceLeaderFeature.swift`, `Sources/WorkPal/App/ApplicationCoordinator.swift`
  Benefits: frontière explicite pour input global + which-key
  Tests: `swift build`, test manuel hold/release space
  Commit: `refactor(input): introduce space leader feature boundary`

- [ ] T20 Supprimer les placeholders `*Module.swift` inutiles
  Depends on: T18, T19
  Changes: `Sources/WorkPal/CommandPalette/CommandPaletteModule.swift`, `Sources/WorkPal/Engine/EngineModule.swift`, `Sources/WorkPal/Recipes/RecipesModule.swift`, `Sources/WorkPal/Search/SearchModule.swift`
  Benefits: réduction du bruit structurel
  Tests: `swift build`
  Commit: `chore(structure): remove unused module placeholder files`

## Phase F — Finalisation DX et documentation

- [ ] T21 Ajouter un guide de contribution architecture
  Depends on: T20
  Changes: `docs/architecture-contributing.md`
  Benefits: facilite l’évolution du projet pour toi et futurs contributeurs
  Tests: revue doc manuelle
  Commit: `docs(contrib): add architecture contribution guide`

- [ ] T22 Ajouter checklist PR orientée architecture
  Depends on: T21
  Changes: `.github/pull_request_template.md` (ou `docs/pr-checklist.md`)
  Benefits: garde-fou de modularité dans le temps
  Tests: revue template/checklist
  Commit: `docs(process): add architecture-oriented pull request checklist`

- [ ] T23 Clôture refactor avec validation complète
  Depends on: T07, T13, T16, T22
  Changes: `plans/tasks-plan-refactor.md` (statuts), `docs/architecture-actuelle.md` (mise à jour finale)
  Benefits: baseline propre et traçable post-refactor
  Tests: `swift build`, `swift test`, test manuel palette + recipes + space-hold
  Commit: `docs(refactor): finalize plan status and architecture baseline`

## Rappels d’exécution (workflow)

Pour chaque tâche exécutée:
1. Reminder: phase en cours, dernière tâche terminée, prochaine tâche.
2. Mini-plan: `Objective`, `Code changes`, `Validation`, `Benefits`, `Commit message`.
3. Implémentation de la tâche uniquement.
4. Validation explicite.
5. Mise à jour du statut dans ce fichier.
6. Commit unique lié à la tâche.
