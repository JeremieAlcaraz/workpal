# Recipes MVP Spec (Local-First)

## 1. Scope

Ce document définit le contrat MVP pour exécuter des recipes locales depuis la Command Palette AppKit.

Inclus dans le MVP:
- recipes locales chargées depuis fichiers JSON
- exécution séquentielle de steps
- primitives: `local.shell`, `local.http`, `local.open`, `local.notify`
- résultat d’exécution structuré (step-by-step)

Hors scope MVP:
- backend distant (n8n/Windmill)
- secrets avancés / keychain
- DSL conditionnel complexe (`if/else`, boucles)
- templates avancés

## 1.1 Stockage XDG (obligatoire)

Le projet suit XDG Base Directory Spec pour config/data/cache.

- Config recipes:
  - `${XDG_CONFIG_HOME}/workpal/recipes.d` si défini
  - fallback: `~/.config/workpal/recipes.d`
- Data runtime (historique, MRU, etc.):
  - `${XDG_DATA_HOME}/workpal` si défini
  - fallback: `~/.local/share/workpal`
- Cache/index:
  - `${XDG_CACHE_HOME}/workpal` si défini
  - fallback: `~/.cache/workpal`

## 2. Vocabulaire

- `Recipe`: définition versionnée d’un workflow exécutable.
- `Step`: action atomique dans une recipe.
- `Runner`: orchestrateur qui exécute une recipe step par step.
- `ExecutionContext`: contexte runtime (inputs, timeout, metadata).
- `RunResult`: résultat global d’exécution d’une recipe.
- `StepResult`: résultat d’un step individuel.

## 3. Recipe Contract (JSON)

## 3.1 Structure

```json
{
  "id": "dev.open-project",
  "title": "Open Project Workspace",
  "description": "Open repo and docs",
  "keywords": ["open", "workspace", "dev"],
  "tags": ["dev", "local"],
  "enabled": true,
  "steps": []
}
```

## 3.2 Règles MVP

- `id`: string unique globale (format recommandé: `namespace.name`)
- `title`: string non vide
- `keywords`: tableau optionnel de strings
- `tags`: tableau optionnel de strings
- `enabled`: bool (défaut `true`)
- `steps`: tableau non vide

## 4. Step Types (Primitives MVP)

## 4.1 `local.shell`

```json
{
  "run": "local.shell",
  "cmd": ["echo", "hello"],
  "cwd": "~/Development",
  "timeout_ms": 5000
}
```

Règles:
- `cmd` obligatoire, format tableau d’arguments
- pas de `bash -c` implicite dans le MVP
- `timeout_ms` optionnel

## 4.2 `local.http`

```json
{
  "run": "local.http",
  "method": "POST",
  "url": "https://httpbin.org/post",
  "headers": {"Content-Type": "application/json"},
  "json": {"source": "workpal"},
  "timeout_ms": 5000
}
```

Règles:
- `method`: `GET` ou `POST` pour MVP
- `url` obligatoire
- `headers` optionnel
- `json` optionnel (body JSON)

## 4.3 `local.open`

```json
{
  "run": "local.open",
  "target": "https://example.com"
}
```

Règles:
- `target` obligatoire
- `target` peut être URL, app path, file path

## 4.4 `local.notify`

```json
{
  "run": "local.notify",
  "title": "Done",
  "body": "Recipe finished"
}
```

Règles:
- `title` obligatoire
- `body` optionnel
- n'exécute aucune commande système: affiche uniquement une notification utilisateur
- usage principal MVP: feedback de fin/erreur d'une recipe

## 5. Execution Contract

## 5.1 Run Status

- `queued`
- `running`
- `success`
- `failed`
- `cancelled`
- `timeout`

## 5.2 StepResult

```json
{
  "step_index": 0,
  "run": "local.shell",
  "status": "success",
  "started_at": "2026-02-25T15:30:00Z",
  "ended_at": "2026-02-25T15:30:00Z",
  "duration_ms": 12,
  "exit_code": 0,
  "stdout": "hello\n",
  "stderr": ""
}
```

## 5.3 RunResult

```json
{
  "recipe_id": "dev.open-project",
  "status": "success",
  "started_at": "2026-02-25T15:30:00Z",
  "ended_at": "2026-02-25T15:30:00Z",
  "duration_ms": 48,
  "step_results": []
}
```

Règle d’orchestration MVP:
- exécution séquentielle
- stop-on-fail par défaut

## 6. Validation Errors (MVP)

Codes minimum:
- `recipe.invalid_json`
- `recipe.missing_id`
- `recipe.duplicate_id`
- `recipe.empty_steps`
- `step.unknown_run`
- `step.invalid_payload`

## 7. Security Defaults (MVP)

- shell en `cmd` tableau uniquement
- pas d’expansion shell implicite
- timeout par défaut appliqué si absent
- logs stdout/stderr tronqués (taille max) pour éviter explosion mémoire

## 8. Exemples

## 8.1 Valide

```json
{
  "id": "dev.quick-check",
  "title": "Quick Check",
  "keywords": ["quick", "check"],
  "enabled": true,
  "steps": [
    {"run": "local.shell", "cmd": ["echo", "ok"]},
    {"run": "local.notify", "title": "Quick Check", "body": "Done"}
  ]
}
```

## 8.2 Invalide

```json
{
  "id": "",
  "title": "Broken",
  "steps": []
}
```

Motifs d’invalidité:
- `id` vide
- `steps` vide

## 9. Évolution prévue (post-MVP)

- support YAML
- secrets `secretRef`
- backend routing `local`/`remote`
- retry policy
- inputs prompts/arguments
