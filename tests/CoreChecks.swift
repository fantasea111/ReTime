import Foundation

enum CheckFailure: Error, CustomStringConvertible {
    case failed(String)
    var description: String {
        switch self { case .failed(let message): return message }
    }
}

@MainActor
@main
struct CoreChecks {
    static func require(_ condition: @autoclosure () throws -> Bool, _ message: String) throws {
        guard try condition() else { throw CheckFailure.failed(message) }
    }

    static func main() throws {
        if CommandLine.arguments.count == 4, CommandLine.arguments[1] == "--concurrent-writer" {
            let store = ReminderStore(directory: URL(fileURLWithPath: CommandLine.arguments[2]))
            for index in 0..<12 {
                let title = "\(CommandLine.arguments[3])-\(index)"
                var success = false
                for _ in 0..<100 {
                    success = store.add(title: title, due: nil)
                    if success { break }
                    Thread.sleep(forTimeInterval: 0.003)
                }
                try require(success, "writer could not save")
            }
            return
        }
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("QishiChecks-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let location = folder.appendingPathComponent("normal")
        let store = ReminderStore(directory: location)
        try require(store.items.isEmpty && store.errorMessage == nil, "fresh install")
        try require(!store.add(title: " \n　 ", due: nil), "blank title rejected")
        try require(store.add(title: "  提交草稿 🖋️　", due: nil), "unscheduled capture")
        let original = store.items[0]
        try require(original.title == "提交草稿 🖋️" && original.due == nil, "trim without losing content")
        let now = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970))
        let legacyDirectory = folder.appendingPathComponent("pre-mode")
        try FileManager.default.createDirectory(at: legacyDirectory, withIntermediateDirectories: true)
        let legacyJSON: [[String: Any]] = [[
            "id": UUID().uuidString, "title": "旧版会议", "due": now.timeIntervalSinceReferenceDate,
            "createdAt": now.timeIntervalSinceReferenceDate
        ]]
        try JSONSerialization.data(withJSONObject: legacyJSON)
            .write(to: legacyDirectory.appendingPathComponent("reminders.json"))
        let migrated = ReminderStore(directory: legacyDirectory)
        let legacy = migrated.items[0]
        try require(legacy.mode == .reminder && legacy.notificationDate == now, "legacy timed item still alerts")
        try require(migrated.edit(id: legacy.id, title: legacy.title, due: now, mode: .quiet), "mute existing item")
        let quiet = migrated.items[0]
        try require(quiet.due == now && quiet.notificationDate == nil, "silent timed item retains the date")
        try require(migrated.edit(id: quiet.id, title: "安静的会议", due: now), "title-only edit")
        migrated.snooze(quiet.id, minutes: 10)
        try require(migrated.items[0].mode == .quiet && migrated.items[0].due == now, "quiet item stays quiet")
        try require(ReminderStore(directory: legacyDirectory).items == migrated.items, "quiet mode persists")
        try require(migrated.undo() && migrated.undo() && migrated.items[0] == legacy, "undo restores alert mode")
        print("PASS legacy reminder records, timed quiet items, editing, cold reopen and undo")
        try require(store.edit(id: original.id, title: "交稿", due: now), "edit")
        try require(store.items[0].id == original.id && store.items[0].createdAt == original.createdAt, "stable identity")
        try require(!store.edit(id: original.id, title: "", due: nil), "empty edit preserves item")
        store.snooze(original.id, minutes: 10)
        let delay = try requireDue(store.items[0]).timeIntervalSinceNow
        try require((599...601).contains(delay), "ten-minute snooze")
        store.toggle(original.id)
        let completed = store.items[0]
        store.snooze(original.id, minutes: 60)
        try require(completed.completedAt != nil && store.items[0] == completed, "completed reminders stay quiet")
        try require(ReminderStore(directory: location).items == [completed], "cold reopen exactly restores")
        store.remove(original.id)
        try require(store.items.isEmpty && store.canUndo, "delete")
        store.undo()
        try require(store.items == [completed], "undo deletion restores all fields")
        store.undo()
        try require(store.items[0].completedAt == nil, "undo completion")
        try require(ReminderStore(directory: location).items == store.items, "undo saved to disk")
        print("PASS capture, edit, snooze, completion, deletion, undo, cold reopen")

        let temporary = ReminderStore(directory: folder.appendingPathComponent("undo-version"))
        try require(temporary.add(title: "撰写方案", due: nil), "add work")
        try require(temporary.add(title: "例会", due: now), "add meeting")
        temporary.toggle(temporary.items[0].id)
        let version = temporary.revision
        temporary.toggle(temporary.items[1].id)
        try require(!temporary.undo(ifRevision: version), "expired undo must be ignored")
        try require(temporary.items.allSatisfy { $0.completedAt != nil }, "no incorrect restoration")
        try require(temporary.undo(ifRevision: temporary.revision), "current undo")
        print("PASS undo follows the change that created the feedback")

        let other = ReminderStore(directory: location)
        try require(store.add(title: "外部新增", due: nil), "first writer")
        try require(!other.add(title: "本地新增", due: nil), "stale writer prompted")
        try require(other.items == store.items && other.errorMessage != nil, "stale writer reloaded latest data")
        try require(other.add(title: "本地新增", due: nil), "stale writer can retry")
        try require(ReminderStore(directory: location).items.count == 3, "both changes persisted")
        print("PASS stale instance catches up before retry")

        let blocked = folder.appendingPathComponent("blocked")
        try Data("occupied".utf8).write(to: blocked)
        let blockedStore = ReminderStore(directory: blocked)
        try require(!blockedStore.add(title: "无法写", due: nil), "write failure returned")
        try require(blockedStore.items.isEmpty && !blockedStore.canUndo && blockedStore.errorMessage != nil,
                    "no phantom state after write failure")
        let path = location.appendingPathComponent("reminders.json")
        let corrupt = Data("partial file".utf8)
        try corrupt.write(to: path)
        let damagedStore = ReminderStore(directory: location)
        try require(damagedStore.errorMessage != nil, "corrupt file error surfaced")
        try require(!damagedStore.add(title: "不得覆盖", due: nil), "corrupt file protected")
        try require(try Data(contentsOf: path) == corrupt, "original bytes preserved")
        print("PASS failed writes preserve state, damaged files preserved")

        let shared = folder.appendingPathComponent("concurrent")
        var writers: [Process] = []
        for index in 0..<4 {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
            process.arguments = ["--concurrent-writer", shared.path, String(index)]
            try process.run()
            writers.append(process)
        }
        for writer in writers {
            writer.waitUntilExit()
            try require(writer.terminationStatus == 0, "writer process failed")
        }
        let concurrentItems = ReminderStore(directory: shared).items
        try require(Set(concurrentItems.map(\.title)).count == 48, "some concurrent edits disappeared")
        print("PASS 48 writes from four simultaneous app instances")
    }

    static func requireDue(_ item: Reminder) throws -> Date {
        guard let due = item.due else { throw CheckFailure.failed("missing due date") }
        return due
    }
}
