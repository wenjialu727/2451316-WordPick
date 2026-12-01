import Foundation

/// 可注入的 HTTP 传输层；单元测试用 `URLProtocol` 拦截，绝不发起真实请求。
public protocol TutorTransport: Sendable {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

/// 生产传输实现：`URLSession` async/await。
public final class URLSessionTutorTransport: TutorTransport, @unchecked Sendable {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw TutorError.transport }
            return (data, http)
        } catch let error as TutorError {
            throw error
        } catch let error as URLError where error.code == .timedOut {
            throw TutorError.timeout
        } catch {
            throw TutorError.transport
        }
    }
}

/// 在线优先、失败即降级的组合实现：只吞掉在线错误，降级结果保证结构合法。
public struct FallbackTutorService: TutorService {
    private let primary: any TutorService
    private let fallback: any TutorService

    public init(primary: any TutorService, fallback: any TutorService) {
        self.primary = primary
        self.fallback = fallback
    }

    public func explain(_ request: TutorRequest) async throws -> Explanation {
        do {
            return try await primary.explain(request)
        } catch {
            // 任何在线失败都降级，保证讲句入口永远有结构合法的结果。
            return try await fallback.explain(request)
        }
    }
}
