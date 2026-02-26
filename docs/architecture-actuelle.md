# Architecture actuelle de WorkPal

```mermaid
flowchart TD
    Main["main.swift"]
    AppDelegate["AppDelegate"]

    subgraph ConfigInfra["Config et Infra"]
        AppPaths["AppPaths"]
        AppSettings["AppSettings"]
        Logger["Logger"]
    end

    subgraph Recipes["Recipes"]
        RecipeStore["RecipeStore"]
        RecipeDecoder["RecipeJSONDecoder"]
        RecipeModels["RecipeModels"]
        RecipesDir["recipes.d JSON files"]
    end

    subgraph Palette["Command Palette"]
        PaletteController["CommandPaletteController"]
        RecipeListView["RecipeListView"]
        InputField["LauncherInputField"]
        SearchLogic["Inline Search Scoring"]
    end

    subgraph Engine["Engine"]
        Runner["LocalRecipeRunner"]
    end

    subgraph InputHotkey["Input et Hotkeys"]
        HotKey["GlobalHotKeyManager"]
        EventTap["GlobalKeyboardEventTap"]
        SpaceHold["SpaceHoldController"]
    end

    subgraph WhichKey["Space Hold Which Key"]
        SpaceLauncher["SpaceLauncherController"]
        WhichKeySession["WhichKeySession"]
        WhichKeyMap["WhichKeyMapFactory and WhichKeyNode"]
        WhichKeyView["WhichKeyOverlayView"]
    end

    Main --> AppDelegate
    AppDelegate --> AppPaths
    AppDelegate --> AppSettings
    AppDelegate --> Logger
    AppDelegate --> RecipeStore
    AppDelegate --> PaletteController
    AppDelegate --> HotKey
    AppDelegate --> EventTap
    AppDelegate --> SpaceHold
    AppDelegate --> SpaceLauncher

    RecipesDir --> RecipeStore
    RecipeStore --> RecipeDecoder
    RecipeDecoder --> RecipeModels

    PaletteController --> RecipeListView
    PaletteController --> InputField
    PaletteController --> SearchLogic
    PaletteController --> Runner
    Runner --> RecipeModels

    EventTap --> SpaceHold
    SpaceHold --> SpaceLauncher
    SpaceLauncher --> WhichKeySession
    SpaceLauncher --> WhichKeyView
    WhichKeySession --> WhichKeyMap
```

## Objectif actuel du projet
WorkPal est une app macOS utilitaire (sans Dock) qui expose deux modes d'interaction clavier:
- une **Command Palette** (hotkey globale `Cmd+Alt+Space`)
- un mode **Space hold / Which-Key** (maintien de la barre espace)

Le coeur métier implémenté aujourd'hui est le **chargement local de recipes JSON**, leur **recherche** simple et leur **exécution** locale.

## Vue d'ensemble (gros morceaux)

### 1) Bootstrap App
- Entrée: `Sources/WorkPal/main.swift`
- Orchestration principale: `Sources/WorkPal/App/AppDelegate.swift`

Responsabilités:
- initialise les paths XDG (`AppPaths`)
- charge le store de recipes (`RecipeStore`)
- initialise UI palette et mode which-key
- enregistre le hotkey global (Carbon)
- démarre l'event tap clavier global pour le mode Space hold

### 2) Configuration + infra transverses
- `Sources/WorkPal/Config/AppSettings.swift`: constantes runtime (hotkey, timings, exclusions)
- `Sources/WorkPal/Config/AppPaths.swift`: résolution des répertoires XDG + création des dossiers
- `Sources/WorkPal/App/Logger.swift`: logging structuré simple

### 3) UI Command Palette
- Contrôleur: `Sources/WorkPal/App/CommandPaletteController.swift`
- Vue liste: `Sources/WorkPal/CommandPalette/RecipeListView.swift`
- Champ input: `Sources/WorkPal/UI/LauncherInputField.swift`
- thème/effets: `Sources/WorkPal/UI/CatppuccinFrappeTheme.swift`, `Sources/WorkPal/UI/GlowEffects.swift`

