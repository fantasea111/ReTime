import AppKit
import ApplicationServices
import ScreenCaptureKit
import SwiftUI

private struct SmokeFailure: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}

@main @MainActor
struct BoardSmoke {
    static func settle(_ seconds: Double = 0.25) {
        let until = Date().addingTimeInterval(seconds)
        while Date() < until {
            if let event = NSApp.nextEvent(matching: .any, until: .distantPast,
                                           inMode: .default, dequeue: true) { NSApp.sendEvent(event) }
            _ = RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.01))
        }
    }


    static func require(_ condition: @autoclosure () -> Bool, _ description: String) throws {
        guard condition() else { throw SmokeFailure(description) }
    }

    static func input(_ view: NSView) -> NSTextField? {
        if let field = view as? NSTextField, field.isEditable { return field }
        return view.subviews.lazy.compactMap(input).first
    }

    static func enter(_ text: String, in host: NSView, submit: Bool = true) throws {
        guard let field = input(host), let window = host.window else {
            throw SmokeFailure("没有找到原生输入框")
        }
        window.makeFirstResponder(field)
        field.selectText(nil)
        guard let editor = field.currentEditor() as? NSTextView else {
            throw SmokeFailure("输入框没有进入编辑状态")
        }
        editor.insertText(text, replacementRange: editor.selectedRange())
        settle()
        guard submit else { return }
        let submit = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                                      timestamp: ProcessInfo.processInfo.systemUptime,
                                      windowNumber: window.windowNumber, context: nil, characters: "\r",
                                      charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 36)!
        window.sendEvent(submit)
        settle()
    }

    static func screenshot(_ host: NSView, to url: URL) throws {
        host.layoutSubtreeIfNeeded()
        host.displayIfNeeded()
        let bounds = host.bounds
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(bounds.width * 2),
                                         pixelsHigh: Int(bounds.height * 2), bitsPerSample: 8,
                                         samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else { throw SmokeFailure("无法生成测试截图") }
        rep.size = bounds.size
        host.cacheDisplay(in: bounds, to: rep)
        guard let png = rep.representation(using: .png, properties: [:]) else {
            throw SmokeFailure("无法编码测试截图")
        }
        try png.write(to: url, options: .atomic)
    }


    static let windowTitle = "ReTime · 独立窗口测试"

    static func attribute(_ item: AXUIElement, _ key: String) -> AnyObject? {
        var result: AnyObject?
        guard AXUIElementCopyAttributeValue(item, key as CFString, &result) == .success else { return nil }
        return result
    }

    static func axWindow() throws -> AXUIElement {
        let local = AXUIElementCreateApplication(getpid())
        let windows = attribute(local, kAXWindowsAttribute) as? [AXUIElement] ?? []
        guard let target = windows.first(where: { attribute($0, kAXTitleAttribute) as? String == windowTitle }) else {
            throw SmokeFailure("未找到本进程的测试面板")
        }
        return target
    }

    static func descendants(_ element: AXUIElement) -> [AXUIElement] {
        let children = attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? []
        return [element] + children.flatMap(descendants)
    }

    static func lookup(_ id: String) throws -> AXUIElement {
        let nodes = descendants(try axWindow())
        guard let node = nodes.first(where: { attribute($0, kAXIdentifierAttribute) as? String == id }) else {
            let ids = nodes.compactMap { attribute($0, kAXIdentifierAttribute) as? String }
            throw SmokeFailure("控件 \(id) 不存在。窗口中的标识：\(ids)")
        }
        return node
    }

    static func press(_ id: String) throws {
        let result = AXUIElementPerformAction(try lookup(id), kAXPressAction as CFString)
        guard result == .success else { throw SmokeFailure("无法按下控件 \(id)：\(result.rawValue)") }
        settle()
    }

    static func exposedText() throws -> String {
        descendants(try axWindow()).flatMap { node in
            [kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute].compactMap { attribute(node, $0) as? String }
        }.joined(separator: " ")
    }

    static func frame(_ item: AXUIElement) throws -> CGRect {
        guard let origin = attribute(item, kAXPositionAttribute), CFGetTypeID(origin) == AXValueGetTypeID(),
              let size = attribute(item, kAXSizeAttribute), CFGetTypeID(size) == AXValueGetTypeID()
        else { throw SmokeFailure("控件缺少位置") }
        var point = CGPoint.zero, extent = CGSize.zero
        guard AXValueGetValue(origin as! AXValue, .cgPoint, &point),
              AXValueGetValue(size as! AXValue, .cgSize, &extent) else { throw SmokeFailure("控件位置无效") }
        return CGRect(origin: point, size: extent)
    }

    static func localFrame(_ id: String) throws -> CGRect {
        let reference = try frame(axWindow())
        return try frame(lookup(id)).offsetBy(dx: -reference.minX, dy: -reference.minY)
    }

    static func toggleID(_ item: Reminder) -> String { "qishi.row.toggle." + item.id.uuidString }
    static func titleID(_ item: Reminder) -> String { "qishi.row.title." + item.id.uuidString }

    static func contrast(_ image: NSBitmapImageRep, rect: CGRect) throws -> Double {
        let crop = rect.intersection(CGRect(x: 0, y: 0, width: image.pixelsWide, height: image.pixelsHigh))
        guard crop.width > 1 && crop.height > 1 else { throw SmokeFailure("空白的文字采样位置") }
        func linear(_ value: CGFloat) -> CGFloat {
            value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        var luminances: [CGFloat] = []
        for y in Int(crop.minY)..<Int(crop.maxY) {
            for x in Int(crop.minX)..<Int(crop.maxX) {
                guard let c = image.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                luminances.append(0.2126 * linear(c.redComponent) + 0.7152 * linear(c.greenComponent)
                                  + 0.0722 * linear(c.blueComponent))
            }
        }
        luminances.sort()
        guard !luminances.isEmpty else { throw SmokeFailure("未捕获到文字像素") }
        return Double((luminances[luminances.count * 95 / 100] + 0.05) / (luminances[luminances.count / 100] + 0.05))
    }

    static func checkNoGreenBlock(_ bitmap: NSBitmapImageRep) throws {
        guard let cgImage = bitmap.cgImage, let space = CGColorSpace(name: CGColorSpace.sRGB) else {
            throw SmokeFailure("无法获取窗口像素")
        }
        let width = cgImage.width, height = cgImage.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        try pixels.withUnsafeMutableBytes { bytes in
            guard let context = CGContext(data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: width * 4, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)
            else { throw SmokeFailure("无法解码视图截图") }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        var green = 0
        // Inspect every visible pixel in sRGB. No rendered fragment of the old green card or its accents should remain.
        for i in stride(from: 0, to: pixels.count, by: 4) {
            let r = Int(pixels[i]), g = Int(pixels[i + 1]), b = Int(pixels[i + 2]), a = Int(pixels[i + 3])
            if a > 64 && g * 2 < a && (g - r) * 255 > a * 14 && (g - b) * 255 > a * 6 {
                green += 1
            }
        }
        try require(green == 0, "在 \(width)×\(height) 画面识别到 \(green) 个深绿色像素")
    }

    static func save(_ image: CGImage, to url: URL) throws -> NSBitmapImageRep {
        let result = NSBitmapImageRep(cgImage: image)
        guard let data = result.representation(using: .png, properties: [:]) else { throw SmokeFailure("截图编码失败") }
        try data.write(to: url, options: .atomic)
        return result
    }

    @available(macOS 14.4, *)
    static func checkCompositing(_ window: NSWindow, directory: URL, opacity: Double,
                                 rowTitle: String) throws {
        guard let screen = window.screen else { throw SmokeFailure("没有测试显示器") }
        let backdrop = NSWindow(contentRect: window.frame, styleMask: .borderless, backing: .buffered, defer: false)
        backdrop.hasShadow = false; backdrop.ignoresMouseEvents = true; backdrop.isReleasedWhenClosed = false
        window.addChildWindow(backdrop, ordered: .below)
        backdrop.order(.below, relativeTo: window.windowNumber)
        defer { window.removeChildWindow(backdrop); backdrop.orderOut(nil) }
        var substrate: [CGFloat] = []
        let row = try localFrame(rowTitle), tab = try localFrame("qishi.tab.pending")
        let input = try localFrame("qishi.capture.input"), settings = try localFrame("qishi.settings")
        let compact = try localFrame("qishi.compact"), fold = try localFrame("qishi.fold")
        let placement = try localFrame("qishi.placement")
        let doneTab = try localFrame("qishi.tab.done")
        let size = window.frame.size
        let scale = CGAffineTransform(scaleX: 2, y: 2)
        for (name, background) in [("light", NSColor.white), ("dark", NSColor.black)] {
            backdrop.backgroundColor = background
            backdrop.display(); settle(0.2)
            var captured: Result<CGImage, Error>?
            Task { @MainActor in
                do {
                    // This API only vends content owned by this process, without screen recording permission.
                    let owned = try await SCShareableContent.currentProcess
                    let ids = [window.windowNumber, backdrop.windowNumber].map(CGWindowID.init)
                    let pair = owned.windows.filter { ids.contains($0.windowID) }
                    let displayID = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
                    guard pair.count == 2, let display = owned.displays.first(where: { $0.displayID == displayID }) else {
                        throw SmokeFailure("系统没有返回测试进程自己的两个窗口和显示器")
                    }
                    let filter = SCContentFilter(display: display, including: pair)
                    let config = SCStreamConfiguration()
                    config.width = Int(window.frame.width * 2); config.height = Int(window.frame.height * 2)
                    config.showsCursor = false
                    config.sourceRect = CGRect(x: window.frame.minX - screen.frame.minX, y: screen.frame.maxY - window.frame.maxY,
                                               width: window.frame.width, height: window.frame.height)
                    captured = .success(try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config))
                } catch { captured = .failure(error) }
            }
            let deadline = Date().addingTimeInterval(6)
            while captured == nil && Date() < deadline { settle(0.03) }
            guard let captured else { throw SmokeFailure("本进程窗口截图超时") }

            let image = try captured.get()
            let tag = String(Int((opacity * 100).rounded()))
            let bitmap = try save(image, to: directory.appendingPathComponent("preview-native-" + tag + "-" + name + ".png"))
            try checkNoGreenBlock(bitmap)
            // Read an unoccupied area near the side margin of the board.
            guard let surface = bitmap.colorAt(x: 9, y: Int(size.height * 1.20))?.usingColorSpace(.sRGB) else {
                throw SmokeFailure("缺少底板采样")
            }
            substrate.append(surface.redComponent)
            let emptySpots = [CGPoint(x: (doneTab.maxX + compact.minX) / 2, y: tab.midY), CGPoint(x: row.maxX - 7, y: row.midY),
                              CGPoint(x: input.maxX - 5, y: input.midY)]
            for point in emptySpots {
                guard let patch = bitmap.colorAt(x: Int(point.x * 2), y: Int(point.y * 2))?.usingColorSpace(.sRGB) else {
                    throw SmokeFailure("无法测量分区底色")
                }
                try require(abs(patch.redComponent - surface.redComponent) < 0.035, "标题栏、清单或输入栏出现独立色块")
            }
            let rowRatio = try contrast(bitmap, rect: row.applying(scale))
            // The time column sits at the leading edge of the actual accessibility frame;
            // its date is the secondary line under the clock. Omit the last divider pixels.
            let dayRect = CGRect(x: row.minX, y: row.midY + 3, width: min(47, row.width),
                                 height: max(6, row.height * 0.35))
            let dayRatio = try contrast(bitmap, rect: dayRect.applying(scale))
            let tabRatio = try contrast(bitmap, rect: tab.applying(scale))
            let hintRect = CGRect(x: input.minX + 3, y: input.midY - 7,
                                  width: min(138, input.width - 6), height: 14)
            let hintRatio = try contrast(bitmap, rect: hintRect.applying(scale))
            let tools = try [compact, settings, placement, fold].map { try contrast(bitmap, rect: $0.applying(scale)) }
            print(String(format: "%@%% %@: surface %.3f, row %.2f, day %.2f, tab %.2f, hint %.2f, compact %.2f, settings %.2f, placement %.2f, fold %.2f",
                         tag, name, surface.redComponent, rowRatio, dayRatio, tabRatio, hintRatio, tools[0], tools[1], tools[2], tools[3]))
            try require(min(rowRatio, dayRatio, tabRatio, hintRatio) >= 4.5, "文字在 " + tag + "% " + name + " 背景下对比不足")
            try require((tools.min() ?? 0) >= 3.0, "操作图标在 " + tag + "% " + name + " 背景下对比不足")
        }
        let delta = abs(substrate[0] - substrate[1])
        try require(opacity >= 0.999 ? delta < 0.025 : delta > 0.025, "底板实测透光与设置不符")
    }

    static func main() {
        do { try run() } catch { print("FAIL \(error)"); exit(1) }
    }

    static func run() throws {
        let directory = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "work/v2", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let fixture = FileManager.default.temporaryDirectory.appendingPathComponent("QishiBoard-" + UUID().uuidString)
        let store = ReminderStore(directory: fixture)
        defer { try? FileManager.default.removeItem(at: fixture) }
        let suite = "com.qishi.BoardSmoke." + UUID().uuidString
        let preferences = UserDefaults(suiteName: suite)!
        defer { preferences.removePersistentDomain(forName: suite) }
        try require(Bundle.main.bundleIdentifier != "com.qishi.desktopreminders", "需要以专用测试程序运行")
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory); app.finishLaunching()
        preferences.set(AppLanguage.chinese.rawValue, forKey: AppLanguage.preferenceKey)
        let desktop = Desktop(store: store, defaults: preferences)
        let size = NSSize(width: 396, height: 365)
        let window = NSPanel(contentRect: NSRect(origin: NSPoint(x: 55, y: 60), size: size),
                             styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.isOpaque = false; window.title = windowTitle; window.backgroundColor = .clear
        window.hidesOnDeactivate = false
        func attach() -> NSView {
            let view = NSHostingView(rootView: BoardView(store: store, desktop: desktop).defaultAppStorage(preferences))
            view.sizingOptions = []
            view.frame = NSRect(origin: .zero, size: window.frame.size)
            window.contentView = view
            return view
        }
        var host = attach()
        window.orderBack(nil)
        defer { window.orderOut(nil) }
        settle(0.5)
        func shot(_ suffix: String) throws {
            let url = directory.appendingPathComponent("preview-" + suffix + ".png")
            try screenshot(host, to: url)
            if let bitmap = NSBitmapImageRep(data: try Data(contentsOf: url)) { try checkNoGreenBlock(bitmap) }
        }
        try shot("empty")
        for id in ["qishi.tab.pending","qishi.tab.done","qishi.capture.add","qishi.settings","qishi.fold"] {
            _ = try lookup(id)
        }
        func checkPlacementButton() throws {
            let id = "qishi.placement"
            let button = try localFrame(id)
            let fold = try localFrame("qishi.fold")
            try require(host.bounds.contains(button) && button.maxX <= fold.minX, "层级按钮被裁切或挡住收起按钮")
            try press(id)
            try require(desktop.placement == .bottom, "首次点击层级按钮没有置底")
            let bottomButton = try lookup(id)
            try require(attribute(bottomButton, kAXValueAttribute) as? String == "置底", "层级按钮未读出置底状态")
            try press(id)
            try require(desktop.placement == .top, "再次点击层级按钮没有恢复置顶")
            let topButton = try lookup(id)
            try require(attribute(topButton, kAXValueAttribute) as? String == "置顶", "层级按钮未读出置顶状态")
        }
        try checkPlacementButton()
        try enter("09: 开会", in: host, submit: false)
        try press("qishi.capture.calendar")
        let blockedSave = try lookup("qishi.editor.save")
        try require(attribute(blockedSave, kAXEnabledAttribute) as? Bool == false, "未完成的时间仍可直接保存")
        try press("qishi.editor.cancel")
        try require(input(host)?.stringValue == "09: 开会" && store.items.isEmpty, "取消编辑丢失草稿或保存了半条事项")
        try press("qishi.capture.calendar")
        try press("qishi.editor.untimed")
        try press("qishi.editor.save")
        guard let plain = store.items.last, plain.title == "09: 开会", plain.due == nil else {
            throw SmokeFailure("明确选择仅记录后未保留原文或意外设置了提醒")
        }
        store.remove(plain.id)
        try press("qishi.capture.calendar")
        func putEditorTitle(_ text: String) throws {
            let field = try lookup("qishi.editor.title")
            _ = AXUIElementSetAttributeValue(field, kAXFocusedAttribute as CFString, kCFBooleanTrue)
            settle()
            guard let editor = NSApp.windows.first(where: { $0.isVisible && $0 != window && $0.firstResponder is NSTextView })?.firstResponder as? NSTextView else {
                throw SmokeFailure("编辑窗中的名称输入框未取得焦点")
            }
            editor.selectAll(nil)
            editor.insertText(text, replacementRange: editor.selectedRange())
            settle()
        }
        try putEditorTitle("明天下午三点汇报")
        try press("qishi.editor.scheduled")
        let cleanField = try lookup("qishi.editor.title")
        let displayed = attribute(cleanField, kAXValueAttribute) as? String
        try require(displayed == "汇报", "手动调整时间后标题应为「汇报」，实际为「\(displayed ?? "空")」")
        try putEditorTitle("汇报表")
        try press("qishi.editor.save")
        guard let amended = store.items.last, amended.title == "汇报表", amended.due == nil else {
            throw SmokeFailure("修改手选时间后继续编辑，保存的事项名称或时间错误")
        }
        store.remove(amended.id)
        try enter("明天 09:30 开会", in: host, submit: false)
        try shot("capture")
        try require(preferences.string(forKey: "draft.capture") == "明天 09:30 开会", "草稿没有写入独立偏好设置")
        try press("qishi.settings")
        func selectLanguage(_ language: AppLanguage) throws {
            let group = try lookup("qishi.settings.language")
            guard let option = descendants(group).first(where: {
                attribute($0, kAXDescriptionAttribute) as? String == language.name
            }), AXUIElementPerformAction(option, kAXPressAction as CFString) == .success else {
                throw SmokeFailure("Couldn’t select \(language.name) in Desktop Settings")
            }
            settle()
            try require(desktop.language == language && preferences.string(forKey: AppLanguage.preferenceKey) == language.rawValue,
                        "Language selection was not applied and saved")
        }
        try selectLanguage(.english)
        let englishDraft = try exposedText()
        try require(englishDraft.contains("Desktop Settings") && englishDraft.contains("Tomorrow"),
                    "Language switch did not update the open board and date preview")
        try require(input(host)?.stringValue == "明天 09:30 开会", "Language switch changed the draft")
        try require(englishDraft.contains("Background opacity"), "The open settings panel did not change language")
        try press("qishi.settings.close")
        try shot("english")
        try press("qishi.settings")
        try selectLanguage(.chinese)
        try press("qishi.settings.close")
        let chineseDraft = try exposedText()
        try require(chineseDraft.contains("桌面设置") && chineseDraft.contains("明天"), "Switching back did not update the board")
        host = attach(); settle()
        try require(input(host)?.stringValue == "明天 09:30 开会", "重建面板未找回草稿")
        try press("qishi.capture.add")
        guard let meeting = store.items.first, meeting.title == "开会" else { throw SmokeFailure("添加按钮未保存事项") }
        try press("qishi.capture.mode")
        try require(desktop.captureMode == .quiet && preferences.string(forKey: "capture.mode") == "quiet",
                    "安静模式没有写入新事项偏好")
        try enter("明天 10:30 整理资料", in: host, submit: false)
        let quietPreview = try exposedText()
        try require(quietPreview.contains("安静记录"), "输入预览未说明安静记录")
        try press("qishi.capture.add")
        guard let quietItem = store.items.last, quietItem.mode == .quiet && quietItem.due != nil
        else { throw SmokeFailure("安静事项没有保留时间和模式") }
        try press("qishi.capture.mode")
        try require(desktop.captureMode == .reminder && store.items.first?.notificationDate != nil
                    && store.items.last?.notificationDate == nil, "切换新事项模式影响已存事项")
        store.remove(quietItem.id)
        try enter("Review the plan tomorrow at 3 pm", in: host)
        guard let englishItem = store.items.last, englishItem.title == "Review the plan", let englishDue = englishItem.notificationDate
        else { throw SmokeFailure("English capture did not create a reminder in the Chinese interface") }
        try require(Calendar.current.isDateInTomorrow(englishDue) && Calendar.current.component(.hour, from: englishDue) == 15,
                    "English capture resolved to the wrong local time")
        store.remove(englishItem.id)
        print("PASS live language picker, open settings, draft, persisted preference, English capture in Chinese")
        try enter("明天 15:00 整理会议纪要", in: host)
        try enter("确认下次讨论的议题", in: host)
        try require(store.items.count == 3 && store.items[1].due != nil && store.items[2].due == nil, "输入并回车保存的事项有误")
        host = attach(); settle()
        try shot("populated")
        let names = try exposedText()
        try require(!names.contains("今日安排") && !names.contains("下一件"), "旧焦点卡文案仍在面板中")
        let meetingFrame = try localFrame(titleID(meeting)), secondFrame = try localFrame(titleID(store.items[1]))
        let tabFrame = try localFrame("qishi.tab.pending")
        try require(meetingFrame.minY >= tabFrame.minY && meetingFrame.minY - tabFrame.maxY < 60,
                    "待办和第一行间留有独立大区块")
        try require(abs(meetingFrame.height - secondFrame.height) < 16 && secondFrame.minY > meetingFrame.minY,
                    "前两条定时事项应置于同一级列表")
        print("PASS first and second rows share a list; no old card or deep green block")
        try enter("明天9:", in: host, submit: false)
        try press(toggleID(meeting))
        try require(store.items.first?.completedAt != nil, "普通行完成按钮无效")
        try press("qishi.undo")
        try require(store.items.first?.completedAt == nil, "撤销操作未恢复")
        try require(input(host)?.stringValue == "明天9:" && preferences.string(forKey: "draft.capture") == "明天9:",
                    "完成／撤销时未保留正在输入的草稿")
        if let field = input(host) {
            window.makeFirstResponder(field); field.selectText(nil)
            if let editor = field.currentEditor() as? NSTextView { editor.deleteBackward(nil); settle() }
        }
        try require(input(host)?.stringValue == "", "无法清理临时测试草稿")
        try press(toggleID(meeting))
        try press("qishi.tab.done")
        try shot("completed")
        try press(toggleID(meeting))
        try require(store.items.first?.completedAt == nil, "完成页没有恢复事项")
        try press("qishi.tab.pending")
        print("PASS AX controls, typed capture, draft persistence, Return, completion, undo and restore")
        host = attach(); settle()
        if #available(macOS 14.4, *) {
            let initialOpacity = desktop.opacity
            for opacity in [initialOpacity, 0.5, 1.0] {
                desktop.opacity = opacity; settle()
                let effectiveOpacity = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency ? 1 : opacity
                try checkCompositing(window, directory: directory, opacity: effectiveOpacity, rowTitle: titleID(meeting))
            }
            desktop.opacity = initialOpacity; settle()
        }
        let past = Date().addingTimeInterval(-60)
        try require(store.edit(id: meeting.id, title: meeting.title, due: past), "无法准备到点场景")
        settle(); try shot("due")
        let overdue = try exposedText()
        try require(overdue.contains("到点") || overdue.contains("到时") || overdue.contains("已到") || overdue.contains("逾期"),
                    "到点事项没有可访问的状态文案：\(overdue)")
        try press("qishi.row.snooze." + meeting.id.uuidString)
        let delay = store.items.first?.due?.timeIntervalSinceNow ?? 0
        try require((597...601).contains(delay), "点击稍后 10 分钟没有正确改期")
        let long = "与产品和研发团队逐条确认本周发布前仍待补充的会议结论与交付安排"
        try require(store.edit(id: meeting.id, title: long, due: meeting.due), "无法准备长标题场景")
        host = attach(); settle(); try shot("long")
        try press("qishi.compact")
        try require(desktop.compact, "点击标题栏紧凑按钮没有改变状态")
        window.setContentSize(NSSize(width: 396, height: 222))
        settle(); try shot("compact")
        try require(host.bounds.size == NSSize(width:396, height:222), "紧凑模式窗口尺寸错误")
        try checkPlacementButton()
        let row = try localFrame(titleID(meeting)), toggle = try localFrame(toggleID(meeting))
        try require(host.bounds.contains(row) && host.bounds.contains(toggle), "紧凑长标题行/操作超出窗口")
        try press(toggleID(meeting))
        try require(store.items.first?.completedAt != nil, "紧凑模式无法完成长标题事项")
        try enter("确认紧凑模式输入", in: host)
        try require(store.items.contains { $0.title == "确认紧凑模式输入" }, "紧凑模式回车无效")
        try press("qishi.compact")
        try require(!desktop.compact, "点击还原按钮没有恢复标准模式")
        window.setContentSize(size); settle()
        for index in 0..<12 {
            try require(store.add(title: "定位样例 \(index + 1)", due: nil), "准备滚动定位夹具失败")
        }
        let target = store.items[store.items.count - 5]
        try enter("在长清单中新建的事项", in: host)
        guard let added = store.items.last else { throw SmokeFailure("长清单的新事项未保存") }
        let addedFrame = try localFrame(titleID(added))
        let captureFrame = try localFrame("qishi.capture.input")
        try require(host.bounds.contains(addedFrame) && addedFrame.maxY <= captureFrame.minY,
                    "新保存的事项没有出现在长清单的可视区域")
        try press("qishi.tab.done")
        NotificationCenter.default.post(name: Notification.Name("Qishi.OpenReminder"), object: target.id)
        settle(0.6)
        let linkedFrame = try localFrame(titleID(target))
        try require(host.bounds.contains(linkedFrame), "从已完成页打开提醒没有把目标展示在窗口中")
        print("PASS native due snooze and open-notification routing across tabs to an offscreen reminder")
        print("PASS due, long title, compact actions; isolated store and defaults")
    }
}
