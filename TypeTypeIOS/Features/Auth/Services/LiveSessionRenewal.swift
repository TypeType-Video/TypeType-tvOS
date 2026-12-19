// The server revokes the previous refresh token as soon as it answers: two renewals at once, or one cut short by a
// cancelled screen, would sign the person out.
actor LiveSessionRenewal {
  private var current: Task<String, Error>?

  func run(_ renew: @escaping @Sendable () async throws -> String) async throws -> String {
    if let current { return try await current.value }
    let task = Task { try await renew() }
    current = task
    defer { current = nil }
    return try await task.value
  }

  func settle() async {
    _ = await current?.result
  }
}
