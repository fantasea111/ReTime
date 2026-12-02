import SwiftUI

struct EditorForm: View {
  let item: Reminder?
  let submit: (String, Date?) -> Bool
  let close: () -> Void
  @State private var title: String
  @State private var scheduled: Bool
  @State private var date: Date
  @FocusState private var focus: Bool
  init(
    item: Reminder?, title: String, due: Date?, submit: @escaping (String, Date?) -> Bool,
    close: @escaping () -> Void
  ) {
    self.item = item
    self.submit = submit
    self.close = close
    _title = State(initialValue: title)
    _scheduled = State(initialValue: due != nil || item == nil)
    let next = (floor(Date().timeIntervalSince1970 / 1800) + 1) * 1800
    _date = State(initialValue: due ?? Date(timeIntervalSince1970: next))
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Text(item == nil ? "定时添加" : "编辑事项").font(.headline)
        Spacer()
        ToolIcon(symbol: "xmark", label: "关闭编辑", action: close)
      }
      TextField("事项名称", text: $title, axis: .vertical)
        .lineLimit(1...6).textFieldStyle(.roundedBorder).focused($focus)
        .accessibilityLabel("事项名称")
        .onSubmit(save)
      Toggle("设置提醒时间", isOn: $scheduled)
      if scheduled {
        DatePicker("日期与时间", selection: $date, displayedComponents: [.date, .hourAndMinute])
          .datePickerStyle(.compact)
      }
      HStack {
        Spacer()
        Button("取消", action: close).keyboardShortcut(.cancelAction)
        Button("保存", action: save).keyboardShortcut(.defaultAction)
          .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      }
    }.padding(18).frame(width: 308).tint(Ink.text)
      .environment(\.locale, Agenda.locale).onAppear { focus = true }
  }
  private func save() {
    if submit(title, scheduled ? date : nil) { close() }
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
