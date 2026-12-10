import AppKit
import Combine
import SwiftUI
import UserNotifications

private final class BoardPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

private final class EdgeButton: NSButton {
    override var isFlipped: Bool { false }
    override var isOpaque: Bool { false }
    var surfaceOpacity = 0.83 { didSet { if oldValue != surfaceOpacity { needsDisplay = true } } }
    var side = "right" { didSet { if oldValue != side { needsDisplay = true } } }
    var language = AppLanguage.chinese { didSet { if oldValue != language { needsDisplay = true } } }
    var isDue = false { didSet { if oldValue != isDue { needsDisplay = true } } }
    private var hovering = false
    private var tracking: NSTrackingArea?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        tracking = NSTrackingArea(rect: .zero, options: [.inVisibleRect, .mouseEnteredAndExited, .activeAlways],
                                  owner: self, userInfo: nil)
        if let tracking { addTrackingArea(tracking) }
    }

    override func mouseEntered(with event: NSEvent) { hovering = true; needsDisplay = true }
    override func mouseExited(with event: NSEvent) { hovering = false; needsDisplay = true }

    override func draw(_ dirtyRect: NSRect) {
        let paper = NSColor(Ink.paper).withAlphaComponent(surfaceOpacity)
        let graphite = NSColor(Ink.foreground(opacity: surfaceOpacity, secondary: false))
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 9, yRadius: 9)
        paper.setFill()
        path.fill()
        graphite.withAlphaComponent(hovering || isHighlighted ? 0.72 : 0.28).setStroke()
        path.lineWidth = 1
        path.stroke()

        let center = bounds.midX
        let iconCenter = NSPoint(x: center, y: bounds.maxY - 13)
        graphite.setStroke()
        let dial = NSBezierPath(ovalIn: NSRect(x: center - 5.3, y: iconCenter.y - 5.3, width: 10.6, height: 10.6))
        dial.lineWidth = 1.2
        dial.stroke()
        let hands = NSBezierPath()
        hands.lineWidth = 1.2
        hands.lineCapStyle = .round
        if isDue {
            hands.move(to: NSPoint(x: center, y: iconCenter.y + 2.5))
            hands.line(to: NSPoint(x: center, y: iconCenter.y - 0.5))
            graphite.setFill()
            NSBezierPath(ovalIn: NSRect(x: center - 0.7, y: iconCenter.y - 3.0, width: 1.4, height: 1.4)).fill()
        } else {
            hands.move(to: NSPoint(x: center, y: iconCenter.y + 3))
            hands.line(to: iconCenter)
            hands.line(to: NSPoint(x: center + 2.3, y: iconCenter.y - 1))
        }
        hands.stroke()
        if isDue {
            let glyphs = language == .chinese ? ["到", "点"] : ["D", "U", "E"]
            let step: CGFloat = language == .chinese ? 15 : 10
            for (index, glyph) in glyphs.enumerated() {
                let text = NSAttributedString(string: glyph, attributes: [
                    .font: NSFont.systemFont(ofSize: language == .chinese ? 12 : 10, weight: .semibold), .foregroundColor: graphite
                ])
                text.draw(at: NSPoint(x: center - text.size().width / 2, y: bounds.midY + 2 - CGFloat(index) * step))
            }
        } else {
            let name = NSAttributedString(string: "ReTime", attributes: [
                .font: NSFont.systemFont(ofSize: 11, weight: .semibold), .foregroundColor: graphite
            ])
            NSGraphicsContext.saveGraphicsState()
            let transform = NSAffineTransform()
            transform.translateX(by: center, yBy: bounds.midY)
            transform.rotate(byDegrees: side == "left" ? 90 : -90)
            transform.concat()
            name.draw(at: NSPoint(x: -name.size().width / 2, y: -name.size().height / 2))
            NSGraphicsContext.restoreGraphicsState()
        }
        let direction: CGFloat = side == "left" ? 1 : -1
        let chevron = NSBezierPath()
        chevron.move(to: NSPoint(x: center - direction * 2, y: 9))
        chevron.line(to: NSPoint(x: center + direction * 2, y: 13))
        chevron.line(to: NSPoint(x: center - direction * 2, y: 17))
        chevron.lineWidth = 1.6
        chevron.lineCapStyle = .round
        chevron.lineJoinStyle = .round
        graphite.setStroke()
        chevron.stroke()
    }
}

struct HeaderDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { Handle() }
    func updateNSView(_ nsView: NSView, context: Context) {}
    private final class Handle: NSView {
        override func mouseDown(with event: NSEvent) {
            if event.clickCount == 2 {
                (NSApp.delegate as? Desktop)?.fold()
            } else {
                window?.performDrag(with: event)
            }
        }
    }
}

