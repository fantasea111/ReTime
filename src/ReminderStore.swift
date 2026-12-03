import Combine
import Darwin
import Foundation

enum CaptureMode: String, CaseIterable, Codable {
    case reminder, quiet

    var title: String { self == .quiet ? "安静模式" : "提醒模式" }
    var symbol: String { self == .quiet ? "bell.slash" : "bell" }
}

struct Reminder: Identifiable, Codable, Equatable {
    var id: UUID
    var title: String
    var due: Date?
    var completedAt: Date?
    var createdAt: Date
    var mode: CaptureMode = .reminder

    var notificationDate: Date? { mode == .reminder && completedAt == nil ? due : nil }
}

extension Reminder {
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        title = try values.decode(String.self, forKey: .title)
        due = try values.decodeIfPresent(Date.self, forKey: .due)
        completedAt = try values.decodeIfPresent(Date.self, forKey: .completedAt)
        createdAt = try values.decode(Date.self, forKey: .createdAt)
        mode = try values.decodeIfPresent(CaptureMode.self, forKey: .mode) ?? .reminder
    }
}

@MainActor
final class ReminderStore: ObservableObject {
    @Published private(set) var items: [Reminder] = []
    @Published var errorMessage: String?

    private let directory: URL
    private let fileURL: URL
    private var undoHistory: [[Reminder]] = []
    private var lastFileData: Data?
    private(set) var revision: UInt64 = 0
    var canUndo: Bool { !undoHistory.isEmpty }

    init(directory: URL? = nil) {
        self.directory = directory ?? FileManager.default.urls(
            for: .applicationSupportDirectory, in: .userDomainMask
        )[0].appendingPathComponent("Qishi", isDirectory: true)
        fileURL = self.directory.appendingPathComponent("reminders.json")
        do {
            let data = try readFile()
            items = try Self.decode(data)
            lastFileData = data
        } catch {
            errorMessage = "无法读取本机事项。请检查数据文件后重新打开 ReTime。"
        }
    }

    @discardableResult
    func add(title: String, due: Date?, mode: CaptureMode = .reminder) -> Bool {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return false }
        let item = Reminder(id: UUID(), title: title, due: due, completedAt: nil, createdAt: Date(), mode: mode)
        return commit(items + [item])
    }

    @discardableResult
    func edit(id: UUID, title: String, due: Date?, mode: CaptureMode? = nil) -> Bool {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, let index = items.firstIndex(where: { $0.id == id }) else {
            return false
        }
        var updated = items
        updated[index].title = title
        updated[index].due = due
        if let mode { updated[index].mode = mode }
        return commit(updated)
    }

    func toggle(_ id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        var updated = items
        updated[index].completedAt = updated[index].completedAt == nil ? Date() : nil
        commit(updated)
    }

    func snooze(_ id: UUID, minutes: Int) {
        guard minutes > 0, let index = items.firstIndex(where: { $0.id == id }),
              items[index].completedAt == nil, items[index].mode == .reminder else { return }
        var updated = items
        updated[index].due = Date().addingTimeInterval(Double(minutes) * 60)
        commit(updated)
    }

    func remove(_ id: UUID) {
        commit(items.filter { $0.id != id })
    }

    @discardableResult
    func undo(ifRevision expected: UInt64? = nil) -> Bool {
        guard expected == nil || expected == revision, let previous = undoHistory.last else { return false }
        return commit(previous, undoing: true)
    }

    @discardableResult
    private func commit(_ updated: [Reminder], undoing: Bool = false) -> Bool {
        guard items != updated else { return true }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            // Atomic replacement protects readers. Lock the read–compare–write sequence
            // as well, so two running copies cannot both overwrite the same version.
            let descriptor = try lockForWriting()
            defer { _ = Darwin.close(descriptor) }
            let current = try readFile()
            guard current == lastFileData else {
                let latest = try Self.decode(current)
                revision &+= 1
                items = latest
                lastFileData = current
                undoHistory.removeAll()
                errorMessage = "事项已在其他窗口更新。已读取最新内容，请再试一次。"
                return false
            }
            let data = try JSONEncoder().encode(updated)
            try data.write(to: fileURL, options: .atomic)
            if undoing {
                undoHistory.removeLast()
            } else {
                undoHistory.append(items)
                if undoHistory.count > 20 { undoHistory.removeFirst() }
            }
            lastFileData = data
            revision &+= 1
            items = updated
            errorMessage = nil
            return true
        } catch {
            errorMessage = "事项未能保存，请检查本机数据文件和磁盘空间后重试。"
            return false
        }
    }

    private func lockForWriting() throws -> Int32 {
        let url = directory.appendingPathComponent(".reminders.lock")
        return try url.withUnsafeFileSystemRepresentation { path in
            guard let path else { throw POSIXError(.EINVAL) }
            while true {
                let descriptor = Darwin.open(path, O_RDWR | O_CREAT | O_EXLOCK | O_CLOEXEC, 0o600)
                if descriptor >= 0 { return descriptor }
                if errno != EINTR { throw POSIXError(.init(rawValue: errno) ?? .EIO) }
            }
        }
    }

    private func readFile() throws -> Data? {
        do {
            return try Data(contentsOf: fileURL)
        } catch let error as NSError where error.domain == NSCocoaErrorDomain
                && error.code == NSFileReadNoSuchFileError {
            return nil
        }
    }

    private static func decode(_ data: Data?) throws -> [Reminder] {
        guard let data else { return [] }
        let reminders = try JSONDecoder().decode([Reminder].self, from: data)
        guard Set(reminders.map(\.id)).count == reminders.count else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return reminders
    }
}
