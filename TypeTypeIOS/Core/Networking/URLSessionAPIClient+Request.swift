import Foundation

extension URLSessionAPIClient {
  func makeURLRequest(
    _ endpoint: APIEndpoint
  ) throws -> URLRequest {
    guard let baseURL = serverURLProvider() else {
      throw NetworkError.missingServerURL
    }
    guard var components = URLComponents(
      url: baseURL,
      resolvingAgainstBaseURL: false
    ) else {
      throw NetworkError.invalidURL
    }

    let path = endpoint.path.hasPrefix("/")
      ? endpoint.path
      : "/\(endpoint.path)"
    let basePath = components.path.hasSuffix("/")
      ? String(components.path.dropLast())
      : components.path
    components.path = "\(basePath)\(path)"
    components.queryItems = endpoint.queryItems.isEmpty
      ? nil
      : endpoint.queryItems

    guard let url = components.url else {
      throw NetworkError.invalidURL
    }
    var request = URLRequest(url: url)
    request.httpMethod = endpoint.method.rawValue
    request.httpBody = endpoint.body
    request.httpShouldHandleCookies = endpoint.handlesCookies
    if let timeoutInterval = endpoint.timeoutInterval {
      request.timeoutInterval = timeoutInterval
    }
    request.setValue("application/json", forHTTPHeaderField: "Accept")

    if endpoint.body != nil, endpoint.headers["Content-Type"] == nil {
      request.setValue(
        "application/json",
        forHTTPHeaderField: "Content-Type"
      )
    }
    for (key, value) in endpoint.headers {
      request.setValue(value, forHTTPHeaderField: key)
    }
    if endpoint.requiresAuth {
      guard let token = accessTokenProvider() else {
        throw NetworkError.missingAccessToken
      }
      request.setValue(
        "Bearer \(token)",
        forHTTPHeaderField: "Authorization"
      )
    }

    AppLogger.network.debug(
      "\(endpoint.method.rawValue, privacy: .public) \(url.path, privacy: .public)"
    )
    return request
  }

  func serverError(_ response: HTTPURLResponse, _ data: Data) -> NetworkError {
    let status = response.statusCode
    if let failure = LivePluginFailure(status: status, data: data) { return .plugin(failure) }
    let code = errorCode(from: data)
    let retryAfter = response.value(forHTTPHeaderField: "Retry-After").flatMap(Int64.init)
    if let block = LiveProviderBlock(status: status, code: code, data: data, retryAfterSeconds: retryAfter) {
      return .providerBlocked(block)
    }
    if let block = LiveVideoBlock(status: status, code: code, data: data) { return .unavailable(block) }
    return .statusCode(status, errorMessage(from: data), code: code)
  }

  func errorCode(from data: Data) -> String? {
    let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    // A refused Twitch chat message names why in `reason`, next to `"error": "chat_rejected"`.
    let code = (json?["code"] as? String).flatMap { $0 == "error" ? nil : $0 } ?? (json?["reason"] as? String)
    if let code, !code.isEmpty { return code }
    // Twitch answers relayed as is carry their code in `error`, e.g. {"error":"twitch_token_rejected"}.
    guard let relayed = json?["error"] as? String,
      relayed.range(of: "^[a-z][a-z0-9_]*$", options: .regularExpression) != nil
    else { return nil }
    return relayed
  }

  func errorMessage(from data: Data) -> String? {
    if let json = try? JSONSerialization.jsonObject(with: data)
      as? [String: Any] {
      if let message = json["error"] as? String {
        return message
      }
      if let message = json["message"] as? String {
        return message
      }
    }
    let text = String(data: data, encoding: .utf8)?
      .trimmingCharacters(in: .whitespacesAndNewlines)
    guard let text, !text.isEmpty else { return nil }
    return String(text.prefix(500))
  }

  static func makeSession() -> URLSession {
    let configuration = URLSessionConfiguration.default
    configuration.httpCookieAcceptPolicy = .always
    configuration.httpCookieStorage = .shared
    configuration.httpShouldSetCookies = true
    configuration.requestCachePolicy = .reloadRevalidatingCacheData
    configuration.timeoutIntervalForRequest = 30
    configuration.timeoutIntervalForResource = 120
    configuration.waitsForConnectivity = true
    return URLSession(configuration: configuration)
  }

  // Segments are read once: no disk cache. A separate session so API bursts never queue ahead of video.
  static func makeMediaSession() -> URLSession {
    let configuration = URLSessionConfiguration.default
    configuration.httpCookieAcceptPolicy = .always
    configuration.httpCookieStorage = .shared
    configuration.httpShouldSetCookies = true
    configuration.urlCache = nil
    configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
    configuration.timeoutIntervalForRequest = 30
    configuration.timeoutIntervalForResource = 180
    configuration.waitsForConnectivity = true
    return URLSession(configuration: configuration)
  }
}

final class MediaTaskPriority: NSObject, URLSessionTaskDelegate, Sendable {
  func urlSession(_ session: URLSession, didCreateTask task: URLSessionTask) {
    task.priority = URLSessionTask.highPriority
  }
}