enum DesktopLayout {
    static let width: CGFloat = 396
    static let standardHeight: CGFloat = 365
    static let compactHeight: CGFloat = 222

    static func fitted(_ frame: NSRect, in bounds: NSRect) -> NSRect {
        let width = min(frame.width, bounds.width)
        let height = min(frame.height, bounds.height)
        return NSRect(x: min(max(bounds.minX, frame.minX), bounds.maxX - width),
                      y: min(max(bounds.minY, frame.minY), bounds.maxY - height),
                      width: width, height: height)
    }

    static func panel(anchoredAt frame: NSRect, compact: Bool, in bounds: NSRect) -> NSRect {
        let height = compact ? compactHeight : standardHeight
        return fitted(NSRect(x: frame.minX, y: frame.maxY - height, width: width, height: height), in: bounds)
    }

    static func toast(title: String, in bounds: NSRect, side: String) -> NSRect {
        let width = min(298, bounds.width)
        let font = NSFont.systemFont(ofSize: 17, weight: .medium)
        let titleWidth = (title as NSString).size(withAttributes: [.font: font]).width
        let wraps = title.rangeOfCharacter(from: .newlines) != nil || ceil(titleWidth) > width - 26
        let height: CGFloat = wraps ? 114 : 94
        let x = side == "left" ? bounds.minX + 33 : bounds.maxX - width - 33
        return fitted(NSRect(x: x, y: bounds.maxY - 16 - height, width: width, height: height), in: bounds)
    }

    static func rail(board: NSRect, in bounds: NSRect, side: String) -> NSRect {
        let size = NSSize(width: 27, height: 80)
        let x = side == "left" ? bounds.minX : bounds.maxX - size.width
        return fitted(NSRect(x: x, y: board.midY - size.height / 2, width: size.width, height: size.height), in: bounds)
    }
}

enum WindowPlacement: String, CaseIterable {
    case top, normal, bottom

    var level: NSWindow.Level {
        switch self {
        case .top: return .floating
        case .normal: return .normal
        case .bottom:
            // Keep the panel clickable above Finder's desktop, below application windows.
            return NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        }
    }

    init(defaults: UserDefaults) {
        if let saved = defaults.string(forKey: "desk.placement"), let placement = Self(rawValue: saved) {
            self = placement
        } else {
            self = (defaults.object(forKey: "desk.pinned") as? Bool ?? true) ? .top : .normal
        }
    }
}

enum DesktopDelivery {
    static let notificationTitle = "ReTime · 到点提醒"

    static func matchesSchedule(_ request: UNNotificationRequest?, item: Reminder) -> Bool {
        guard let request else { return false }
        return currentOccurrence(item, timestamp: request.content.userInfo["when"] as? Double)
            && request.content.body == item.title
    }

    static func authorized(_ status: UNAuthorizationStatus) -> Bool {
        status == .authorized || status == .provisional
    }

    static func shouldAsk(_ status: UNAuthorizationStatus, requested: Bool, hasTimedItem: Bool) -> Bool {
        status == .notDetermined && !requested && hasTimedItem
    }

    static func currentOccurrence(_ item: Reminder?, timestamp: Double?) -> Bool {
        guard let timestamp, let due = item?.notificationDate else { return false }
        return due.timeIntervalSince1970 == timestamp
    }

    static func railSummary(_ item: Reminder?, now: Date, language: AppLanguage = .chinese) -> String {
        guard let item else { return language("没有待办") }
        guard let due = item.due else { return language("下一件 · ") + item.title }
        let prefix = item.mode == .quiet ? "安静事项 · " : (due <= now ? "已到点 · " : "下一件 · ")
        return language(prefix) + Agenda.stamp(due, now: now, language: language) + " · " + item.title
    }

    static func shouldCancel(inFutureBatch: Bool, requestedAt: Double?, activeDue: Date?, now: Date) -> Bool {
        if inFutureBatch { return false }
        // A matching request that has reached its time may already be firing.
        guard let activeDue, activeDue <= now else { return true }
        return requestedAt != activeDue.timeIntervalSince1970
    }
}

struct DueQueue {
    var delivered: [String: Double] = [:]
    private(set) var ids: [UUID] = []
    var first: UUID? { ids.first }

    // Only acknowledged or completed occurrences should stay silent after relaunch.
    // An alert may still be waiting behind another when the user quits.
    var handledOccurrences: [String: Double] {
        var handled = delivered
        for id in ids { handled.removeValue(forKey: id.uuidString) }
        return handled
    }

