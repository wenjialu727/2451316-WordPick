import XCTest
@testable import WordPickCore

/// 用自定义 `URLProtocol` 拦截请求；测试进程不产生真实网络流量。
private final class StubURLProtocol: URLProtocol {
    nonisolated(unsafe) static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.unknown))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

final class DeepSeekTutorServiceTests: XCTestCase {
    /// 明显占位值，不是真实密钥。
    private static let stubKey = "unit-test-placeholder-key"

    override func tearDown() {
        StubURLProtocol.handler = nil
        super.tearDown()
    }

    private func makeService() -> DeepSeekTutorService {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        let session = URLSession(configuration: configuration)
        return DeepSeekTutorService(
            apiKey: Self.stubKey,
            transport: URLSessionTutorTransport(session: session)
        )
    }

    private func makeRequest() -> TutorRequest {
        TutorRequest(
            sentence: "Inconsequence matters.",
            conversationId: UUID(),
            history: [TutorMessage(role: .user, content: "上一轮提问")]
        )
    }

    private func http(_ status: Int) -> HTTPURLResponse {
        HTTPURLResponse(
            url: DeepSeekTutorService.endpoint,
            statusCode: status,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"]
        )!
    }

    private func completion(content: String) -> Data {
        let object: [String: Any] = [
            "choices": [["message": ["role": "assistant", "content": content]]]
        ]
        return try! JSONSerialization.data(withJSONObject: object)
    }

    private var validContent: String {
        """
        {"grammarPoints":[{"title":"主语从句","detail":"what 引导主语从句"}],\
        "semanticReading":"说明作者的判断",\
        "difficultWords":[{"word":"inconsequence","meaning":"n. 不合理","phonetic":"in'kɒnsikwәns",\
        "partOfSpeech":"n."}]}
        """
    }

    // MARK: - 成功路径

    func testSuccessfulResponseProducesOnlineExplanation() async throws {
        let request = makeRequest()
        StubURLProtocol.handler = { _ in (self.http(200), self.completion(content: self.validContent)) }

        let explanation = try await makeService().explain(request)

        XCTAssertEqual(explanation.conversationId, request.conversationId)
        XCTAssertEqual(explanation.source, .online)
        XCTAssertEqual(explanation.semanticReading, "说明作者的判断")
        XCTAssertEqual(explanation.grammarPoints, [GrammarPoint(title: "主语从句", detail: "what 引导主语从句")])
        XCTAssertEqual(
            explanation.difficultWords,
            [DifficultWord(
                word: "inconsequence",
                meaning: "n. 不合理",
                phonetic: "in'kɒnsikwәns",
                partOfSpeech: "n.",
                band: nil
            )]
        )
    }

    func testRequestShapeAndMessageOrder() async throws {
        var captured: URLRequest?
        var capturedBody: [String: Any]?
        StubURLProtocol.handler = { request in
            captured = request
            if let body = request.httpBody ?? request.httpBodyStream.flatMap(Self.readAll) {
                capturedBody = try? JSONSerialization.jsonObject(with: body) as? [String: Any]
            }
            return (self.http(200), self.completion(content: self.validContent))
        }

        _ = try await makeService().explain(makeRequest())

        let request = try XCTUnwrap(captured)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url, DeepSeekTutorService.endpoint)
        XCTAssertEqual(request.timeoutInterval, DeepSeekTutorService.timeout)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer \(Self.stubKey)")

