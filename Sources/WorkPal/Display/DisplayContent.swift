import Foundation

/// Metadata associated with a display item.
/// Used by views to access categorization and risk information.
struct DisplayMetadata {
    let keywords: [String]
    let tags: [String]
    let riskLevel: DisplayRiskLevel

    init(keywords: [String] = [], tags: [String] = [], riskLevel: DisplayRiskLevel = .safe) {
        self.keywords = keywords
        self.tags = tags
        self.riskLevel = riskLevel
    }

    init(from recipe: Recipe) {
        self.keywords = recipe.keywords
        self.tags = recipe.tags
        self.riskLevel = DisplayRiskLevel(from: recipe.risk)
    }
}

/// Risk level for display purposes.
/// Derived from RecipeRisk but provides display-specific icon/color hints.
enum DisplayRiskLevel: String {
    case safe
    case confirm
    case danger

    init(from recipeRisk: RecipeRisk) {
        switch recipeRisk {
        case .safe:     self = .safe
        case .confirm:  self = .confirm
        case .danger:   self = .danger
        }
    }

    /// SF Symbol name for this risk level.
    var iconName: String {
        switch self {
        case .safe:    return "checkmark.circle.fill"
        case .confirm: return "exclamationmark.triangle.fill"
        case .danger:  return "xmark.octagon.fill"
        }
    }
}

/// Unified data contract for all display views.
///
/// Views consume DisplayContent to render items without knowing
/// the underlying data model (Recipe, SearchResult, etc.).
///
/// ## Contract
/// - `displayId`: unique identifier for selection/filtering
/// - `displayTitle`: primary text shown prominently
/// - `displaySubtitle`: secondary text for context
/// - `displayIconName`: SF Symbol name for visual indication
/// - `displayMetadata`: categorization and risk information
///
/// ## Usage
/// ```swift
/// func render(_ item: some DisplayContent) {
///     label.text = item.displayTitle
///     icon.image = NSImage(systemSymbolName: item.displayIconName)
/// }
/// ```
protocol DisplayContent {
    /// Unique identifier for this item.
    /// Must be stable across content updates.
    var displayId: String { get }

    /// Primary title text.
    var displayTitle: String { get }

    /// Optional secondary text for context.
    /// Views should gracefully handle nil (no subtitle area).
    var displaySubtitle: String? { get }

    /// SF Symbol name for the icon.
    /// Should match the visual semantics of the content.
    var displayIconName: String { get }

    /// Metadata for categorization, filtering, and risk indication.
    var displayMetadata: DisplayMetadata { get }
}
