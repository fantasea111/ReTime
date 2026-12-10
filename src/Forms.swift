import SwiftUI

struct EditorTiming {
  private(set) var scheduled: Bool
  private(set) var date: Date
  private(set) var inferredTitle: String?
  private(set) var issue: String?
  private var allowsInference: Bool

  init(newItem: Bool, title: String, due: Date?) {
    allowsInference = newItem
    scheduled = due != nil || newItem
    let next = (floor(Date().timeIntervalSince1970 / 1800) + 1) * 1800
    date = due ?? Date(timeIntervalSince1970: next)
    if newItem, due == nil { infer(from: title) }
  }

  mutating func infer(from title: String) {
    guard allowsInference else {
      inferredTitle = nil
      return
    }
    let candidate = Agenda.parse(title)
    issue = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : candidate.issue
    if candidate.issue == nil, let due = candidate.due {
      date = due
      scheduled = true
      inferredTitle = candidate.title
    } else {
      if inferredTitle != nil || issue != nil { scheduled = false }
      inferredTitle = nil
    }
  }

  @discardableResult
  mutating func chooseTime(_ enabled: Bool, date: Date? = nil) -> String? {
    let cleanTitle = inferredTitle
    allowsInference = false
    inferredTitle = nil
    issue = nil
    scheduled = enabled
    if let date { self.date = date }
    return cleanTitle
  }
}

struct EditorForm: View {
  @ObservedObject var desktop: Desktop
  private var language: AppLanguage { desktop.language }
  let item: Reminder?
  let submit: (String, Date?, CaptureMode) -> Bool
  let close: () -> Void
  @State private var title: String
  @State private var timing: EditorTiming
  @State private var mode: CaptureMode
  @State private var saveError: String?
  @FocusState private var focus: Bool
  init(
    desktop: Desktop, item: Reminder?, title: String, due: Date?, mode: CaptureMode,
    submit: @escaping (String, Date?, CaptureMode) -> Bool,
    close: @escaping () -> Void
  ) {
    self.desktop = desktop
    self.item = item
    self.submit = submit
    self.close = close
    _title = State(initialValue: title)
    _mode = State(initialValue: mode)
    _timing = State(initialValue: EditorTiming(newItem: item == nil, title: title, due: due))
  }

  private var savedTitle: String {
    (timing.inferredTitle ?? title).trimmingCharacters(in: .whitespacesAndNewlines)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Text(item == nil ? language("添加事项") : language("编辑事项")).font(.headline)
        Spacer()
        ToolIcon(symbol: "xmark", label: language("关闭编辑"), action: close)
      }
      TextField(language("事项名称"), text: Binding(get: { title }, set: {
        title = $0
        saveError = nil
        timing.infer(from: $0)
      }), axis: .vertical)
        .lineLimit(1...6).textFieldStyle(.roundedBorder).focused($focus)
        .accessibilityLabel(language("事项名称"))
        .accessibilityIdentifier("qishi.editor.title")
        .onSubmit(save)
      Picker(language("事项模式"), selection: $mode) {
        ForEach(CaptureMode.allCases, id: \.self) { Text(language($0.title)).tag($0) }
      }.pickerStyle(.segmented)
      Toggle(language("设置时间"), isOn: Binding(get: { timing.scheduled }, set: { chooseTime($0) }))
        .accessibilityIdentifier("qishi.editor.scheduled")
      if timing.scheduled {
        DatePicker(language("日期与时间"), selection: Binding(get: { timing.date }, set: {
          chooseTime(true, date: $0)
        }), displayedComponents: [.date, .hourAndMinute])
          .datePickerStyle(.compact)
        Text(mode == .quiet ? language("保留事项时间，到点不提醒") : language("在所选时间提醒"))
          .font(.caption).foregroundStyle(.secondary)
      }
      if let issue = timing.issue {
        Text(language(issue)).font(.caption).foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
        Button(language("保留原文，不设时间")) { chooseTime(false) }
          .accessibilityIdentifier("qishi.editor.untimed")
      }
      if let saveError {
        Label(language(saveError), systemImage: "exclamationmark.circle")
          .font(.caption).fixedSize(horizontal: false, vertical: true)
      }
      HStack {
        Spacer()
        Button(language("取消"), action: close).keyboardShortcut(.cancelAction)
          .accessibilityIdentifier("qishi.editor.cancel")
        Button(language("保存"), action: save).keyboardShortcut(.defaultAction)
          .disabled(savedTitle.isEmpty || timing.issue != nil)
          .accessibilityIdentifier("qishi.editor.save")
      }
    }.padding(18).frame(width: 326).tint(Ink.text)
      .environment(\.locale, language.locale).onAppear { focus = true }
  }
  private func chooseTime(_ enabled: Bool, date: Date? = nil) {
    if let cleanTitle = timing.chooseTime(enabled, date: date) { title = cleanTitle }
  }
  private func save() {
    guard !savedTitle.isEmpty, timing.issue == nil else { return }
    if submit(savedTitle, timing.scheduled ? timing.date : nil, mode) { close() }
    else { saveError = desktop.store.errorMessage ?? "这条事项已不存在，请关闭编辑并查看最新清单。" }
  }
}

struct DeskSettings: View {
  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
  @ObservedObject var desktop: Desktop
  let close: () -> Void
  private var language: AppLanguage { desktop.language }
  var body: some View {
    VStack(alignment: .leading, spacing: 15) {
      HStack {
        Label(language("桌面设置"), systemImage: "slider.horizontal.3").font(.headline)
        Spacer()
        ToolIcon(symbol: "xmark", label: language("关闭设置"), action: close)
          .accessibilityIdentifier("qishi.settings.close")
      }
      Divider()
      Picker("语言 / Language", selection: $desktop.language) {
        ForEach(AppLanguage.allCases, id: \.self) { Text($0.name).tag($0) }
      }.pickerStyle(.segmented).accessibilityIdentifier("qishi.settings.language")
      Toggle(language("紧凑悬浮"), isOn: $desktop.compact).toggleStyle(.switch)
      Picker(language("窗口层级"), selection: $desktop.placement) {
        ForEach(WindowPlacement.allCases, id: \.self) { placement in
          Text(language(placement.title)).tag(placement)
        }
      }.pickerStyle(.segmented)
      VStack(alignment: .leading, spacing: 6) {
        HStack {
          Text(language("背景不透明度"))
          Spacer()
          Text("\(reduceTransparency ? 100 : Int((desktop.opacity * 100).rounded()))%").monospacedDigit().foregroundStyle(
            .secondary)
        }
        Slider(value: $desktop.opacity, in: 0.5...1, step: 0.01).accessibilityLabel(language("背景不透明度"))
          .disabled(reduceTransparency)
        if reduceTransparency {
          Text(language("macOS 已开启「降低透明度」")).font(.caption).foregroundStyle(.secondary)
        }
      }
      Picker(language("收起位置"), selection: $desktop.side) {
        Text(language("左侧")).tag("left")
        Text(language("右侧")).tag("right")
      }.pickerStyle(.segmented)
      Divider()
      HStack {
        VStack(alignment: .leading, spacing: 4) {
          Text(language("到点提醒")).fontWeight(.medium)
          Text(language(desktop.notificationStatus)).font(.caption).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        Spacer()
        Button(language("通知设置")) { desktop.setReminderNotifications() }.fixedSize()
      }
    }.font(.system(size: 13)).padding(18).frame(width: 310).tint(Ink.text)
      .environment(\.locale, language.locale)
  }
}