    mutating func refresh(items: [Reminder], now: Date) {
        let all = Dictionary(uniqueKeysWithValues: items.map { ($0.id.uuidString, $0) })
        // Retain the handled time when an item is completed, so undoing completion
        // does not repeat the same alert. A changed time can fire again.
        delivered = delivered.filter { key, timestamp in
            guard let item = all[key], item.mode == .reminder, let date = item.due else { return false }
            return date.timeIntervalSince1970 == timestamp && date <= now
        }
        let due = items.filter { $0.notificationDate.map { $0 <= now } == true }
            .sorted {
                let lhs = $0.due ?? .distantFuture, rhs = $1.due ?? .distantFuture
                return lhs == rhs ? $0.id.uuidString < $1.id.uuidString : lhs < rhs
            }
        let active = Set(due.map(\.id))
        ids.removeAll { !active.contains($0) }
        for item in due {
            guard let date = item.due, delivered[item.id.uuidString] != date.timeIntervalSince1970 else { continue }
            delivered[item.id.uuidString] = date.timeIntervalSince1970
            if !ids.contains(item.id) { ids.append(item.id) }
        }
    }

    mutating func prioritize(_ item: Reminder) {
        guard let due = item.notificationDate else { return }
        delivered[item.id.uuidString] = due.timeIntervalSince1970
        ids.removeAll { $0 == item.id }
        ids.insert(item.id, at: 0)
    }

    mutating func dismiss() {
        if !ids.isEmpty { ids.removeFirst() }
    }
}

@MainActor
final class Desktop: NSObject, ObservableObject, NSApplicationDelegate, NSWindowDelegate, UNUserNotificationCenterDelegate {
    let store: ReminderStore
    private let defaults: UserDefaults

    init(store: ReminderStore? = nil, defaults: UserDefaults = .standard) {
        let resolvedStore = store ?? ReminderStore()
        self.store = resolvedStore
        self.defaults = defaults
        let initialLanguage = AppLanguage.initial(defaults: defaults, hasItems: !resolvedStore.items.isEmpty)
        self.language = initialLanguage
        defaults.set(initialLanguage.rawValue, forKey: AppLanguage.preferenceKey)
        self.placement = WindowPlacement(defaults: defaults)
        self.captureMode = defaults.string(forKey: "capture.mode").flatMap(CaptureMode.init(rawValue:)) ?? .reminder
        super.init()
    }

    @Published var language: AppLanguage {
        didSet {
            guard language != oldValue else { return }
            defaults.set(language.rawValue, forKey: AppLanguage.preferenceKey)
            guard let board else { return }
            board.title = language("ReTime · 桌面提醒")
            buildMenu()
            refreshRail()
            registerNotificationActions()
            syncSoon()
        }
    }
    @Published var opacity: Double = 0.83 {
        didSet { defaults.set(opacity, forKey: "desk.opacity"); applyStyle() }
    }
    @Published var captureMode: CaptureMode {
        didSet { defaults.set(captureMode.rawValue, forKey: "capture.mode") }
    }
    @Published var placement: WindowPlacement {
        didSet {
            defaults.set(placement.rawValue, forKey: "desk.placement")
            applyPlacement()
            updateFallback()
        }
    }
    @Published var compact = false {
        didSet {
            defaults.set(compact, forKey: "desk.compact")
            resizeBoard()
        }
    }
    @Published var side = "right" {
        didSet { defaults.set(side, forKey: "desk.side"); positionRail() }
    }
    @Published var notice: String?
    @Published private(set) var alertID: UUID?
    private var queue = DueQueue()
    private var toast: NSPanel?
    private var checkedPermissions = false
    private var ticks = 0
    @Published private(set) var notificationStatus = "尚未开启系统通知"

    private var board: BoardPanel?
    private var rail: NSPanel?
    private var railButton: EdgeButton?
    private var status: NSStatusItem?
    private var folded = false
    private var temporarilyRevealed = false
    private var subscription: AnyCancellable?
    private var wakeSubscription: AnyCancellable?
    private var displaySubscription: AnyCancellable?
    private var timer: Timer?
    private var syncing = false
    private var needsSync = false
    private var allowSystem = false
    private var authRequested = false
    private var requestingAuthorization = false
    private var pendingOpenID: UUID?
    private var planned: [String: Double] = [:]
    private let requestPrefix = "qishi.item."

    func applicationWillFinishLaunching(_ notification: Notification) {
        UNUserNotificationCenter.current().delegate = self
        registerNotificationActions()
    }

