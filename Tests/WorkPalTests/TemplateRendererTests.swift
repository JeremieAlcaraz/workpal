import Testing
@testable import WorkPal

@Test
func templateRendererSubstitutesNamedPlaceholders() throws {
    let renderer = TemplateRenderer()

    let rendered = try renderer.render(
        "https://memos.example.com/?q={{tag}}&scope={{scope}}",
        with: ["tag": "sport", "scope": "today"]
    )

    #expect(rendered == "https://memos.example.com/?q=sport&scope=today")
}

@Test
func templateRendererSupportsUrlEncodeFilter() throws {
    let renderer = TemplateRenderer()

    let rendered = try renderer.render(
        "https://example.com/?filter={{urlencode:tag}}",
        with: ["tag": "sport & santé"]
    )

    #expect(rendered == "https://example.com/?filter=sport%20%26%20sant%C3%A9")
}

@Test
func templateRendererRejectsMissingValue() throws {
    let renderer = TemplateRenderer()

    do {
        _ = try renderer.render("https://example.com/?tag={{tag}}", with: [:])
        Issue.record("Expected missingValue error")
    } catch let error as TemplateRenderError {
        switch error {
        case .missingValue(let name):
            #expect(name == "tag")
        default:
            Issue.record("Expected .missingValue, got \(error.localizedDescription)")
        }
    } catch {
        Issue.record("Expected TemplateRenderError, got \(error.localizedDescription)")
    }
}

@Test
func templateRendererRendersOptionalQueryFilter() throws {
    let renderer = TemplateRenderer()

    let withTag = try renderer.render(
        "https://memos.example.com/{{query:tag:?filter=tagSearch%3A}}",
        with: ["tag": "sport"]
    )
    #expect(withTag == "https://memos.example.com/?filter=tagSearch%3Asport")

    let withoutTag = try renderer.render(
        "https://memos.example.com/{{query:tag:?filter=tagSearch%3A}}",
        with: ["tag": "   "]
    )
    #expect(withoutTag == "https://memos.example.com/")
}

@Test
func templateRendererBuildsOptionalQueryFragmentsWithQJoin() throws {
    let renderer = TemplateRenderer()

    let todayWithTag = try renderer.render(
        "https://memos.example.com/{{qjoin:?filter=:%2C:displayTime:date|preset:tagSearch:tag}}",
        with: ["preset": "today", "date": "", "tag": "workpal"]
    )
    #expect(todayWithTag == "https://memos.example.com/?filter=displayTime:today%2CtagSearch:workpal")

    let explicitDate = try renderer.render(
        "https://memos.example.com/{{qjoin:?filter=:%2C:displayTime:date|preset:tagSearch:tag}}",
        with: ["preset": "yesterday", "date": "2026-04-15", "tag": ""]
    )
    #expect(explicitDate == "https://memos.example.com/?filter=displayTime:2026-04-15")

    let tagOnly = try renderer.render(
        "https://memos.example.com/{{qjoin:?filter=:%2C:displayTime:date|preset:tagSearch:tag}}",
        with: ["preset": "none", "date": "", "tag": "moodboard"]
    )
    #expect(tagOnly == "https://memos.example.com/?filter=tagSearch:moodboard")

    let root = try renderer.render(
        "https://memos.example.com/{{qjoin:?filter=:%2C:displayTime:date|preset:tagSearch:tag}}",
        with: ["preset": "none", "date": "", "tag": ""]
    )
    #expect(root == "https://memos.example.com/")
}

@Test
func templateRendererRejectsInvalidQJoinSyntax() throws {
    let renderer = TemplateRenderer()

    do {
        _ = try renderer.render(
            "https://example.com/{{qjoin:?filter=:%2C:displayTime}}",
            with: ["preset": "today"]
        )
        Issue.record("Expected invalidPlaceholder error")
    } catch let error as TemplateRenderError {
        switch error {
        case .invalidPlaceholder(let token):
            #expect(token == "qjoin:?filter=:%2C:displayTime")
        default:
            Issue.record("Expected .invalidPlaceholder, got \(error.localizedDescription)")
        }
    } catch {
        Issue.record("Expected TemplateRenderError, got \(error.localizedDescription)")
    }
}

@Test
func templateRendererRejectsUnsupportedFilter() throws {
    let renderer = TemplateRenderer()

    do {
        _ = try renderer.render("https://example.com/?tag={{upper:tag}}", with: ["tag": "sport"])
        Issue.record("Expected invalidPlaceholder error")
    } catch let error as TemplateRenderError {
        switch error {
        case .invalidPlaceholder(let token):
            #expect(token == "upper:tag")
        default:
            Issue.record("Expected .invalidPlaceholder, got \(error.localizedDescription)")
        }
    } catch {
        Issue.record("Expected TemplateRenderError, got \(error.localizedDescription)")
    }
}
