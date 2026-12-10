import AppKit
import SwiftUI
import UserNotifications

#if DESKTOP_STUB
struct BoardView: View {
    let store: ReminderStore
    let desktop: Desktop
    var body: some View { Color.clear }
}
#endif

@main
struct DesktopChecks {
    @MainActor
    static func checkWindowPlacement() {
        let name = "ReTime.DesktopChecks." + UUID().uuidString
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let fixture = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        let store = ReminderStore(directory: fixture)
        defer { try? FileManager.default.removeItem(at: fixture) }
        func launch() -> Desktop { Desktop(store: store, defaults: defaults) }

        precondition(AppLanguage.initial(defaults: defaults, hasItems: false, preferredLanguages: ["en-GB"]) == .english)
        precondition(AppLanguage.initial(defaults: defaults, hasItems: false, preferredLanguages: ["zh-Hant-HK"]) == .chinese)
        precondition(AppLanguage.initial(defaults: defaults, hasItems: true, preferredLanguages: ["en"]) == .chinese)
        defaults.set("Call someone", forKey: "draft.capture")
        let capture = launch()
        precondition(capture.language == .chinese)
        capture.language = .english
        precondition(launch().language == .english && defaults.string(forKey: "draft.capture") == "Call someone")
        capture.language = .chinese
        precondition(launch().language == .chinese)
        print("PASS language preferences · system default, legacy migration, both directions, draft and relaunch")
        precondition(capture.captureMode == .reminder)
        precondition(store.add(title: "保留提醒", due: Date(), mode: capture.captureMode))
        capture.captureMode = .quiet
        precondition(launch().captureMode == .quiet && store.items[0].notificationDate != nil)
        capture.captureMode = .reminder
        precondition(launch().captureMode == .reminder)
        precondition(launch().placement == .top)
        defaults.set(true, forKey: "desk.pinned")
        precondition(launch().placement == .top)
        defaults.set(false, forKey: "desk.pinned")
        let desktop = launch()
        precondition(desktop.placement == .normal)
        precondition(desktop.placement.level == .normal)

        desktop.togglePlacement()
        precondition(desktop.placement == .bottom && launch().placement == .bottom)
        let bottom = desktop.placement.level.rawValue
        precondition(bottom < NSWindow.Level.normal.rawValue)
        precondition(bottom > Int(CGWindowLevelForKey(.desktopIconWindow)))
        desktop.togglePlacement()
        precondition(desktop.placement == .top && launch().placement == .top)
        precondition(desktop.placement.level == .floating)
        desktop.togglePlacement()
        precondition(desktop.placement == .bottom)
        desktop.placement = .normal
        precondition(launch().placement == .normal)
        print("PASS window placement · legacy pinned preferences, both toolbar directions, desktop layer, relaunch")
    }