    private func registerNotificationActions() {
        let category = UNNotificationCategory(identifier: "qishi.reminder", actions: [
            UNNotificationAction(identifier: "qishi.done", title: language("标为完成"), options: []),
            UNNotificationAction(identifier: "qishi.later", title: language("10 分钟后提醒"), options: [])
        ], intentIdentifiers: [], options: [])
        UNUserNotificationCenter.current().setNotificationCategories([category])
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let savedOpacity = defaults.object(forKey: "desk.opacity") as? Double
        opacity = min(1, max(0.5, savedOpacity ?? 0.83))
        compact = defaults.bool(forKey: "desk.compact")
        side = defaults.string(forKey: "desk.side") == "left" ? "left" : "right"
        queue.delivered = defaults.dictionary(forKey: "desk.delivered") as? [String: Double] ?? [:]
        planned = defaults.dictionary(forKey: "desk.planned") as? [String: Double] ?? [:]
        buildWindows()
        buildMenu()
        if let id = pendingOpenID, let item = store.items.first(where: { $0.id == id }) {
            pendingOpenID = nil
            openNotification(item)
        } else if defaults.bool(forKey: "desk.folded") {
            fold()
        } else if placement == .bottom {
            board?.orderFront(nil)
        } else {
            reveal()
        }
        var eligible = Set(store.items.filter { $0.notificationDate != nil }.map(\.id))
        subscription = store.$items.dropFirst().sink { [weak self] updated in
            guard let self else { return }
            let next = Set(updated.filter { $0.notificationDate != nil }.map(\.id))
            let withdrawn = eligible.subtracting(next).map { self.requestPrefix + $0.uuidString }
            if !withdrawn.isEmpty {
                let center = UNUserNotificationCenter.current()
                center.removePendingNotificationRequests(withIdentifiers: withdrawn)
                center.removeDeliveredNotifications(withIdentifiers: withdrawn)
            }
            eligible = next
            // @Published sends before assigning items; use the committed collection for the queue.
            DispatchQueue.main.async { [weak self] in
                self?.checkDue()
                self?.syncSoon()
            }
        }
        wakeSubscription = NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification)
            .receive(on: DispatchQueue.main).sink { [weak self] _ in self?.syncSoon() }
        displaySubscription = NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification)
            .receive(on: DispatchQueue.main).sink { [weak self] _ in self?.applyStyle() }
        let clock = Timer(timeInterval: 5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.checkDue()
                self.ticks += 1
                if self.ticks % 12 == 0 { self.syncSoon() }
            }
        }
        RunLoop.main.add(clock, forMode: .common)
        timer = clock
        syncSoon()
    }

    private func buildWindows() {
        let visible = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let defaultFrame = NSRect(x: visible.maxX - 24 - DesktopLayout.width,
                                  y: visible.maxY - 28 - DesktopLayout.standardHeight,
                                  width: DesktopLayout.width, height: DesktopLayout.standardHeight)
        let remembered = defaults.string(forKey: "desk.frame").map(NSRectFromString) ?? defaultFrame
        let candidate = remembered.width > 0 && remembered.height > 0 && remembered.minX.isFinite && remembered.maxY.isFinite ? remembered : defaultFrame
        let screenBounds = screen(for: candidate)?.visibleFrame ?? visible
        let initialFrame = DesktopLayout.panel(anchoredAt: candidate, compact: compact, in: screenBounds)
        let window = BoardPanel(contentRect: initialFrame,
                                styleMask: [.borderless, .miniaturizable], backing: .buffered, defer: false)
        window.title = language("ReTime · 桌面提醒")
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.isMovableByWindowBackground = true
        let root = NSHostingView(rootView: BoardView(store: store, desktop: self).defaultAppStorage(defaults))
        if #available(macOS 13.0, *) { root.sizingOptions = [] }
        root.wantsLayer = true
        root.layer?.cornerRadius = 20
        root.layer?.masksToBounds = true
        window.contentView = root
        window.setFrame(initialFrame, display: false)
        window.delegate = self
        board = window
        applyPlacement()

        let tab = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        tab.isOpaque = false
        tab.backgroundColor = .clear
        tab.level = .floating
        tab.hasShadow = true
        tab.hidesOnDeactivate = false
        tab.isReleasedWhenClosed = false
        tab.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        let button = EdgeButton(title: "", target: self, action: #selector(reveal))
        button.bezelStyle = .regularSquare
        button.isBordered = false
        tab.contentView = button
        railButton = button
        rail = tab
        positionRail()
        applyStyle()
    }

    private func buildMenu() {
        let entry = status ?? NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        entry.button?.image = ReTimeBrand.mark
        entry.button?.setAccessibilityLabel(language("ReTime 提醒"))
        entry.button?.toolTip = language("ReTime · 桌面提醒")
        let menu = NSMenu()
        for (title, action, key) in [("展开提醒清单", #selector(reveal), ""), ("快速记一件", #selector(focusEntry), "n"),
                                      ("收起到屏幕边缘", #selector(fold), ""), ("将清单置顶", #selector(pinBoard), "")] {
            let item = menu.addItem(withTitle: language(title), action: action, keyEquivalent: key)
            item.target = self
        }
        menu.addItem(.separator())
        let quitItem = menu.addItem(withTitle: language("退出 ReTime"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quitItem.target = NSApp
        entry.menu = menu
        status = entry

        let main = NSMenu()
        let applicationItem = NSMenuItem(title: "ReTime", action: nil, keyEquivalent: "")
        let application = NSMenu(title: "ReTime")
        application.addItem(withTitle: language("桌面设置") + "…", action: #selector(showSettings), keyEquivalent: ",").target = self
        application.addItem(.separator())
        application.addItem(withTitle: language("隐藏 ReTime"), action: #selector(NSApplication.hide(_:)), keyEquivalent: "h").target = NSApp
        application.addItem(.separator())
        application.addItem(withTitle: language("退出 ReTime"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q").target = NSApp
        applicationItem.submenu = application
        main.addItem(applicationItem)

        let remindersItem = NSMenuItem(title: language("事项"), action: nil, keyEquivalent: "")
        let reminders = NSMenu(title: language("事项"))
        reminders.addItem(withTitle: language("快速记一件"), action: #selector(focusEntry), keyEquivalent: "n").target = self
        remindersItem.submenu = reminders
        main.addItem(remindersItem)

        let edit = NSMenu(title: language("编辑"))
        for (title, action, key) in [("剪切", "cut:", "x"), ("复制", "copy:", "c"), ("粘贴", "paste:", "v"), ("全选", "selectAll:", "a")] {
            edit.addItem(withTitle: language(title), action: NSSelectorFromString(action), keyEquivalent: key)
        }
        let editItem = NSMenuItem(title: language("编辑"), action: nil, keyEquivalent: "")
        editItem.submenu = edit
        main.addItem(editItem)

        let windowItem = NSMenuItem(title: language("窗口"), action: nil, keyEquivalent: "")
        let windowMenu = NSMenu(title: language("窗口"))
        let minimize = windowMenu.addItem(withTitle: language("最小化"), action: #selector(NSWindow.miniaturize(_:)), keyEquivalent: "m")
        minimize.target = board
        windowItem.submenu = windowMenu
        main.addItem(windowItem)
        NSApp.mainMenu = main
    }

    private func screen(for frame: NSRect) -> NSScreen? {
        let screens = NSScreen.screens
        let best = screens.max { lhs, rhs in
            let a = lhs.frame.intersection(frame), b = rhs.frame.intersection(frame)
            return a.width * a.height < b.width * b.height
        }
        return best?.frame.intersects(frame) == true ? best : NSScreen.main
    }

    private func applyStyle() {
        railButton?.surfaceOpacity = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency ? 1 : opacity
        board?.alphaValue = 1
    }

    func togglePlacement() {
        placement = placement == .bottom ? .top : .bottom
    }

    private func applyPlacement(temporaryReveal: Bool = false) {
        temporarilyRevealed = temporaryReveal && placement == .bottom
        let effective = temporarilyRevealed ? WindowPlacement.normal : placement
        var behavior: NSWindow.CollectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        // A desktop window remains in place when macOS shows the desktop.
        if effective == .bottom { behavior.insert(.stationary) }
        board?.collectionBehavior = behavior
        board?.level = effective.level
    }

    @objc private func pinBoard() {
        placement = .top
        reveal()
    }

    private func positionRail() {
        guard let frame = board?.frame, let bounds = screen(for: frame)?.visibleFrame else { return }
        rail?.setFrame(DesktopLayout.rail(board: frame, in: bounds, side: side), display: true)
        railButton?.side = side
        refreshRail()
    }

    @objc func fold() {
        guard let board else { return }
        applyPlacement()
        positionRail()
        rail?.orderFrontRegardless()
        board.orderOut(nil)
        folded = true
        defaults.set(true, forKey: "desk.folded")
        updateFallback()
    }

    @objc func reveal() {
        guard let board else { return }
        if NSApp.isHidden { NSApp.unhide(nil) }
        if board.isMiniaturized { board.deminiaturize(nil) }
        rail?.orderOut(nil)
        folded = false
        defaults.set(false, forKey: "desk.folded")
        // An explicit reveal must make quick entry and notification actions reachable,
        // even when another app completely covers the desktop layer.
        if placement == .bottom { applyPlacement(temporaryReveal: true) }
        NSApp.activate(ignoringOtherApps: true)
        board.makeKeyAndOrderFront(nil)
        toast?.orderOut(nil)
        refreshRail()
    }

    @objc private func focusEntry() {
        reveal()
        DispatchQueue.main.async { NotificationCenter.default.post(name: Notification.Name("Qishi.FocusEntry"), object: nil) }
    }

    @objc private func showSettings() {
        reveal()
        DispatchQueue.main.async { NotificationCenter.default.post(name: Notification.Name("ReTime.OpenSettings"), object: nil) }
    }

    func windowDidMove(_ notification: Notification) {
        if !folded, let frame = board?.frame { defaults.set(NSStringFromRect(frame), forKey: "desk.frame") }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        reveal()
        return true
    }

    private func resizeBoard() {
        guard let board, let bounds = screen(for: board.frame)?.visibleFrame else { return }
        let frame = DesktopLayout.panel(anchoredAt: board.frame, compact: compact, in: bounds)
        board.setFrame(frame, display: true)
        defaults.set(NSStringFromRect(frame), forKey: "desk.frame")
        positionRail()
        updateFallback()
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        resizeBoard()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        if board != nil { syncSoon() }
    }

    func applicationDidResignActive(_ notification: Notification) {
        if temporarilyRevealed { applyPlacement() }
        updateFallback()
    }

    func setReminderNotifications() {
        Task { @MainActor in
            let center = UNUserNotificationCenter.current()
            let settings = await center.notificationSettings()
            if settings.authorizationStatus == .notDetermined {
                await requestPermission(center)
            } else if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
                NSWorkspace.shared.open(url)
            }
            syncSoon()
        }
    }

    private func requestPermission(_ center: UNUserNotificationCenter) async {
        guard !requestingAuthorization else { return }
        authRequested = true
        requestingAuthorization = true
        defer { requestingAuthorization = false }
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
    }

    private func syncSoon() {
        needsSync = true
        guard !syncing else { return }
        syncing = true
        Task { @MainActor in
            while needsSync {
                needsSync = false
                await synchronize()
            }
            syncing = false
        }
    }

    private func synchronize() async {
        let center = UNUserNotificationCenter.current()
        var settings = await center.notificationSettings()
        allowSystem = DesktopDelivery.authorized(settings.authorizationStatus)
        checkedPermissions = true
        if DesktopDelivery.shouldAsk(settings.authorizationStatus, requested: authRequested,
                                     hasTimedItem: store.items.contains { $0.notificationDate != nil }) {
            // The system prompt may be left open. Keep in-app delivery running while waiting.
            checkDue()
            await requestPermission(center)
            settings = await center.notificationSettings()
            allowSystem = DesktopDelivery.authorized(settings.authorizationStatus)
        }
        switch settings.authorizationStatus {
        case .authorized, .provisional:
            notificationStatus = settings.alertStyle == .none ? "通知已开启，横幅已关闭" : "系统通知已开启"
        case .denied:
            notificationStatus = "系统通知已关闭，运行时在应用内提醒"
        default:
            notificationStatus = "尚未开启系统通知"
        }
        let pending = await center.pendingNotificationRequests()
        let shown = await center.deliveredNotifications()
        let currentItems = store.items.filter { $0.notificationDate != nil }
        let byID = Dictionary(uniqueKeysWithValues: currentItems.map { ($0.id.uuidString, $0) })
        let outdated = shown.filter { note in
            let request = note.request
            guard request.identifier.hasPrefix(requestPrefix) else { return false }
            let id = String(request.identifier.dropFirst(requestPrefix.count))
            return byID[id] == nil || byID[id]?.due?.timeIntervalSince1970 != request.content.userInfo["when"] as? Double
        }
        center.removeDeliveredNotifications(withIdentifiers: outdated.map { $0.request.identifier })
        planned = planned.filter { key, timestamp in byID[key]?.due?.timeIntervalSince1970 == timestamp }
        let now = Date()
        let future = currentItems.filter { ($0.due ?? .distantPast) > now }.sorted { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
        let wanted = allowSystem ? Array(future.prefix(60)) : []
        let targetIDs = Set(wanted.map { requestPrefix + $0.id.uuidString })
        let owned = pending.filter { $0.identifier.hasPrefix(requestPrefix) }
        let obsolete = owned.filter { request in
            let itemID = String(request.identifier.dropFirst(requestPrefix.count))
            return DesktopDelivery.shouldCancel(inFutureBatch: targetIDs.contains(request.identifier),
                                                requestedAt: request.content.userInfo["when"] as? Double,
                                                activeDue: byID[itemID]?.due, now: now)
        }
        center.removePendingNotificationRequests(withIdentifiers: obsolete.map(\.identifier))
        for item in future where !targetIDs.contains(requestPrefix + item.id.uuidString) {
            planned.removeValue(forKey: item.id.uuidString)
        }
        let existing = Dictionary(uniqueKeysWithValues: owned.map { ($0.identifier, $0) })
        for item in wanted {
            guard let due = item.notificationDate, store.items.contains(item) else { continue }
            let id = item.id.uuidString, key = requestPrefix + id, timestamp = due.timeIntervalSince1970
            let matches = DesktopDelivery.matchesSchedule(existing[key], item: item)
            if matches && existing[key]?.content.title == language(DesktopDelivery.notificationTitle) {
                planned[id] = timestamp
                continue
            }
            let content = UNMutableNotificationContent()
            content.title = language(DesktopDelivery.notificationTitle)
            content.body = item.title
            content.sound = .default
            content.categoryIdentifier = "qishi.reminder"
            content.userInfo = ["when": timestamp]
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, due.timeIntervalSinceNow), repeats: false)
            do {
                try await center.add(UNNotificationRequest(identifier: key, content: content, trigger: trigger))
                // A pending write can finish after the user switched this item to quiet.
                guard store.items.first(where: { $0.id == item.id })?.notificationDate == due else {
                    center.removePendingNotificationRequests(withIdentifiers: [key])
                    center.removeDeliveredNotifications(withIdentifiers: [key])
                    planned.removeValue(forKey: id)
                    continue
                }
                planned[id] = timestamp
            } catch {
                // A name-only refresh can be retried while the existing schedule stays live.
                if matches { planned[id] = timestamp; continue }
                if existing[key] != nil { center.removePendingNotificationRequests(withIdentifiers: [key]) }
                planned.removeValue(forKey: id)
                notificationStatus = "部分事项将在运行时提醒"
            }
        }
        defaults.set(planned, forKey: "desk.planned")
        checkDue()
    }

    private func checkDue() {
        guard checkedPermissions else { return }
        let previous = queue
        queue.refresh(items: store.items, now: Date())
        if previous.ids != queue.ids || previous.delivered != queue.delivered { persistHandledAlerts() }
        if alertID != queue.first { alertID = queue.first }
        updateFallback()
    }

    func dismissAlert() {
        queue.dismiss()
        persistHandledAlerts()
        alertID = queue.first
        updateFallback()
    }

    private func persistHandledAlerts() {
        defaults.set(queue.handledOccurrences, forKey: "desk.delivered")
    }

    private func refreshRail() {
        guard let railButton else { return }
        let focused = store.items.first { $0.id == alertID && $0.notificationDate != nil } ?? Agenda.ordered(store.items).first
        let summary = DesktopDelivery.railSummary(focused, now: Date(), language: language)
        railButton.language = language
        railButton.isDue = focused?.notificationDate.map { $0 <= Date() } ?? false
        let label = language("展开 ReTime · ") + summary
        if railButton.toolTip != label {
            railButton.toolTip = label
            railButton.setAccessibilityLabel(label)
            railButton.setAccessibilityHelp(language("点击展开提醒清单"))
        }
    }

    private func updateFallback() {
        refreshRail()
        guard let id = alertID, let item = store.items.first(where: { $0.id == id && $0.notificationDate != nil }),
              folded || board?.isMiniaturized == true ||
                  placement != .top && (!NSApp.isActive || board?.occlusionState.contains(.visible) == false),
              !allowSystem || planned[id.uuidString] != item.due?.timeIntervalSince1970,
              let frame = board?.frame, let bounds = screen(for: frame)?.visibleFrame else {
            toast?.orderOut(nil)
            return
        }
        let prompt: NSPanel
        if let toast { prompt = toast } else {
            prompt = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            prompt.isOpaque = false
            prompt.backgroundColor = .clear
            prompt.hasShadow = true
            prompt.hidesOnDeactivate = false
            prompt.level = .floating
            prompt.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
            let content = NSHostingView(rootView: DueToast(desktop: self, store: store))
            content.sizingOptions = []
            prompt.contentView = content
            toast = prompt
        }
        prompt.setFrame(DesktopLayout.toast(title: item.title, in: bounds, side: side), display: true)
        if !prompt.isVisible { prompt.orderFrontRegardless() }
    }

    func openAlertDetails(_ id: UUID) {
        guard let item = store.items.first(where: { $0.id == id }) else { return }
        openNotification(item, details: true)
    }

    private func openNotification(_ item: Reminder, details: Bool = false) {
        guard item.mode == .reminder else { return }
        guard board != nil else { pendingOpenID = item.id; return }
        reveal()
        if item.notificationDate.map({ $0 <= Date() }) == true {
            queue.prioritize(item)
            persistHandledAlerts()
            alertID = item.id
        }
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: Notification.Name("Qishi.OpenReminder"), object: item.id,
                                            userInfo: details ? ["details": true] : nil)
        }
    }

    private func reminder(for request: UNNotificationRequest) -> Reminder? {
        guard request.identifier.hasPrefix(requestPrefix),
              let id = UUID(uuidString: String(request.identifier.dropFirst(requestPrefix.count))) else { return nil }
        return store.items.first { $0.id == id }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        Task { @MainActor in
            let request = notification.request
            let current = DesktopDelivery.currentOccurrence(self.reminder(for: request), timestamp: request.content.userInfo["when"] as? Double)
            self.checkDue()
            completionHandler(current ? [.banner, .list, .sound] : [])
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        Task { @MainActor in
            defer { completionHandler() }
            let request = response.notification.request
            guard let item = reminder(for: request) else { return }
            let id = item.id
            if response.actionIdentifier == UNNotificationDefaultActionIdentifier {
                openNotification(item)
                return
            }
            guard DesktopDelivery.currentOccurrence(item, timestamp: request.content.userInfo["when"] as? Double) else { return }
            switch response.actionIdentifier {
            case "qishi.done": store.toggle(id)
            case "qishi.later": store.snooze(id, minutes: 10)
            default: break
            }
        }
    }
}

private struct DueToast: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    private var language: AppLanguage { desktop.language }
    @ObservedObject var desktop: Desktop
    @ObservedObject var store: ReminderStore
    var body: some View {
        if let id = desktop.alertID, let item = store.items.first(where: { $0.id == id && $0.notificationDate != nil }) {
            let graphite = Ink.foreground(opacity: desktop.opacity, secondary: false)
            let secondary = Ink.foreground(opacity: desktop.opacity, secondary: true)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: "bell.badge").accessibilityHidden(true)
                    Text(language.text("到点提醒", "Reminder due")).fontWeight(.semibold)
                    if let due = item.due { Text(Agenda.clock(due)).monospacedDigit() }
                    Spacer()
                    Button { desktop.dismissAlert() } label: {
                        Image(systemName: "xmark").frame(width: 22, height: 20).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel(language("关闭此提醒"))
                }
                Button { desktop.openAlertDetails(id) } label: {
                    Text(item.title).font(.system(size: 17, weight: .medium))
                        .lineLimit(2).truncationMode(.tail).frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).foregroundStyle(graphite).help(item.title)
                    .accessibilityLabel(language.text("打开事项「\(item.title)」", "Open “\(item.title)”"))
                HStack(spacing: 20) {
                    Button {
                        store.toggle(id)
                        if store.items.first(where: { $0.id == id })?.completedAt != nil { desktop.dismissAlert() }
                    } label: {
                        Label(language("完成"), systemImage: "checkmark.circle").frame(minHeight: 23).contentShape(Rectangle())
                    }
                    Button {
                        store.snooze(id, minutes: 10)
                        if store.items.first(where: { $0.id == id })?.due != item.due { desktop.dismissAlert() }
                    } label: {
                        Label(language("10 分钟后"), systemImage: "clock.arrow.circlepath").frame(minHeight: 23).contentShape(Rectangle())
                    }
                }.buttonStyle(.plain).fontWeight(.medium).foregroundStyle(graphite)
            }.padding(.horizontal, 13).padding(.vertical, 9)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .font(.system(size: 12)).foregroundStyle(secondary)
                .background(Ink.paper.opacity(reduceTransparency ? 1 : desktop.opacity))
                .clipShape(RoundedRectangle(cornerRadius: 15))
                .overlay { RoundedRectangle(cornerRadius: 15).strokeBorder(.white.opacity(0.52), lineWidth: 1).allowsHitTesting(false) }
                .environment(\.colorScheme, .light).environment(\.locale, language.locale)
        }
    }
}

#if !DESKTOP_CHECKS
@main
struct ReTimeApp {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = Desktop()
        app.setActivationPolicy(.regular)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
#endif
