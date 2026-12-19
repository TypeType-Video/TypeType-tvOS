import Foundation
@testable import TypeTypeIOS

final class JSONClientStub: APIClient, @unchecked Sendable {
  private let lock = NSLock()
  private var sent: [APIEndpoint] = []
  private var answers: [String: (status: Int, body: String)] = [:]

  init(_ answers: [String: (status: Int, body: String)] = [:]) {
    self.answers = answers
  }

  var endpoints: [APIEndpoint] { lock.withLock { sent } }

  func answer(_ path: String, status: Int = 200, _ body: String = "") {
    lock.withLock { answers[path] = (status, body) }
  }

  var sentBody: [String: AnyHashable]? {
    endpoints.last?.body.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: AnyHashable] }
  }

  func request<T: Decodable>(_ endpoint: APIEndpoint, as type: T.Type) async throws -> T {
    let data = try await requestData(endpoint)
    do {
      return try JSONDecoder().decode(type, from: data)
    } catch {
      throw NetworkError.decoding
    }
  }

  func request(_ endpoint: APIEndpoint) async throws {
    _ = try await requestData(endpoint)
  }

  func requestData(_ endpoint: APIEndpoint) async throws -> Data {
    let answer = lock.withLock {
      sent.append(endpoint)
      return answers[endpoint.path] ?? (404, "")
    }
    let data = Data(answer.body.utf8)
    guard (200..<300).contains(answer.status) else {
      if let failure = LivePluginFailure(status: answer.status, data: data) { throw NetworkError.plugin(failure) }
      let code = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["code"] as? String
      throw NetworkError.statusCode(answer.status, nil, code: code)
    }
    return data
  }
}