    @MainActor
    static func main() {
        checkWindowPlacement()
        #if !DESKTOP_STUB
        var newTiming = EditorTiming(newItem: true, title: "09: 开会", due: nil)
        precondition(!newTiming.scheduled && newTiming.issue != nil)
        newTiming.infer(from: "明天 09:30 开会")
        precondition(newTiming.scheduled && newTiming.inferredTitle == "开会" && newTiming.issue == nil)
        newTiming.infer(from: "开会")
        precondition(!newTiming.scheduled && newTiming.inferredTitle == nil)
        let manualDate = Date(timeIntervalSince1970: 10_000)
        var incomplete = EditorTiming(newItem: true, title: "明天9:", due: nil)
        precondition(incomplete.issue != nil)
        incomplete.chooseTime(false)
        precondition(incomplete.issue == nil && !incomplete.scheduled)
        var detected = EditorTiming(newItem: true, title: "Review tomorrow at 3 pm", due: nil)
        precondition(detected.scheduled && detected.inferredTitle == "Review")
        var displayedTitle = detected.chooseTime(true, date: manualDate) ?? ""
        precondition(detected.date == manualDate && displayedTitle == "Review")
        displayedTitle += "!"
        detected.infer(from: displayedTitle)
        precondition((detected.inferredTitle ?? displayedTitle) == "Review!")
        precondition(detected.date == manualDate && detected.inferredTitle == nil)
        newTiming.chooseTime(true, date: manualDate)
        newTiming.infer(from: "明天 15:30 收集资料")
        precondition(newTiming.scheduled && newTiming.date == manualDate && newTiming.inferredTitle == nil)
        for original: Date? in [nil, manualDate] {
            var existing = EditorTiming(newItem: false, title: "旧事项", due: original)
            existing.infer(from: "下午三点汇报")
            precondition(existing.inferredTitle == nil && existing.scheduled == (original != nil))
            if let original { precondition(existing.date == original) }
        }
        print("PASS calendar editor · inferred and removed time, incomplete input, explicit date and existing items")
        #endif
        let primary = NSRect(x: 0, y: 65, width: 1280, height: 713)
        let left = NSRect(x: -1536, y: 24, width: 1536, height: 900)
        let original = NSRect(x: -1450, y: 100, width: 396, height: 365)
        precondition(DesktopLayout.fitted(original, in: left) == original)
        let recovered = DesktopLayout.fitted(original, in: primary)
        precondition(primary.contains(recovered))
        for (side, boundary) in [("left", left.minX), ("right", left.maxX)] {
            let rail = DesktopLayout.rail(board: original, in: left, side: side)
            precondition(left.contains(rail))
            precondition(side == "left" ? rail.minX == boundary : rail.maxX == boundary)
        }
        let previousStandard = NSRect(x: -1450, y: 100, width: 396, height: 550)
        let migratedStandard = DesktopLayout.panel(anchoredAt: previousStandard, compact: false, in: left)
        precondition(migratedStandard.height == 365 && migratedStandard.minX == previousStandard.minX && migratedStandard.maxY == previousStandard.maxY)
        let previousCompact = NSRect(x: -1450, y: 250, width: 396, height: 285)
        let migratedCompact = DesktopLayout.panel(anchoredAt: previousCompact, compact: true, in: left)
        precondition(migratedCompact.height == 222 && migratedCompact.maxY == previousCompact.maxY)
        let compact = DesktopLayout.panel(anchoredAt: original, compact: true, in: left)
        precondition(compact.width == 396 && compact.height == 222 && compact.maxY == original.maxY)
        let restored = DesktopLayout.panel(anchoredAt: compact, compact: false, in: left)
        precondition(restored == original)
        let coldStart = DesktopLayout.panel(anchoredAt: NSRectFromString(NSStringFromRect(compact)), compact: true, in: left)
        precondition(coldStart == compact)
        let edge = DesktopLayout.rail(board: compact, in: left, side: "left")
        precondition(edge.midY == compact.midY)
        precondition(primary.contains(DesktopLayout.panel(anchoredAt: compact, compact: false, in: primary)))
        print("PASS compact panel · fixed top edge, restore, saved frame, folded rail, changed display")
        let short = DesktopLayout.toast(title: "开会", in: primary, side: "right")
        let long = DesktopLayout.toast(title: String(repeating: "会议事项", count: 8), in: primary, side: "right")
        let forced = DesktopLayout.toast(title: "第一行\n第二行", in: primary, side: "left")
        precondition(short.height == 94 && long.height == 114 && forced.height == 114)
        precondition(short.maxY == long.maxY && long.maxY == forced.maxY)
        precondition(short.maxX == long.maxX && forced.minX == primary.minX + 33)
        print("PASS compact due alert · one line, two lines, manual break, both anchors")
        let tiny = NSRect(x: -40, y: 25, width: 300, height: 330)
        precondition(DesktopLayout.fitted(original, in: tiny) == tiny)
        let now = Date(timeIntervalSince1970: 10_000)
        let future = now.addingTimeInterval(300)
        let past = now.addingTimeInterval(-30)
        let stale = DesktopDelivery.shouldCancel(inFutureBatch: false, requestedAt: future.timeIntervalSince1970, activeDue: past, now: now)
        guard stale else { print("FAIL: future system request kept after moving due date to the past"); exit(1) }
        precondition(!DesktopDelivery.shouldCancel(inFutureBatch: false, requestedAt: past.timeIntervalSince1970, activeDue: past, now: now))
        precondition(DesktopDelivery.shouldCancel(inFutureBatch: false, requestedAt: future.timeIntervalSince1970, activeDue: nil, now: now))
        precondition(DesktopDelivery.shouldCancel(inFutureBatch: false, requestedAt: future.timeIntervalSince1970, activeDue: future, now: now))
        var first = Reminder(id: UUID(), title: "开会", due: past, completedAt: nil, createdAt: past)
        let second = Reminder(id: UUID(), title: "复盘", due: now, completedAt: nil, createdAt: past)
        let quiet = Reminder(id: UUID(), title: "整理笔记", due: past, completedAt: nil, createdAt: past, mode: .quiet)
        precondition(Agenda.ordered([second, quiet]).first == quiet)
        precondition(DesktopDelivery.railSummary(quiet, now: now).contains("安静事项"))
        precondition(!DesktopDelivery.railSummary(quiet, now: now).contains("已到点"))
        precondition(DesktopDelivery.railSummary(quiet, now: now, language: .english).hasPrefix("Quiet item · Today "))
        precondition(DesktopDelivery.railSummary(quiet, now: now, language: .english).hasSuffix("整理笔记"))
        precondition(Agenda.focusTime(now, now: now, language: .english) == "Due now")
        precondition(Agenda.focusTime(future, now: now, language: .english) == "In 5m")
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now)!
        precondition(Agenda.day(tomorrow, now: now, language: .english) == "Tomorrow")
        precondition(!DesktopDelivery.currentOccurrence(quiet, timestamp: past.timeIntervalSince1970))
        precondition(DesktopDelivery.shouldCancel(inFutureBatch: false, requestedAt: past.timeIntervalSince1970,
                                                  activeDue: quiet.notificationDate, now: now))
        var mutedQueue = DueQueue()
        mutedQueue.refresh(items: [first, quiet], now: now)
        precondition(mutedQueue.ids == [first.id])
        var muted = first
        muted.mode = .quiet
        mutedQueue.refresh(items: [muted, quiet], now: now)
        precondition(mutedQueue.ids.isEmpty)
        print("PASS quiet timed notes · sorted, no permission requirement, queue removal and stale notification rejection")
        precondition(DesktopDelivery.railSummary(first, now: now).contains("已到点"))
        precondition(DesktopDelivery.railSummary(first, now: now).contains("开会"))
        precondition(DesktopDelivery.railSummary(second, now: past).contains("下一件 · 今天"))
        precondition(DesktopDelivery.railSummary(nil, now: now) == "没有待办")
        print("PASS side tab preview · time, target, overdue, empty")
        precondition(DesktopDelivery.authorized(.authorized) && DesktopDelivery.authorized(.provisional))
        precondition(!DesktopDelivery.authorized(.denied) && !DesktopDelivery.authorized(.notDetermined))
        precondition(DesktopDelivery.shouldAsk(.notDetermined, requested: false, hasTimedItem: true))
        precondition(!DesktopDelivery.shouldAsk(.notDetermined, requested: true, hasTimedItem: true))
        precondition(!DesktopDelivery.shouldAsk(.notDetermined, requested: false, hasTimedItem: false))
        precondition(!DesktopDelivery.shouldAsk(.denied, requested: false, hasTimedItem: true))
        precondition(DesktopDelivery.currentOccurrence(first, timestamp: past.timeIntervalSince1970))
        precondition(!DesktopDelivery.currentOccurrence(first, timestamp: future.timeIntervalSince1970))
        precondition(!DesktopDelivery.currentOccurrence(nil, timestamp: past.timeIntervalSince1970))
        var finished = first
        finished.completedAt = now
        precondition(!DesktopDelivery.currentOccurrence(finished, timestamp: past.timeIntervalSince1970))
        print("PASS system delivery policy · permission states, timed-only prompt, stale and completed actions")
        var queue = DueQueue()
        queue.refresh(items: [second, first], now: now)
        precondition(queue.ids == [first.id, second.id])
        precondition(queue.handledOccurrences.isEmpty)
        queue.prioritize(second)
        queue.refresh(items: [second, first], now: now)
        precondition(queue.ids == [second.id, first.id])
        queue.dismiss()
        var interrupted = DueQueue()
        interrupted.delivered = queue.handledOccurrences
        interrupted.refresh(items: [first, second], now: now)
        precondition(interrupted.ids == [first.id])
        first.completedAt = now
        queue.refresh(items: [second, first], now: now)
        precondition(queue.ids.isEmpty)
        first.completedAt = nil
        queue.refresh(items: [second, first], now: now)
        precondition(queue.ids.isEmpty)
        first.due = future
        queue.refresh(items: [first, second], now: future)
        precondition(queue.ids == [first.id])
        var relaunched = DueQueue()
        relaunched.delivered = queue.handledOccurrences
        relaunched.refresh(items: [second, first], now: future)
        precondition(relaunched.ids == [first.id])
        relaunched.dismiss()
        var acknowledged = DueQueue()
        acknowledged.delivered = relaunched.handledOccurrences
        acknowledged.refresh(items: [second, first], now: future)
        precondition(acknowledged.ids.isEmpty)
        first.mode = .quiet
        acknowledged.refresh(items: [second, first], now: future)
        first.mode = .reminder
        acknowledged.refresh(items: [second, first], now: future)
        precondition(acknowledged.ids == [first.id])
        print("PASS due queue · concurrent reminders, exact notification target, dismiss, undo, snooze, relaunch")
        print("PASS notification cleanup · moved time, already firing, deleted, outside system batch")
        print("PASS desktop layout · secondary screen, disconnected display, both edges, compact work area")
    }
}