Responsabilités:
- lifecycle du `NSPanel`
- filtrage live des recipes
- sélection clavier + exécution recipe

### 4) Domaine recipes + parsing
- Modèles: `Sources/WorkPal/Recipes/RecipeModels.swift`
- Décodage JSON: `Sources/WorkPal/Recipes/RecipeJSONDecoder.swift`
- Store mémoire: `Sources/WorkPal/Recipes/RecipeStore.swift`
- Fixtures: `recipes/*.json`

Responsabilités:
- définir le contrat de recipe
- charger tous les JSON depuis `~/.config/workpal/recipes.d` (XDG/fallback)
- indexer en mémoire par `id`

### 5) Moteur d'exécution local
- `Sources/WorkPal/Engine/LocalRecipeRunner.swift`

Primitives supportées:
- `local.shell`
- `local.http`
- `local.open`
- `local.notify`

### 6) Mode Which-Key / leader key
- Domaine arbre + session: `Sources/WorkPal/Domain/WhichKeyNode.swift`, `WhichKeySession.swift`, `WhichKeyMapFactory.swift`
- Contrôleur: `Sources/WorkPal/App/SpaceLauncherController.swift`
- Vue overlay: `Sources/WorkPal/UI/WhichKeyOverlayView.swift`
- Capture clavier globale: `Sources/WorkPal/Input/GlobalKeyboardEventTap.swift`, `SpaceHoldController.swift`

Responsabilités:
- détecter maintien espace
- afficher overlay which-key
- naviguer dans un arbre de séquences clavier

## Flux runtime principaux

### A. Démarrage
1. `main.swift` démarre `NSApplication`.
2. `AppDelegate.applicationDidFinishLaunching` orchestre l'init.
3. `AppPaths.resolve()` + création des dossiers.
4. `RecipeStore.loadAll()` charge tous les JSON.
5. `CommandPaletteController.setRecipes(...)` injecte les données en UI.
6. Enregistrement hotkey global + activation event tap clavier.

### B. Ouverture palette (Cmd+Alt+Space)
1. `GlobalHotKeyManager` capte le hotkey.
2. callback vers `CommandPaletteController.toggle()`.
3. Le panel s'affiche, focus sur input.
4. À la frappe, `applyFilter` score et trie les recipes.
5. Enter exécute la recipe sélectionnée via `LocalRecipeRunner`.

### C. Space hold / Which-Key
1. `GlobalKeyboardEventTap` intercepte keydown/keyup.
2. `SpaceHoldController` détecte quick tap vs hold.
3. Sur hold: `SpaceLauncherController.activate()` affiche l'overlay.
4. Les touches sont consommées par `WhichKeySession`.
5. Action déclenchée -> fermeture overlay.

## État de clarté et modularité

## Ce qui est déjà clair
- Arborescence `Sources/WorkPal` bien segmentée par responsabilités (`App`, `Config`, `Input`, `Recipes`, `Engine`, `Domain`, `UI`).
- Flux principal lisible depuis `AppDelegate`.
- Contrat recipes explicite (modèles + docs dans `docs/recipes-mvp-spec.md`).
- Séparation correcte entre ingestion (`RecipeStore`) et exécution (`LocalRecipeRunner`).

## Ce qui limite encore la modularité
- `CommandPaletteController` concentre beaucoup de responsabilités: UI panel + search scoring + navigation + lancement d'exécution.
- Le search n'est pas encore un module dédié (`SearchModule` placeholder), le scoring vit dans le contrôleur UI.
- `LocalRecipeRunner` mélange orchestration et implémentation des step executors (pas encore découplé par protocole).
- `AppDelegate` reste un point de couplage fort (composition root + wiring + lifecycle + setup des features).
- Les fichiers `*Module.swift` sont des placeholders sans encapsulation réelle aujourd'hui.

