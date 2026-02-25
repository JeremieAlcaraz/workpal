# Tasks Plan — Recipe Launcher Local MVP (AppKit)

Objectif: construire progressivement un moteur de recipes locales (shell/http/open/notify), l’afficher dans la Command Palette avec scoring performant, et garder une DX/perf maximales.

Principes:

- Une tâche = un résultat visible.
- Une tâche = un commit.
- Toujours `swift build` vert.
- Pas de scope n8n/remote dans ce plan (préparé, mais pas implémenté).

## Phase A — Fondations Produit + Architecture

- [x] T01 Définir le vocabulaire et le contrat MVP
      Depends on: -
      Changes: `docs/recipes-mvp-spec.md`
      Benefits: aligne clairement `recipe`, `workflow`, `action`, `step`, `run result`
      Tests: revue manuelle du doc + exemples valides/invalides
      Commit: `docs(mvp): define local recipe launcher vocabulary and contract`

- [x] T02 Créer l’arborescence dédiée recipes/engine/search/ui
      Depends on: T01
      Changes: `Sources/WorkPal/Recipes/`, `Sources/WorkPal/Engine/`, `Sources/WorkPal/Search/`, `Sources/WorkPal/CommandPalette/`
      Benefits: séparation nette des responsabilités dès le départ
      Tests: `swift build`
      Commit: `refactor(structure): add recipe engine and search module folders`

- [x] T03 Ajouter `AppPaths` XDG-compliant et dossier recipes local
  Depends on: T02
  Changes: `Sources/WorkPal/Config/AppPaths.swift`
  Benefits: point unique XDG pour config/data/cache + fallback standard
  Tests: `swift build` + log du path au démarrage
  Commit: `feat(config): add xdg-compliant app paths and local recipe directory resolution`

- [x] T04 Injecter un logger minimal structuré
      Depends on: T02
      Changes: `Sources/WorkPal/App/Logger.swift`, wiring `AppDelegate`
      Benefits: debug facile, base pour diagnostics perf
      Tests: `swift build` + vérifier logs de startup
      Commit: `feat(app): add structured logger for startup and runtime traces`

## Phase B — Domaine Recipe + Parsing Local

- [ ] T05 Modéliser `Recipe`, `RecipeStep`, `RecipeInput`, `RecipeMetadata`
      Depends on: T01, T02
      Changes: `Sources/WorkPal/Recipes/RecipeModels.swift`
      Benefits: modèle typé stable pour UI/engine/search
      Tests: `swift build`
      Commit: `feat(recipes): add strongly typed recipe domain models`

- [ ] T06 Ajouter un parser JSON MVP (source de vérité initiale)
      Depends on: T05
      Changes: `Sources/WorkPal/Recipes/RecipeJSONDecoder.swift`
      Benefits: démarrage rapide et fiable sans dépendance externe
      Tests: `swift build` + parser un fichier exemple
      Commit: `feat(recipes): implement json recipe decoding for mvp`

- [ ] T07 Ajouter validation métier des recipes
      Depends on: T06
      Changes: `Sources/WorkPal/Recipes/RecipeValidator.swift`
      Benefits: erreurs explicites avant exécution (id unique, step non vide, etc.)
      Tests: `swift build` + cas invalides de test manuel
      Commit: `feat(recipes): validate recipe integrity before indexing`

- [ ] T08 Introduire fixtures recipes locales (5-8 recipes)
      Depends on: T06, T07
      Changes: `recipes/*.json`, `docs/recipes-examples.md`
      Benefits: dataset réel pour itérer UI et scoring
      Tests: chargement au boot + count attendu
      Commit: `chore(recipes): add local sample recipe fixtures`

- [ ] T09 Construire `RecipeStore` (load all + cache mémoire)
      Depends on: T07, T08
      Changes: `Sources/WorkPal/Recipes/RecipeStore.swift`
      Benefits: source unique centralisée, accès O(1) par id
      Tests: `swift build` + log nombre recipes chargées
      Commit: `feat(recipes): add in-memory recipe store with file loading`

- [ ] T10 Ajouter hot-reload manuel (commande dev)
      Depends on: T09
      Changes: `RecipeStore`, wiring contrôleur palette
      Benefits: itération ultra rapide sans restart complet
      Tests: modifier un recipe file puis reload et vérifier UI
      Commit: `feat(recipes): add manual reload support for local recipe files`

## Phase C — Moteur d’Exécution Local (Primitives)

- [ ] T11 Définir protocole `StepExecutor` + `ExecutionContext`
      Depends on: T05
      Changes: `Sources/WorkPal/Engine/StepExecutor.swift`, `ExecutionContext.swift`
      Benefits: architecture extensible (local maintenant, remote plus tard)
      Tests: `swift build`
      Commit: `feat(engine): define step executor protocol and execution context`

- [ ] T12 Implémenter `ShellStepExecutor` sécurisé (array args)
      Depends on: T11
      Changes: `Sources/WorkPal/Engine/ShellStepExecutor.swift`
      Benefits: exécution shell robuste sans `bash -c` implicite
      Tests: recipe shell simple + exit code
      Commit: `feat(engine): add secure shell step executor`

