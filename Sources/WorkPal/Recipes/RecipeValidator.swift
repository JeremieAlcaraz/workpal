import Foundation

enum RecipeValidationError: LocalizedError {
    case missingID
    case missingTitle
    case emptySteps
    case tooManyInputs(count: Int, max: Int)
    case duplicateInputName(name: String)
    case invalidInput(name: String, reason: String)
    case unknownRun(stepIndex: Int, run: String)
    case invalidStepPayload(stepIndex: Int, reason: String)

    var errorDescription: String? {
        switch self {
        case .missingID:
            return "recipe.missing_id: recipe `id` must be non-empty"
        case .missingTitle:
            return "recipe.missing_title: recipe `title` must be non-empty"
        case .emptySteps:
            return "recipe.empty_steps: recipe must contain at least one step"
        case .tooManyInputs(let count, let max):
            return "recipe.too_many_inputs: recipe defines \(count) inputs, maximum allowed is \(max)"
        case .duplicateInputName(let name):
            return "recipe.duplicate_input_name: duplicate recipe input name `\(name)`"
        case .invalidInput(let name, let reason):
            return "recipe.invalid_input: input `\(name)` \(reason)"
        case .unknownRun(let stepIndex, let run):
            return "step.unknown_run: step #\(stepIndex) uses unsupported run `\(run)`"
        case .invalidStepPayload(let stepIndex, let reason):
            return "step.invalid_payload: step #\(stepIndex) \(reason)"
        }
    }
}

struct RecipeValidator {
    private let maxInputs = 3
    private let dateRegex = try! NSRegularExpression(pattern: #"^\d{4}-\d{2}-\d{2}$"#)

    func validate(_ recipe: Recipe) throws {
        if recipe.id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw RecipeValidationError.missingID
        }
        if recipe.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw RecipeValidationError.missingTitle
        }
        if recipe.steps.isEmpty {
            throw RecipeValidationError.emptySteps
        }

        try validateInputs(recipe.inputs)

        for (index, step) in recipe.steps.enumerated() {
            try validate(step: step, index: index + 1)
        }
    }

    private func validateInputs(_ inputs: [RecipeInput]) throws {
        if inputs.count > maxInputs {
            throw RecipeValidationError.tooManyInputs(count: inputs.count, max: maxInputs)
        }

        var seen = Set<String>()
        for input in inputs {
            let trimmedName = input.name.trimmingCharacters(in: .whitespacesAndNewlines)
            let normalized = trimmedName.lowercased()

            if trimmedName.isEmpty {
                throw RecipeValidationError.invalidInput(name: input.name, reason: "requires non-empty `name`")
            }
            if seen.contains(normalized) {
                throw RecipeValidationError.duplicateInputName(name: input.name)
            }
            seen.insert(normalized)

            try validateInputSemantics(input)
        }
    }

    private func validateInputSemantics(_ input: RecipeInput) throws {
        switch input.type {
        case .choice:
            guard !input.options.isEmpty else {
                throw RecipeValidationError.invalidInput(name: input.name, reason: "of type `choice` requires non-empty `options`")
            }

            let normalizedOptions = input.options.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            if normalizedOptions.contains(where: { $0.isEmpty }) {
                throw RecipeValidationError.invalidInput(name: input.name, reason: "contains an empty option")
            }

            if let defaultValue = input.defaultValue?.trimmingCharacters(in: .whitespacesAndNewlines), !defaultValue.isEmpty,
               !normalizedOptions.contains(defaultValue) {
                throw RecipeValidationError.invalidInput(name: input.name, reason: "default `\(defaultValue)` must exist in `options`")
            }

        case .date:
            let defaultValue = input.defaultValue?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !defaultValue.isEmpty, !isValidISODate(defaultValue) {
                throw RecipeValidationError.invalidInput(name: input.name, reason: "default `\(defaultValue)` must use format `YYYY-MM-DD`")
            }

        default:
            break
        }

        if input.required,
           let defaultValue = input.defaultValue,
           defaultValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw RecipeValidationError.invalidInput(name: input.name, reason: "is `required` and cannot use an empty `default`")
        }
    }

    private func isValidISODate(_ value: String) -> Bool {
        let range = NSRange(location: 0, length: value.utf16.count)
        guard dateRegex.firstMatch(in: value, options: [], range: range) != nil else {
            return false
        }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.isLenient = false

        return formatter.date(from: value) != nil
    }

    // Validates minimal payload requirements for each supported step type.
    private func validate(step: RecipeStep, index: Int) throws {
        switch step.run {
        case "local.shell":
            guard let cmd = step.cmd, !cmd.isEmpty else {
                throw RecipeValidationError.invalidStepPayload(stepIndex: index, reason: "requires non-empty `cmd`")
            }
        case "local.http":
            guard let rawURL = step.url, URL(string: rawURL) != nil else {
                throw RecipeValidationError.invalidStepPayload(stepIndex: index, reason: "requires valid `url`")
            }
        case "local.open":
            guard let target = step.target, !target.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw RecipeValidationError.invalidStepPayload(stepIndex: index, reason: "requires non-empty `target`")
            }
        case "local.notify":
            guard let title = step.title, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw RecipeValidationError.invalidStepPayload(stepIndex: index, reason: "requires non-empty `title`")
            }
        default:
            throw RecipeValidationError.unknownRun(stepIndex: index, run: step.run)
        }
    }
}