## Lecture "maturité architecture"
- **Clarté globale**: bonne pour un MVP local (les blocs majeurs sont identifiables rapidement).
- **Modularité**: moyenne, avec une base saine mais des frontières encore incomplètes (surtout Search et Engine).
- **Évolutivité**: bonne si la prochaine étape consiste à extraire `SearchEngine` et des `StepExecutor` dédiés.

## Carte des dépendances (simplifiée)
- `main` -> `AppDelegate`
- `AppDelegate` -> `AppPaths`, `RecipeStore`, `CommandPaletteController`, `GlobalHotKeyManager`, `SpaceLauncherController`, `GlobalKeyboardEventTap`, `SpaceHoldController`
- `CommandPaletteController` -> `RecipeListView`, `LauncherInputField`, `LocalRecipeRunner`
- `RecipeStore` -> `RecipeJSONDecoder` -> `RecipeModels`
- `LocalRecipeRunner` -> `RecipeModels`
- `SpaceLauncherController` -> `WhichKeySession`/`WhichKeyNode` + `WhichKeyOverlayView`

## Conventions modules (a appliquer pour la suite)

Regle simple: **un module = une responsabilite principale**.

- `App`: cycle de vie macOS et composition globale.
  - Exemples: `AppDelegate`, futur `ApplicationCoordinator`.
- `CommandPalette`: UI palette, navigation clavier, rendu.
  - Ne doit pas contenir la logique de ranking complexe.
- `Search`: matching et scoring des recipes.
  - Ne depend jamais de `AppKit`.
- `Recipes`: contrat des donnees, decode JSON, validation.
  - Ne depend ni de `AppKit` ni d'`Engine`.
- `Engine`: execution runtime des steps.
  - Ne depend pas des composants UI.
- `Input`/`Domain`/`UI`: gestion clavier global, sessions which-key, composants visuels.

## Regles de dependances (pratiques)

- `App` peut dependre de tous les modules (composition root).
- `CommandPalette` peut appeler `Search` et `Engine`, mais ne doit pas implementer leurs details internes.
- `Search` ne depend que de modeles de donnees (`Recipe` ou documents derives).
- `Engine` consomme les `RecipeStep` et retourne des resultats/erreurs explicites.
- `Recipes` est la source de verite pour la structure des recipes.
- Eviter les dependances circulaires entre dossiers.

## Guide rapide: ou mettre le code

- Tu ajoutes un nouveau score de recherche:
  - dossier `Sources/WorkPal/Search/`
- Tu ajoutes un nouveau type de step recipe:
  - modele/validation dans `Recipes/`
  - execution dans `Engine/`
- Tu modifies juste l'affichage palette:
  - `CommandPalette/` ou `UI/`
- Tu modifies le wiring global (startup, injection):
  - `App/`

## Workflow extension recipe (AI-friendly)

Quand tu veux dire a une IA "ajoute une recipe":

1. Mettre a jour le contrat si necessaire (`RecipeModels` + `RecipeValidator`).
2. Ajouter l'execution associee (`Engine`, idealement executor dedie).
3. Ajouter au moins un test (validation ou execution).
4. Ajouter un exemple `recipes/*.json`.
5. Verifier `swift build` puis test manuel depuis la palette.

Ce workflow garantit que l'IA sait ou agir sans toucher toute l'app.

## Où regarder en priorité pour comprendre vite
1. `Sources/WorkPal/App/AppDelegate.swift` (point d'entrée réel du runtime)
2. `Sources/WorkPal/App/CommandPaletteController.swift` (UX principale)
3. `Sources/WorkPal/Recipes/RecipeStore.swift` + `RecipeModels.swift` (données)
4. `Sources/WorkPal/Engine/LocalRecipeRunner.swift` (exécution)
5. `Sources/WorkPal/Input/SpaceHoldController.swift` (logique clavier globale)
