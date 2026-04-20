Je vais éviter les gros blocs qui causent la troncature.

---

### L'idée centrale

React ne sait pas ce qu'est AppKit. Il sait juste gérer un arbre de composants. Le reconciler est le module qui traduit cet arbre vers *quelque chose*. Dans le DOM c'est des `<div>`. Dans Vicinae c'est du JSON envoyé en IPC vers Qt/QML. Dans l'Option A, ce serait du JSON envoyé vers Swift.

---

### Étape 1 — React produit un arbre

```tsx
function MyExtension() {
  return (
    <List>
      <List.Item title="Item 1" onAction={() => console.log("clicked")} />
    </List>
  )
}
```

---

### Étape 2 — Le reconciler sérialise l'arbre

Le reconciler Vicinae transforme ça en :

```json
{
  "type": "List",
  "props": {},
  "children": [{
    "type": "List.Item",
    "props": { "title": "Item 1", "onAction": "callback-uuid-123" },
    "children": []
  }]
}
```

Note le `onAction` : la fonction est remplacée par un UUID. Le reconciler garde une map `uuid → function` en mémoire. Quand Swift veut déclencher le callback, il envoie l'UUID en retour.

---

### Étape 3 — Transport IPC

Le JSON est envoyé via Unix socket (ou XPC sur macOS). C'est bidirectionnel :

```
TypeScript → JSON arbre    → Swift   (render)
Swift      → UUID callback → TypeScript  (events)
```

---

### Étape 4 — Swift reçoit et rend en AppKit

```swift
func render(_ node: SerializedNode) -> NSView {
    switch node.type {
    case "List":
        let stack = NSStackView()
        for child in node.children {
            stack.addArrangedSubview(render(child))
        }
        return stack
    case "List.Item":
        let btn = NSButton()
        btn.title = node.props["title"] as? String ?? ""
        btn.target = self
        // on stocke le callback UUID pour le renvoyer au click
        btn.action = #selector(handleAction)
        return btn
    default:
        return NSView()
    }
}
```

---

### Étape 5 — Diffing sur updates

Quand l'état React change (setState), le reconciler ne renvoie pas tout l'arbre. Il marque seulement les nœuds `dirty: true` (c'est exactement ce que fait le reconciler Vicinae). Swift ne re-rend que ce qui a changé.

---

### Le callback round-trip

```
[User clique le bouton]
        ↓
Swift envoie via IPC : { "event": "callback", "id": "callback-uuid-123" }
        ↓
TypeScript reçoit → callbackManager.trigger("callback-uuid-123")
        ↓
() => console.log("clicked") s'exécute
        ↓
Si setState() → nouveau JSON diff → Swift re-rend
```

---

### Ce que tu réutilises de Vicinae

Tout le côté TypeScript est identique : le reconciler, le callback manager, le worker. Tu changes uniquement le **transport** (vers macOS au lieu de Qt) et le **renderer** (Swift/AppKit au lieu de QML).

---

### Coût réel de l'IPC

Le overhead est négligeable pour un launcher : tu ne fais pas de jeux vidéo. Un diff JSON d'une interface simple c'est quelques centaines de bytes, quelques fois par seconde max. Raycast fait exactement ça.

---

### Résumé des pièces à construire

| Pièce | Langage | Effort |
|---|---|---|
| Reconciler | TypeScript (déjà fait par Vicinae) | Réutiliser |
| Transport IPC | TypeScript + Swift | Moyen |
| Renderer AppKit | Swift | Majeur |
| Callback manager | TypeScript (déjà fait) | Réutiliser |

Le vrai travail c'est le renderer Swift : mapper chaque composant React vers le bon `NSView`.
