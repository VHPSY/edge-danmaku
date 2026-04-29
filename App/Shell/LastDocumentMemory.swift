import Foundation

struct LastDocumentMemory {
    struct Record: Codable, Equatable {
        let path: String
        let name: String
        let segmentCount: Int
        let date: Date
    }

    private static let key = "com.edge-danmaku.recentDocuments"
    private static let maxCount = 5

    static func remember(url: URL, segmentCount: Int) {
        var records = loadRecords()
        let normalizedPath = url.path(percentEncoded: false)

        records.removeAll { $0.path == normalizedPath }

        let record = Record(
            path: normalizedPath,
            name: url.lastPathComponent,
            segmentCount: segmentCount,
            date: Date()
        )
        records.insert(record, at: 0)

        if records.count > maxCount {
            records = Array(records.prefix(maxCount))
        }

        saveRecords(records)
    }

    static func recall() -> Record? {
        var records = loadRecords()
        guard !records.isEmpty else { return nil }

        while let first = records.first {
            if isValid(record: first) {
                saveRecords(records)
                return first
            } else {
                records.removeFirst()
            }
        }

        saveRecords(records)
        return nil
    }

    static func recallAll() -> [Record] {
        let records = loadRecords()
        let valid = records.filter { isValid(record: $0) }
        if valid.count != records.count {
            saveRecords(valid)
        }
        return valid
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: key)
    }

    static func remove(atPath path: String) {
        var records = loadRecords()
        records.removeAll { $0.path == path }
        saveRecords(records)
    }

    static var canRecall: Bool {
        recall() != nil
    }

    // MARK: - Private

    private static func isValid(record: Record) -> Bool {
        let url = URL(fileURLWithPath: record.path)
        return FileManager.default.isReadableFile(atPath: record.path)
            && (try? SupportedDocumentKind(url: url)) != nil
    }

    private static func loadRecords() -> [Record] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let records = try? JSONDecoder().decode([Record].self, from: data) else {
            return []
        }
        return records
    }

    private static func saveRecords(_ records: [Record]) {
        guard let data = try? JSONEncoder().encode(records) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }
}
