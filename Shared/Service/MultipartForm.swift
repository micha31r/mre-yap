import Foundation


nonisolated struct MultipartForm {
    private let boundary = UUID().uuidString
    private var parts = Data()

    var contentType: String {
        "multipart/form-data; boundary=\(boundary)"
    }

    var body: Data {
        parts + Data("--\(boundary)--\r\n".utf8)
    }

    mutating func addText(name: String, value: String) {
        addPart(headers: "Content-Disposition: form-data; name=\"\(name)\"", content: Data(value.utf8))
    }

    mutating func addFile(name: String, fileName: String, contentType: String, data: Data) {
        let headers = """
        Content-Disposition: form-data; name="\(name)"; filename="\(fileName)"\r
        Content-Type: \(contentType)
        """
        addPart(headers: headers, content: data)
    }

    private mutating func addPart(headers: String, content: Data) {
        parts += Data("--\(boundary)\r\n\(headers)\r\n\r\n".utf8)
        parts += content
        parts += Data("\r\n".utf8)
    }
}
