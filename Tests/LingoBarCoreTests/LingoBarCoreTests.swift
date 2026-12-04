import XCTest
@testable import LingoBarCore

final class LingoBarCoreTests: XCTestCase {
    func testLanguageDetectorAutoDirection() {
        let trPair = LanguageDetector.resolveTarget(preference: .autoTREN, sourceText: "Bugün hava çok güzel.")
        XCTAssertEqual(trPair.sourceISO, "tr")
        XCTAssertEqual(trPair.targetISO, "en")

        let enPair = LanguageDetector.resolveTarget(preference: .autoTREN, sourceText: "This macOS utility is remarkably fast.")
        XCTAssertEqual(enPair.targetISO, "tr")
    }

    func testParseGTXResponseJoinsMultiSegmentOutput() throws {
        let json = """
        [[["Hello world. ","Merhaba dünya. ",null,null,10],["How are you?","Nasılsın?",null,null,10]],null,"tr"]
        """.data(using: .utf8)!

        let parsed = try TranslationEngine.parseGTXResponse(json)
        XCTAssertEqual(parsed.text, "Hello world. How are you?")
        XCTAssertEqual(parsed.detectedSource, "tr")
    }

    func testSettingsStoreRoundTrip() {
        let suite = UserDefaults(suiteName: "LingoBarCoreTests.\(UUID().uuidString)")!
        let store = SettingsStore(defaults: suite)
        var s = LingoBarSettings()
        s.language = .tr
        s.backend = .localOrCustomLLM
        s.llmModel = "qwen3.5"
        store.save(s)
        XCTAssertEqual(store.load(), s)
    }

    func testModelDiscoveryEndpointAndParser() {
        XCTAssertEqual(
            TranslationEngine.modelsEndpoint(from: "http://localhost:11434/v1/chat/completions")?.absoluteString,
            "http://localhost:11434/v1/models"
        )
        XCTAssertEqual(
            TranslationEngine.modelsEndpoint(from: "https://api.groq.com/openai/v1")?.absoluteString,
            "https://api.groq.com/openai/v1/models"
        )
        XCTAssertNil(TranslationEngine.modelsEndpoint(from: "file:///etc/hosts"))

        let openAI = #"{"data":[{"id":"gpt-4.1-mini"},{"id":"gpt-4o"}]}"#.data(using: .utf8)!
        XCTAssertEqual(TranslationEngine.parseModelsResponse(openAI), ["gpt-4.1-mini", "gpt-4o"])

        let ollama = #"{"models":[{"name":"qwen2.5:7b"},{"name":"gemma2:9b"}]}"#.data(using: .utf8)!
        XCTAssertEqual(TranslationEngine.parseModelsResponse(ollama), ["gemma2:9b", "qwen2.5:7b"])
    }
}