- [ ] T13 Implémenter `HTTPStepExecutor` (URLSession + timeout)
      Depends on: T11
      Changes: `Sources/WorkPal/Engine/HTTPStepExecutor.swift`
      Benefits: base webhooks/API locales
      Tests: appel `https://httpbin.org/status/200` (ou endpoint local)
      Commit: `feat(engine): add http step executor with timeout handling`

- [ ] T14 Implémenter `OpenStepExecutor` (app/url/file)
      Depends on: T11
      Changes: `Sources/WorkPal/Engine/OpenStepExecutor.swift`
      Benefits: ouvre app/URL directement depuis recipes
      Tests: open URL de test
      Commit: `feat(engine): add open step executor for apps urls and files`

- [ ] T15 Implémenter `NotifyStepExecutor` (retour utilisateur)
      Depends on: T11
      Changes: `Sources/WorkPal/Engine/NotifyStepExecutor.swift`
      Benefits: feedback immédiat de run
      Tests: notification visible sur exécution
      Commit: `feat(engine): add macos notify step executor`

- [ ] T16 Ajouter `RecipeRunner` séquentiel avec résultats par step
      Depends on: T12, T13, T14, T15
      Changes: `Sources/WorkPal/Engine/RecipeRunner.swift`
      Benefits: orchestration unique + traçabilité complète
      Tests: recipe multi-step avec success + failure
      Commit: `feat(engine): add recipe runner with step-by-step results`

- [ ] T17 Ajouter timeouts/cancel au niveau recipe
      Depends on: T16
      Changes: `RecipeRunner`, `ExecutionContext`
      Benefits: contrôle runtime, évite blocages
      Tests: recipe longue annulée manuellement
      Commit: `feat(engine): support recipe timeout and cancellation`

- [ ] T18 Ajouter panneau de résultat minimal (succès/erreur)
      Depends on: T16
      Changes: `Sources/WorkPal/CommandPalette/RunResultView.swift`
      Benefits: résultat visible à chaque exécution
      Tests: run shell success + run shell fail
      Commit: `feat(ui): display recipe run result summary`

## Phase D — Recherche & Scoring Haute Perf

- [ ] T19 Définir index search (`title`, `keywords`, `id`, tags)
      Depends on: T09
      Changes: `Sources/WorkPal/Search/RecipeSearchDocument.swift`
      Benefits: base propre pour scorer vite
      Tests: `swift build`
      Commit: `feat(search): define recipe search document model`

- [ ] T20 Implémenter scoring baseline (prefix + contains + bonuses)
      Depends on: T19
      Changes: `Sources/WorkPal/Search/RecipeSearchEngine.swift`
      Benefits: résultat utile immédiat avant algo avancé
      Tests: requêtes manuelles + ordre attendu
      Commit: `feat(search): add baseline deterministic scoring`

- [ ] T21 Ajouter BM25 lite optimisé pour petit corpus local
      Depends on: T20
      Changes: `RecipeSearchEngine`, `Tokenization.swift`
      Benefits: ranking qualitatif et stable
      Tests: benchmark simple sur corpus fixtures
      Commit: `feat(search): add bm25-lite ranking for recipe search`

- [ ] T22 Ajouter bonus MRU/fréquence d’usage
      Depends on: T21
      Changes: `Sources/WorkPal/Search/UsageScoreStore.swift`
      Benefits: les actions fréquentes remontent naturellement
      Tests: exécuter plusieurs fois une recipe et vérifier ranking
      Commit: `feat(search): blend usage frequency into ranking`

- [ ] T23 Ajouter matching fuzzy fallback (fzf-like simplifié)
      Depends on: T21
      Changes: `Sources/WorkPal/Search/FuzzyMatcher.swift`
      Benefits: tolérance fautes de frappe/abréviations
      Tests: query typo => résultat pertinent
      Commit: `feat(search): add fuzzy fallback matcher`

- [ ] T24 Mesurer latence recherche et fixer budget perf
      Depends on: T21, T23
      Changes: `Sources/WorkPal/Search/SearchMetrics.swift`, logs
      Benefits: DX/perf pilotées par chiffres
      Tests: p50/p95 sur 1000 queries synthétiques
      Commit: `perf(search): instrument latency metrics and budgets`

## Phase E — Vue Liste dans la Command Palette

- [ ] T25 Créer `RecipeListView` (NSTableView)
      Depends on: T09
      Changes: `Sources/WorkPal/CommandPalette/RecipeListView.swift`
      Benefits: affichage des recipes dans la palette
      Tests: ouvrir palette et voir liste initiale
      Commit: `feat(ui): add recipe list view in command palette`

- [ ] T26 Lier input texte -> recherche live -> liste triée
      Depends on: T20, T25
      Changes: `CommandPaletteController`, `RecipeListView`
      Benefits: UX principale utilisable
      Tests: taper query et observer tri dynamique
      Commit: `feat(ui): wire search input to live ranked recipe list`