        let body = try XCTUnwrap(capturedBody)
        XCTAssertEqual(body["model"] as? String, "deepseek-chat")
        XCTAssertEqual(body["stream"] as? Bool, Optional(false))
        let messages = try XCTUnwrap(body["messages"] as? [[String: Any]])
        XCTAssertEqual(messages.count, 3)
        XCTAssertEqual(messages[0]["role"] as? String, "system")
        XCTAssertEqual(messages[1]["role"] as? String, "user")
        XCTAssertEqual(messages[1]["content"] as? String, "上一轮提问")
        XCTAssertEqual(messages[2]["role"] as? String, "user")
        XCTAssertEqual(messages[2]["content"] as? String, "请讲解这句话：Inconsequence matters.")
    }

    func testFencedJSONContentIsAccepted() async throws {
        let fenced = "```json\n\(validContent)\n```"
        StubURLProtocol.handler = { _ in (self.http(200), self.completion(content: fenced)) }
        let explanation = try await makeService().explain(makeRequest())
        XCTAssertEqual(explanation.source, .online)
        XCTAssertEqual(explanation.difficultWords.map(\.word), ["inconsequence"])
    }

    // MARK: - 失败分类

    func testClientErrorMapsToStatusError() async {
        StubURLProtocol.handler = { _ in (self.http(401), Data()) }
        await assertError(.httpStatus(401))
    }

    func testServerErrorMapsToStatusError() async {
        StubURLProtocol.handler = { _ in (self.http(500), Data()) }
        await assertError(.httpStatus(500))
    }

    func testTimeoutMapsToTimeoutError() async {
        StubURLProtocol.handler = { _ in throw URLError(.timedOut) }
        await assertError(.timeout)
    }

    func testTransportFailureMapsToTransportError() async {
        StubURLProtocol.handler = { _ in throw URLError(.cannotConnectToHost) }
        await assertError(.transport)
    }

    func testNonJSONResponseBodyMapsToDecodingError() async {
        StubURLProtocol.handler = { _ in (self.http(200), Data("not json".utf8)) }
        await assertError(.decoding)
    }

    func testEmptyChoicesMapsToEmptyCompletion() async {
        StubURLProtocol.handler = { _ in (self.http(200), Data(#"{"choices":[]}"#.utf8)) }
        await assertError(.emptyCompletion)
    }

    func testModelTextThatIsNotJSONMapsToDecodingError() async {
        StubURLProtocol.handler = { _ in (self.http(200), self.completion(content: "这句话的主语是……")) }
        await assertError(.decoding)
    }

    func testBlankAPIKeyFailsWithoutNetworkCall() async {
        var transportCalled = false
        StubURLProtocol.handler = { _ in
            transportCalled = true
            return (self.http(200), self.completion(content: self.validContent))
        }
        let service = DeepSeekTutorService(apiKey: "", transport: URLSessionTutorTransport(session: URLSession.shared))
        do {
            _ = try await service.explain(makeRequest())
            XCTFail("空 key 应直接失败")
        } catch let error as TutorError {
            XCTAssertEqual(error, .missingAPIKey)
        } catch {
            XCTFail("意外错误：\(error)")
        }
        XCTAssertFalse(transportCalled)
    }

    // MARK: - 降级组合

    func testFallbackIsUsedWhenPrimaryFails() async throws {
        let fallback = FixedTutorService(result: .success(
            Explanation(conversationId: UUID(), semanticReading: "离线", source: .offlineFallback)
        ))
        let service = FallbackTutorService(
            primary: FixedTutorService(result: .failure(.timeout)),
            fallback: fallback
        )
        let explanation = try await service.explain(makeRequest())
        XCTAssertEqual(explanation.source, .offlineFallback)
    }

    func testPrimaryResultIsUsedWhenItSucceeds() async throws {
        let conversationId = UUID()
        let service = FallbackTutorService(
            primary: FixedTutorService(result: .success(
                Explanation(conversationId: conversationId, semanticReading: "在线", source: .online)
            )),
            fallback: FixedTutorService(result: .success(
                Explanation(conversationId: conversationId, semanticReading: "离线", source: .offlineFallback)
            ))
        )
        let explanation = try await service.explain(makeRequest())
        XCTAssertEqual(explanation.source, .online)
        XCTAssertEqual(explanation.semanticReading, "在线")
    }

    // MARK: - 辅助

    private func assertError(_ expected: TutorError, file: StaticString = #filePath, line: UInt = #line) async {
        do {
            _ = try await makeService().explain(makeRequest())
            XCTFail("期望抛出 \(expected)", file: file, line: line)
        } catch let error as TutorError {
            XCTAssertEqual(error, expected, file: file, line: line)
        } catch {
            XCTFail("意外错误：\(error)", file: file, line: line)
        }
    }

    private static func readAll(_ stream: InputStream) -> Data? {
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 1024)
        while stream.hasBytesAvailable {
            let read = stream.read(&buffer, maxLength: buffer.count)
            if read <= 0 { break }
            data.append(buffer, count: read)
        }
        return data.isEmpty ? nil : data
    }
}

private struct FixedTutorService: TutorService {
    let result: Result<Explanation, TutorError>

    func explain(_ request: TutorRequest) async throws -> Explanation {
        switch result {
        case .success(let explanation):
            return explanation
        case .failure(let error):
            throw error
        }
    }
}
