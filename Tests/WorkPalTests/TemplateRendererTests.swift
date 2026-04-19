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
