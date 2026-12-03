import SwiftUI

struct EditorTiming {
  private(set) var scheduled: Bool
  private(set) var date: Date
  private(set) var inferredTitle: String?
  private var allowsInference: Bool

  init(newItem: Bool, title: String, due: Date?) {
    allowsInference = newItem
    scheduled = due != nil || (newItem && Agenda.parse(title).issue == nil)
    let next = (floor(Date().timeIntervalSince1970 / 1800) + 1) * 1800
    date = due ?? Date(timeIntervalSince1970: next)
  }

  mutating func infer(from title: String) {
    guard allowsInference else { return }
    let candidate = Agenda.parse(title)
    if candidate.issue == nil, let due = candidate.due {
      date = due
      scheduled = true
      inferredTitle = candidate.title
    } else {
      if inferredTitle != nil || candidate.issue != nil { scheduled = false }
      inferredTitle = nil
    }
  }

  mutating func chooseTime(_ enabled: Bool, date: Date? = nil) {
    allowsInference = false
    inferredTitle = nil
    scheduled = enabled
    if let date { self.date = date }
  }
}

struct EditorForm: View {
  let item: Reminder?
  let submit: (String, Date?, CaptureMode) -> Bool
  let close: () -> Void
  @State private var title: String
  @State private var timing: EditorTiming
  @State private var mode: CaptureMode
  @FocusState private var focus: Bool
  init(
    item: Reminder?, title: String, due: Date?, mode: CaptureMode,
    submit: @escaping (String, Date?, CaptureMode) -> Bool,
    close: @escaping () -> Void
  ) {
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
        Text(item == nil ? "添加事项" : "编辑事项").font(.headline)
        Spacer()
        ToolIcon(symbol: "xmark", label: "关闭编辑", action: close)
      }
      TextField("事项名称", text: Binding(get: { title }, set: {
        title = $0
        timing.infer(from: $0)
      }), axis: .vertical)
        .lineLimit(1...6).textFieldStyle(.roundedBorder).focused($focus)
        .accessibilityLabel("事项名称")
        .onSubmit(save)
      Picker("事项模式", selection: $mode) {
        ForEach(CaptureMode.allCases, id: \.self) { Text($0.title).tag($0) }
      }.pickerStyle(.segmented)
      Toggle("设置时间", isOn: Binding(get: { timing.scheduled }, set: { timing.chooseTime($0) }))
      if timing.scheduled {
        DatePicker("日期与时间", selection: Binding(get: { timing.date }, set: {
          timing.chooseTime(true, date: $0)
        }), displayedComponents: [.date, .hourAndMinute])
          .datePickerStyle(.compact)
        Text(mode == .quiet ? "保留事项时间，到点不提醒" : "在所选时间提醒")
          .font(.caption).foregroundStyle(.secondary)
      }
      HStack {
        Spacer()
        Button("取消", action: close).keyboardShortcut(.cancelAction)
        Button("保存", action: save).keyboardShortcut(.defaultAction)
          .disabled(savedTitle.isEmpty)
      }
    }.padding(18).frame(width: 308).tint(Ink.text)
      .environment(\.locale, Agenda.locale).onAppear { focus = true }
  }
  private func save() {
    if submit(savedTitle, timing.scheduled ? timing.date : nil, mode) { close() }
  }
}

struct DeskSettings: View {
  @ObservedObject var desktop: Desktop
  let close: () -> Void
  var body: some View {
    VStack(alignment: .leading, spacing: 15) {
      HStack {
        Label("桌面设置", systemImage: "slider.horizontal.3").font(.headline)
        Spacer()
        ToolIcon(symbol: "xmark", label: "关闭设置", action: close)
      }
      Divider()
      Toggle("紧凑悬浮", isOn: $desktop.compact).toggleStyle(.switch)
      Picker("窗口层级", selection: $desktop.placement) {
        ForEach(WindowPlacement.allCases, id: \.self) { placement in
          Text(placement.title).tag(placement)
        }
      }.pickerStyle(.segmented)
      VStack(alignment: .leading, spacing: 6) {
        HStack {
          Text("背景不透明度")
          Spacer()
          Text("\(Int((desktop.opacity * 100).rounded()))%").monospacedDigit().foregroundStyle(
            .secondary)
        }
        Slider(value: $desktop.opacity, in: 0.5...1, step: 0.01).accessibilityLabel("背景不透明度")
      }
      Picker("收起位置", selection: $desktop.side) {
        Text("左侧").tag("left")
        Text("右侧").tag("right")
      }.pickerStyle(.segmented)
      Divider()
      HStack {
        VStack(alignment: .leading, spacing: 4) {
          Text("到点提醒").fontWeight(.medium)
          Text(desktop.notificationStatus).font(.caption).foregroundStyle(.secondary)
        }
        Spacer()
        Button("通知设置") { desktop.setReminderNotifications() }
      }
    }.font(.system(size: 13)).padding(18).frame(width: 288).tint(Ink.text)
  }
}
