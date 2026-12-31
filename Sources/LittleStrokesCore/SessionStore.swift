import Foundation

/// Persists toddler typing sessions locally as JSON files so they can be replayed
/// or transformed into generative abstract art anytime.
public final class SessionStore: @unchecked Sendable {
    public let directoryURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(directoryURL: URL? = nil) {
        if let directoryURL {
            self.directoryURL = directoryURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
            self.directoryURL = appSupport
                .appendingPathComponent("LittleStrokes", isDirectory: true)
                .appendingPathComponent("Sessions", isDirectory: true)

            // Seamlessly migrate any sessions saved under the previous EthiTypingApp folder
            let legacyDir = appSupport
                .appendingPathComponent("EthiTypingApp", isDirectory: true)
                .appendingPathComponent("Sessions", isDirectory: true)
            if FileManager.default.fileExists(atPath: legacyDir.path) {
                try? FileManager.default.createDirectory(at: self.directoryURL, withIntermediateDirectories: true)
                if let legacyFiles = try? FileManager.default.contentsOfDirectory(at: legacyDir, includingPropertiesForKeys: nil) {
                    for src in legacyFiles where src.pathExtension.lowercased() == "json" {
                        let dst = self.directoryURL.appendingPathComponent(src.lastPathComponent)
                        if !FileManager.default.fileExists(atPath: dst.path) {
                            try? FileManager.default.copyItem(at: src, to: dst)
                        }
                    }
                }
            }
        }

        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec

        try? FileManager.default.createDirectory(at: self.directoryURL, withIntermediateDirectories: true)
    }

    public func fileURL(for id: UUID) -> URL {
        directoryURL.appendingPathComponent("\(id.uuidString).json")
    }

    @discardableResult
    public func save(_ session: TypingSession) throws -> URL {
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        let data = try encoder.encode(session)
        let url = fileURL(for: session.id)
        try data.write(to: url, options: .atomic)
        return url
    }

    public func loadAll() -> [TypingSession] {
        guard let files = try? FileManager.default.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var sessions: [TypingSession] = []
        for url in files where url.pathExtension.lowercased() == "json" {
            if let data = try? Data(contentsOf: url),
               let session = try? decoder.decode(TypingSession.self, from: data) {
                sessions.append(session)
            }
        }
        return sessions.sorted { $0.startedAt > $1.startedAt }
    }

    public func delete(id: UUID) throws {
        let url = fileURL(for: id)
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }

    public func rename(id: UUID, newTitle: String) throws -> TypingSession? {
        let url = fileURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let data = try Data(contentsOf: url)
        var session = try decoder.decode(TypingSession.self, from: data)
        session.title = newTitle
        try save(session)
        return session
    }

    public static func defaultTitle(for date: Date) -> String {
        let hour = Calendar.current.component(.hour, from: date)
        let partOfDay: String
        switch hour {
        case 5..<12: partOfDay = "Morning"
        case 12..<17: partOfDay = "Afternoon"
        case 17..<21: partOfDay = "Evening"
        default: partOfDay = "Late Night"
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d, h:mm a"
        return "\(partOfDay) Play · \(formatter.string(from: date))"
    }
}
