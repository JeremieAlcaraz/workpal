import Foundation

enum RecipeRisk: String, Codable {
    case safe
    case confirm
    case danger
}

struct RecipeMetadata: Codable {
    let description: String?
    let keywords: [String]
    let tags: [String]
    let enabled: Bool
    let risk: RecipeRisk
}

enum RecipeInputType: String, Codable {
    case string
    case number
    case boolean
    case choice
    case date
}

struct RecipeInput: Codable {
    let name: String
    let type: RecipeInputType
    let required: Bool
    let defaultValue: String?
    let options: [String]

    enum CodingKeys: String, CodingKey {
        case name
        case type
        case required
        case defaultValue = "default"
        case options
    }
}

struct RecipeStep: Codable {
    let run: String

    // local.shell
    let cmd: [String]?
    let cwd: String?
    let timeoutMs: Int?

    // local.http
    let method: String?
    let url: String?
    let headers: [String: String]?
    let json: [String: String]?

    // local.open
    let target: String?

    // local.notify
    let title: String?
    let body: String?

    enum CodingKeys: String, CodingKey {
        case run
        case cmd
        case cwd
        case timeoutMs = "timeout_ms"
        case method
        case url
        case headers
        case json
        case target
        case title
        case body
    }
}

struct Recipe: Codable {
    let id: String
    let title: String
    let description: String?
    let keywords: [String]
    let tags: [String]
    let enabled: Bool
    let risk: RecipeRisk
    let inputs: [RecipeInput]
    let steps: [RecipeStep]

    var metadata: RecipeMetadata {
        RecipeMetadata(
            description: description,
            keywords: keywords,
            tags: tags,
            enabled: enabled,
            risk: risk
        )
    }

    init(
        id: String,
        title: String,
        description: String? = nil,
        keywords: [String] = [],
        tags: [String] = [],
        enabled: Bool = true,
        risk: RecipeRisk = .safe,
        inputs: [RecipeInput] = [],
        steps: [RecipeStep]
    ) {
        self.id = id
        self.title = title
        self.description = description
        self.keywords = keywords
        self.tags = tags
        self.enabled = enabled
        self.risk = risk
        self.inputs = inputs
        self.steps = steps
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        description = try c.decodeIfPresent(String.self, forKey: .description)
        keywords = try c.decodeIfPresent([String].self, forKey: .keywords) ?? []
        tags = try c.decodeIfPresent([String].self, forKey: .tags) ?? []
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        risk = try c.decodeIfPresent(RecipeRisk.self, forKey: .risk) ?? .safe
        inputs = try c.decodeIfPresent([RecipeInput].self, forKey: .inputs) ?? []
        steps = try c.decode([RecipeStep].self, forKey: .steps)
    }
}
