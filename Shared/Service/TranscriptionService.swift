import Foundation


nonisolated struct TranscriptionService: Sendable {
    let server: URL

    // Nil only while logging in.
    let token: String?
    var urlSession = makeURLSession()

    // Pages and errors never go to disk, and the session cookie that the service also
    // sets is ignored.
    static func makeURLSession(protocolClasses: [AnyClass] = []) -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies = false
        configuration.httpCookieAcceptPolicy = .never
        configuration.protocolClasses = protocolClasses + (configuration.protocolClasses ?? [])
        return URLSession(configuration: configuration)
    }

    func transcribe(_ audio: Data, vocabulary: [String], sharesStatistics: Bool) async throws -> String {
        var form = MultipartForm()
        form.addFile(name: "audio", fileName: "piece.m4a", contentType: "audio/mp4", data: audio)

        for term in vocabulary {
            form.addText(name: "vocabulary", value: term)
        }

        var request = makeRequest("POST", "/v1/transcribe", sharesStatistics: sharesStatistics)
        request.setValue(form.contentType, forHTTPHeaderField: "Content-Type")
        request.httpBody = form.body
        let transcription: Transcription = try await sendTwice(request)
        return transcription.transcript
    }

    func correct(
        _ transcripts: [String],
        context: CorrectionContext,
        sharesStatistics: Bool
    ) async throws -> String {
        let correction = CorrectionRequest(transcripts: transcripts, context: context)
        var request = makeRequest("POST", "/v1/correct", sharesStatistics: sharesStatistics)
        try setBody(of: &request, to: correction)

        // The service allows itself five minutes for a long correction.
        request.timeoutInterval = 300
        let corrected: CorrectedText = try await sendTwice(request)
        return corrected.text
    }

    func record(_ event: AppEvent) async throws {
        _ = try await sendForData(makeRequest("POST", "/v1/app_events", json: event))
    }

    func finishLogin(code: String, verifier: String) async throws -> String {
        let login = ["code": code, "code_verifier": verifier]
        let created: CreatedSession = try await send(makeRequest("POST", "/v1/app_login/finish", json: login))
        return created.sessionToken
    }

    func loadAccount() async throws -> Account {
        try await send(makeRequest("GET", "/v1/account"))
    }

    func loadUsage() async throws -> Usage {
        try await send(makeRequest("GET", "/v1/usage"))
    }

    func loadInstructions() async throws -> Instructions {
        try await send(makeRequest("GET", "/v1/instructions"))
    }

    func saveInstructions(_ instructions: String) async throws -> Instructions {
        try await send(makeRequest("PUT", "/v1/instructions", json: ["instructions": instructions]))
    }

    func loadKnowledge() async throws -> Knowledge {
        try await send(makeRequest("GET", "/v1/knowledge"))
    }

    func saveKnowledge(_ knowledge: String) async throws {
        _ = try await sendForData(makeRequest("PUT", "/v1/knowledge", json: ["knowledge": knowledge]))
    }

    /// Returns what the account has signed and not withdrawn.
    func loadAgreements() async throws -> [SignedAgreement] {
        try await send(makeRequest("GET", "/v1/agreements"))
    }

    func signAgreement(type: String, version: String) async throws {
        let agreement = [
            "type": type,
            "version": version,
            "app": "\(Device.platform) \(Device.appVersion) (\(Device.build))",
        ]
        _ = try await sendForData(makeRequest("POST", "/v1/agreements", json: agreement))
    }

    func withdrawAgreement(type: String) async throws {
        _ = try await sendForData(makeRequest("DELETE", "/v1/agreements/\(type)"))
    }

    func logOut() async throws {
        _ = try await sendForData(makeRequest("POST", "/v1/logout"))
    }

    private func makeRequest(_ method: String, _ path: String) -> URLRequest {
        makeRequest(method, to: server.appending(path: path))
    }

    /// The service itself also counts seconds and characters for the statistics.
    private func makeRequest(_ method: String, _ path: String, sharesStatistics: Bool) -> URLRequest {
        let choice = URLQueryItem(name: "share_statistics", value: String(sharesStatistics))
        return makeRequest(method, to: server.appending(path: path).appending(queryItems: [choice]))
    }

    private func makeRequest(_ method: String, to url: URL) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method

        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        return request
    }

    private func makeRequest(_ method: String, _ path: String, json: some Encodable) throws -> URLRequest {
        var request = makeRequest(method, path)
        try setBody(of: &request, to: json)
        return request
    }

    private func setBody(of request: inout URLRequest, to json: some Encodable) throws {
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder.snakeCase.encode(json)
    }

    private func sendTwice<Response: Decodable>(_ request: URLRequest) async throws -> Response {
        do {
            return try await send(request)
        } catch ServiceError.unavailable {
            return try await send(request)
        }
    }

    private func send<Response: Decodable>(_ request: URLRequest) async throws -> Response {
        let data = try await sendForData(request)

        do {
            return try JSONDecoder.snakeCase.decode(Response.self, from: data)
        } catch {
            throw ServiceError.refused("The server sent a reply that Yap cannot read.")
        }
    }

    private func sendForData(_ request: URLRequest) async throws -> Data {
        let data: Data
        let response: URLResponse

        do {
            (data, response) = try await urlSession.data(for: request)
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch let error as URLError {
            throw ServiceError.unavailable(error.localizedDescription)
        }

        let status = (response as? HTTPURLResponse)?.statusCode ?? 0

        if (200..<300).contains(status) {
            return data
        }

        let reply = try? JSONDecoder().decode(ErrorReply.self, from: data)
        let message = reply?.detail ?? "The request failed with status \(status)."

        switch status {
        case 401 where token != nil:
            throw ServiceError.loggedOut
        case 429 where token != nil:
            throw ServiceError.refused("The daily limit is reached. \(Usage.describeReset()).")
        case 500...:
            throw ServiceError.unavailable(message)
        default:
            throw ServiceError.refused(message)
        }
    }
}


nonisolated enum ServiceError: LocalizedError, Equatable {
    case loggedOut

    // Sending the same request again gives the same answer, such as a daily limit.
    case refused(String)

    case unavailable(String)

    var errorDescription: String? {
        switch self {
        case .loggedOut:
            "Log in to start dictating."
        case .refused(let message), .unavailable(let message):
            message
        }
    }
}


nonisolated extension JSONEncoder {
    static var snakeCase: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        return encoder
    }
}


nonisolated extension JSONDecoder {
    static var snakeCase: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }
}
