import Foundation


nonisolated struct TranscriptionService: Sendable {
    let server: URL

    // Nil only while logging in.
    let token: String?
    var urlSession = makeURLSession()

    // The service allows itself five minutes for a long correction.
    private static let timeoutSeconds: TimeInterval = 300

    // Pages and errors never go to disk, and the session cookie that the service also
    // sets is ignored.
    static func makeURLSession(protocolClasses: [AnyClass] = []) -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies = false
        configuration.httpCookieAcceptPolicy = .never
        configuration.timeoutIntervalForRequest = timeoutSeconds
        configuration.protocolClasses = protocolClasses + (configuration.protocolClasses ?? [])
        return URLSession(configuration: configuration)
    }

    func transcribe(_ audio: Data, vocabulary: [String]) async throws -> String {
        var form = MultipartForm()
        form.addFile(name: "audio", fileName: "piece.m4a", contentType: "audio/mp4", data: audio)

        for term in vocabulary {
            form.addText(name: "vocabulary", value: term)
        }

        var request = makeRequest("POST", "/v1/transcribe")
        request.setValue(form.contentType, forHTTPHeaderField: "Content-Type")
        request.httpBody = form.body
        request.timeoutInterval = 60
        let transcription: Transcription = try await sendTwice(request)
        return transcription.transcript
    }

    func correct(_ transcripts: [String], context: CorrectionContext) async throws -> String {
        let correction = CorrectionRequest(transcripts: transcripts, context: context)
        let request = try makeRequest("POST", "/v1/correct", json: correction)
        let corrected: CorrectedText = try await sendTwice(request)
        return corrected.text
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

    func saveInstructions(_ instructions: String) async throws {
        let request = try makeRequest("PUT", "/v1/instructions", json: ["instructions": instructions])
        _ = try await sendForData(request)
    }

    func logOut() async throws {
        _ = try await sendForData(makeRequest("POST", "/v1/logout"))
    }

    private func makeRequest(_ method: String, _ path: String) -> URLRequest {
        var request = URLRequest(url: server.appending(path: path))
        request.httpMethod = method

        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        return request
    }

    private func makeRequest(_ method: String, _ path: String, json: some Encodable) throws -> URLRequest {
        var request = makeRequest(method, path)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder.snakeCase.encode(json)
        return request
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

        let message = ErrorReply.readMessage(from: data) ?? "The request failed with status \(status)."

        switch status {
        case 401 where token != nil:
            throw ServiceError.loggedOut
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
