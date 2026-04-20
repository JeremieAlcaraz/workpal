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
            let value = normalizedOptionalValue(values[key])
            if value.isEmpty {
                return ""
            }
            guard let encoded = value.addingPercentEncoding(withAllowedCharacters: urlValueAllowedCharacters) else {
                throw TemplateRenderError.encodingFailed(value)
            }
            return "\(prefix)\(encoded)"

        case "qjoin":
            // Syntax: {{qjoin:<prefix>:<separator>:<label1>:<keySpec1>:<label2>:<keySpec2>:...}}
            // keySpec can contain fallbacks separated by '|', first non-empty wins.
            // "none" (case-insensitive) is treated as empty to support optional choice sentinels.
            guard parts.count >= 6 else { throw TemplateRenderError.invalidPlaceholder(token) }

            let prefix = String(parts[1])
            let separator = String(parts[2])
            let pairParts = Array(parts.dropFirst(3))
            guard pairParts.count % 2 == 0 else {
                throw TemplateRenderError.invalidPlaceholder(token)
            }

            var fragments: [String] = []

            var idx = 0
            while idx < pairParts.count {
                let label = String(pairParts[idx]).trimmingCharacters(in: .whitespacesAndNewlines)
                let keySpec = String(pairParts[idx + 1]).trimmingCharacters(in: .whitespacesAndNewlines)
                idx += 2

                guard !label.isEmpty, !keySpec.isEmpty else {
                    throw TemplateRenderError.invalidPlaceholder(token)
                }

                let candidateKeys = keySpec
                    .split(separator: "|", omittingEmptySubsequences: false)
                    .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }

                var selectedValue = ""
                for candidateKey in candidateKeys {
                    let value = normalizedOptionalValue(values[candidateKey])
                    if !value.isEmpty {
                        selectedValue = value
                        break
                    }
                }

                if selectedValue.isEmpty {
                    continue
                }

                guard let encodedValue = selectedValue.addingPercentEncoding(withAllowedCharacters: urlValueAllowedCharacters) else {
                    throw TemplateRenderError.encodingFailed(selectedValue)
                }
                fragments.append("\(label):\(encodedValue)")
            }

            guard !fragments.isEmpty else { return "" }
            return "\(prefix)\(fragments.joined(separator: separator))"

        default:
            throw TemplateRenderError.invalidPlaceholder(token)
        }
    }

    private func normalizedOptionalValue(_ rawValue: String?) -> String {
        let value = rawValue?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if value.lowercased() == "none" {
            return ""
        }
        return value
    }
}
