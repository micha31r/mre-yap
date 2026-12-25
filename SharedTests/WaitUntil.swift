import Testing


func waitUntil(_ isDone: () -> Bool) async throws {
    for _ in 0..<200 {
        if isDone() {
            return
        }

        try await Task.sleep(for: .milliseconds(20))
    }

    Issue.record("The expected state was not reached.")
}
