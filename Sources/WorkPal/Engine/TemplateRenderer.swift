import Foundation

enum TemplateRenderError: LocalizedError {
    case invalidPlaceholder(String)
    case missingValue(String)
    case encodingFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidPlaceholder(let placeholder):
            return "template.invalid_placeholder: `\(placeholder)`"
        case .missingValue(let name):
            return "template.missing_value: missing value for `\(name)`"
        case .encodingFailed(let value):
            return "template.encoding_failed: unable to encode `\(value)`"
        }
    }
}

struct TemplateRenderer {
    private let placeholderRegex = try! NSRegularExpression(pattern: #"\{\{\s*([^{}]+?)\s*\}\}"#)
    private let urlValueAllowedCharacters = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")

    func render(_ template: String, with values: [String: String]) throws -> String {
        let range = NSRange(template.startIndex..<template.endIndex, in: template)
        let matches = placeholderRegex.matches(in: template, range: range)

        var rendered = template

        for match in matches.reversed() {
            guard let fullRange = Range(match.range(at: 0), in: rendered),
                  let tokenRange = Range(match.range(at: 1), in: rendered) else {
                continue
            }

            let token = String(rendered[tokenRange]).trimmingCharacters(in: .whitespacesAndNewlines)
            let replacement = try value(forToken: token, values: values)
            rendered.replaceSubrange(fullRange, with: replacement)
        }

        return rendered
    }

    private func value(forToken token: String, values: [String: String]) throws -> String {
        if token.isEmpty {
            throw TemplateRenderError.invalidPlaceholder(token)
        }

        let parts = token.split(separator: ":", omittingEmptySubsequences: false)

        if parts.count == 1 {
            let key = String(parts[0]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty else {
                throw TemplateRenderError.invalidPlaceholder(token)
            }
            guard let value = values[key] else {
                throw TemplateRenderError.missingValue(key)
            }
            return value
        }

        let filter = String(parts[0]).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        switch filter {
        case "urlencode":
            guard parts.count == 2 else { throw TemplateRenderError.invalidPlaceholder(token) }
            let key = String(parts[1]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty else {
                throw TemplateRenderError.invalidPlaceholder(token)
            }
            guard let value = values[key] else {
                throw TemplateRenderError.missingValue(key)
            }
            guard let encoded = value.addingPercentEncoding(withAllowedCharacters: urlValueAllowedCharacters) else {
                throw TemplateRenderError.encodingFailed(value)
            }
            return encoded

        case "query":
            // Syntax: {{query:<name>:<prefix>}}
            // Returns empty string when value is missing/empty, otherwise prefix + urlEncoded(value).
            guard parts.count >= 3 else { throw TemplateRenderError.invalidPlaceholder(token) }
            let key = String(parts[1]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty else {
                throw TemplateRenderError.invalidPlaceholder(token)
            }

            let prefix = parts.dropFirst(2).joined(separator: ":")
            let value = values[key]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if value.isEmpty {
                return ""
            }
            guard let encoded = value.addingPercentEncoding(withAllowedCharacters: urlValueAllowedCharacters) else {
                throw TemplateRenderError.encodingFailed(value)
            }
            return "\(prefix)\(encoded)"

        default:
            throw TemplateRenderError.invalidPlaceholder(token)
        }
    }
}