- [ ] T27 Ajouter navigation clavier complète (↑ ↓ Enter Esc)
      Depends on: T26
      Changes: `RecipeListView`, `LauncherInputField`
      Benefits: workflow 100% keyboard-first
      Tests: run d’une recipe sans souris
      Commit: `feat(ui): add full keyboard navigation and execution`

- [ ] T28 Ajouter row renderer lisible (title + subtitle + tags)
      Depends on: T25
      Changes: `Sources/WorkPal/CommandPalette/RecipeRowView.swift`
      Benefits: scan visuel rapide et propre
      Tests: vérif manuelle avec recipes variées
      Commit: `feat(ui): improve recipe row rendering with metadata`

- [ ] T29 Ajouter highlight des matches dans la liste
      Depends on: T26
      Changes: `RecipeRowView`, search match metadata
      Benefits: compréhension instantanée du score
      Tests: query affichant surlignage cohérent
      Commit: `feat(ui): highlight search matches in recipe rows`

- [ ] T30 Ajouter état empty / loading / invalid recipe errors
      Depends on: T09, T25
      Changes: `RecipeListView`, `RecipeStore`
      Benefits: UX robuste quand data absente/cassée
      Tests: dossier recipes vide + recipe invalide
      Commit: `feat(ui): add empty loading and validation error states`

## Phase F — DX & Performance au Max

- [ ] T31 Ajouter commande CLI dev pour lint/validate recipes
      Depends on: T07
      Changes: `Tools/validate-recipes.swift` (ou target SPM)
      Benefits: feedback rapide avant lancement app
      Tests: exécuter sur fixtures valides/invalides
      Commit: `feat(dx): add local recipe validation tool`

- [ ] T32 Ajouter benchmark search reproductible
      Depends on: T24
      Changes: `bench/search-bench.swift`, `bench/results/*.json`
      Benefits: mesurer régressions ranking/latence
      Tests: run bench + baseline enregistrée
      Commit: `perf(search): add reproducible local benchmark harness`

- [ ] T33 Ajouter profiling startup (load+index timings)
      Depends on: T09, T21
      Changes: logs startup, `SearchMetrics`
      Benefits: startup perçu rapide et mesurable
      Tests: mesurer cold start x5
      Commit: `perf(startup): instrument recipe load and index timings`

- [ ] T34 Ajouter stratégie de cache index (reload intelligent)
      Depends on: T33
      Changes: `RecipeStore`, `RecipeSearchEngine`
      Benefits: reload quasi instantané
      Tests: modif 1 fichier recipe => reindex partiel
      Commit: `perf(search): add incremental index refresh strategy`

- [ ] T35 Ajouter doc DX “ajouter une recipe en 60 secondes”
      Depends on: T08, T31
      Changes: `docs/recipes-quickstart.md`
      Benefits: onboarding fluide
      Tests: suivre le guide from scratch
      Commit: `docs(recipes): add 60-second quickstart for local recipes`

## Phase G — Qualité, Stabilisation, Préparation Phase Remote

- [ ] T36 Ajouter tests unitaires domaine recipes
      Depends on: T05, T07
      Changes: `Tests/WorkPalTests/RecipeValidationTests.swift`
      Benefits: fiabilité parsing/validation
      Tests: `swift test`
      Commit: `test(recipes): add recipe model and validation tests`

- [ ] T37 Ajouter tests unitaires search scoring
      Depends on: T21, T23
      Changes: `Tests/WorkPalTests/SearchRankingTests.swift`
      Benefits: ranking stable dans le temps
      Tests: `swift test`
      Commit: `test(search): add ranking and fuzzy matching tests`

- [ ] T38 Ajouter tests d’intégration runner local
      Depends on: T16, T17
      Changes: `Tests/WorkPalTests/RecipeRunnerIntegrationTests.swift`
      Benefits: confiance sur exécution réelle
      Tests: `swift test`
      Commit: `test(engine): add local recipe runner integration tests`

- [ ] T39 Ajouter abstraction backend future-ready (`local`/`remote`)
      Depends on: T16
      Changes: `Sources/WorkPal/Engine/BackendRouting.swift`
      Benefits: prépare l’étape n8n sans casser le MVP local
      Tests: `swift build` + route local par défaut
      Commit: `refactor(engine): add backend routing abstraction for future remote`

- [ ] T40 Release interne MVP local v0.1
      Depends on: T01..T39
      Changes: `README.md`, `CHANGELOG.md`
      Benefits: jalon stable, démontrable, utilisable
      Tests: checklist manuelle de bout en bout
      Commit: `chore(release): ship local recipe launcher mvp v0.1`

---

## Exécution conseillée (très progressive)

Ordre recommandé court terme (résultat visible rapide):

1. T01 → T04 (fondations)
2. T05 → T10 (recipes locales chargées)
3. T19 → T21 + T25 → T27 (liste + scoring + exécution)
4. T12 + T16 + T18 (run shell visible)

## Règles d’exécution de ce plan

- Toujours annoncer avant chaque tâche:
  1. Reminder (phase, dernière tâche faite, prochaine)
  2. Mini-plan (Objective, Code changes, Validation, Benefits, Commit message)
- Une seule tâche active à la fois.
- Commit strictement lié à la tâche en cours.
