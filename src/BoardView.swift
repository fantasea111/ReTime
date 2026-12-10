import Combine
import SwiftUI

private enum ListTab: String, CaseIterable {
  case pending = "待办"
  case done = "已完成"
}
private struct Editing: Identifiable {
  let id = UUID()
  let item: Reminder?
  let title: String
  let due: Date?
}

struct BoardView: View {
  @ObservedObject var store: ReminderStore
  @ObservedObject var desktop: Desktop
  @State private var tab = ListTab.pending
  @AppStorage("draft.capture") private var draft = ""
  @State private var settings = false
  @State private var revealSavedID: UUID?
  @State private var editing: Editing?
  @State private var now = Date()
  @State private var feedback: [AppLanguage: String]?
  @State private var feedbackID = UUID()
  @State private var undoVersion: UInt64?
  @FocusState private var typing: Bool
  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
  private let timer = Timer.publish(every: 10, on: .main, in: .common).autoconnect()
  private var pending: [Reminder] { Agenda.ordered(store.items) }
  private var completed: [Reminder] {
    store.items.filter { $0.completedAt != nil }.sorted {
      ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast)
    }
  }
  private var alertItem: Reminder? {
    guard let id = desktop.alertID else { return nil }
    return store.items.first { $0.id == id && $0.notificationDate != nil }
  }
  private var visible: [Reminder] {
    tab == .done ? completed : pending
  }
  // With more desktop showing through, darken small type to preserve its contrast.
  private var boardText: Color { Ink.foreground(opacity: desktop.opacity, secondary: false) }
  private var secondaryText: Color { Ink.foreground(opacity: desktop.opacity, secondary: true) }
  private var language: AppLanguage { desktop.language }
  private var capture: Capture { Agenda.parse(draft, now: now) }

  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 5) {
        HStack(spacing: 5) {
          DialMark()
          Text("ReTime").font(.system(size: 15, weight: .semibold))
            .fixedSize(horizontal: true, vertical: false)
        }.accessibilityElement(children: .combine)
        Spacer().frame(width: 7)
        ForEach(ListTab.allCases, id: \.self) { section in
          let selected = tab == section
          Button {
            tab = section
          } label: {
            HStack(spacing: 4) {
              if section == .pending && tab == .done && alertItem != nil {
                Image(systemName: "bell.fill").font(.caption2)
              }
              Text(language(section.rawValue))
              Text(String(section == .pending ? pending.count : completed.count))
                .font(.system(size: 10, weight: .medium, design: .monospaced))
            }.font(.system(size: 12, weight: selected ? .semibold : .regular))
              .lineLimit(1).fixedSize(horizontal: true, vertical: false)
              .foregroundStyle(selected ? boardText : secondaryText)
              .padding(.horizontal, 4).frame(height: 32)
              .overlay(alignment: .bottom) {
                if selected { Capsule().fill(boardText).frame(height: 1.5) }
              }.contentShape(Rectangle())
          }.buttonStyle(.plain).accessibilityAddTraits(selected ? [.isSelected] : [])
            .accessibilityIdentifier(section == .pending ? "qishi.tab.pending" : "qishi.tab.done")
        }
        HeaderDragArea().frame(maxWidth: .infinity, maxHeight: 30).help(language("拖动窗口，双击收起"))
        ToolIcon(
          symbol: desktop.compact
            ? "arrow.up.left.and.arrow.down.right" : "arrow.down.right.and.arrow.up.left",
          label: desktop.compact ? language("展开完整清单") : language("切换为紧凑悬浮"), color: secondaryText
        ) {
          desktop.compact.toggle()
        }.accessibilityIdentifier("qishi.compact")
        ToolIcon(symbol: "slider.horizontal.3", label: language("桌面设置"), color: secondaryText) {
          settings.toggle()
        }
        .accessibilityIdentifier("qishi.settings")
        .popover(isPresented: $settings, arrowEdge: .bottom) {
          DeskSettings(desktop: desktop) { settings = false }
        }
        let placement = desktop.placement
        let placementAction = placement == .bottom ? language("将清单置顶") : language("将清单置底")
        ToolIcon(
          symbol: placement.symbol, label: language.text("当前\(placement.title)，点击\(placementAction)", "\(language(placement.title)). \(placementAction)"),
          color: secondaryText, action: desktop.togglePlacement
        )
        .accessibilityLabel(language("窗口层级")).accessibilityValue(language(placement.title))
        .accessibilityHint(placementAction).accessibilityIdentifier("qishi.placement")
        ToolIcon(
          symbol: desktop.side == "left" ? "sidebar.left" : "sidebar.right", label: language("收起到屏幕边缘"),
          color: secondaryText
        ) {
          desktop.fold()
        }.accessibilityIdentifier("qishi.fold")
      }.padding(.horizontal, 14).frame(height: desktop.compact ? 42 : 46)
      Rectangle().fill(Ink.line).frame(height: 0.5).padding(.horizontal, 16)
      ScrollViewReader { proxy in
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 0) {
            let listing = visible
            if tab == .done && !listing.isEmpty {
              Text(language("按完成时间")).font(.system(size: 10)).foregroundStyle(secondaryText)
                .padding(.horizontal, 18).padding(.top, 5)
            }
            ForEach(listing) { item in
              row(item, leading: tab == .pending && listing.first?.id == item.id).id(item.id)
            }
            if listing.isEmpty { emptyList }
          }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .onChange(of: desktop.alertID) { id in
          now = Date()
          if tab == .pending, let id { proxy.scrollTo(id, anchor: .top) }
        }
        .onChange(of: revealSavedID) { id in
          if let id { proxy.scrollTo(id) }
        }
        .onReceive(
          NotificationCenter.default.publisher(for: Notification.Name("Qishi.OpenReminder"))
        ) { note in
          guard let id = note.object as? UUID, let item = store.items.first(where: { $0.id == id })
          else { return }
          tab = item.completedAt == nil ? .pending : .done
          DispatchQueue.main.async { proxy.scrollTo(id, anchor: .center) }
          if note.userInfo?["details"] as? Bool == true || desktop.alertID != id { edit(item) }
        }
      }.frame(maxHeight: .infinity)
      composer
    }
    .foregroundStyle(boardText).tint(Ink.text)
    .background(Ink.paper.opacity(reduceTransparency ? 1 : desktop.opacity))
    .clipShape(RoundedRectangle(cornerRadius: 20))
    .overlay {
      RoundedRectangle(cornerRadius: 20).strokeBorder(Color.white.opacity(0.52), lineWidth: 1)
        .allowsHitTesting(false)
    }
    .environment(\.colorScheme, .light).environment(\.locale, language.locale)
    .onReceive(timer) { now = $0 }
    .onReceive(NotificationCenter.default.publisher(for: Notification.Name("Qishi.FocusEntry"))) {
      _ in
      guard editing == nil else { return }
      settings = false
      typing = true
    }
    .onReceive(NotificationCenter.default.publisher(for: Notification.Name("ReTime.OpenSettings"))) { _ in
      if editing == nil { settings = true }
    }
    .popover(item: $editing) { edit in
      EditorForm(
        desktop: desktop, item: edit.item, title: edit.title, due: edit.due, mode: edit.item?.mode ?? desktop.captureMode,
        submit: { title, due, mode in
          let ok: Bool
          if let id = edit.item?.id {
            ok = store.edit(id: id, title: title, due: due, mode: mode)
          } else {
            ok = store.add(title: title, due: due, mode: mode)
          }
          if ok {
            if edit.item == nil {
              desktop.captureMode = mode
              draft = ""
              tab = .pending
              revealSavedID = store.items.last?.id
            }
            toast(edit.item == nil ? "已添加事项" : "已更新事项", undo: true)
          }
          return ok
        }, close: { editing = nil })
    }
  }

  @ViewBuilder private var emptyList: some View {
    VStack(alignment: .leading, spacing: 9) {
      if tab == .done {
        Text(language("暂无已完成事项"))
      } else if completed.isEmpty {
        if draft.isEmpty {
          Text(language("暂无待办"))
          Button {
            draft = language("明天 09:30 开会")
            typing = true
          } label: {
            Label(language("试写「明天 09:30 开会」"), systemImage: "pencil")
          }.buttonStyle(.plain).font(.system(size: 12)).help(language("将这个例子填入输入框"))
            .accessibilityIdentifier("qishi.capture.example")
        }
      } else {
        Text(language("待办已清空"))
        Button(language("查看已完成事项")) { tab = .done }
          .buttonStyle(.plain).font(.system(size: 12))
      }
    }.font(.system(size: 14, weight: .medium)).foregroundStyle(secondaryText)
      .padding(.horizontal, 18).padding(.vertical, desktop.compact ? 12 : 20)
  }
  private func row(_ item: Reminder, leading: Bool) -> some View {
    let finished = item.completedAt
    let moment = finished ?? item.due
    let dueNow = item.notificationDate.map { $0 <= now } ?? false
    return VStack(spacing: 0) {
      HStack(spacing: 4) {
        Button {
          edit(item)
        } label: {
          HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
              if let moment {
                Text(Agenda.clock(moment))
                  .font(.system(size: 17, weight: leading ? .semibold : .regular, design: .rounded))
                  .monospacedDigit()
                HStack(spacing: 3) {
                  if finished == nil && item.mode == .quiet {
                    Image(systemName: item.mode.symbol).accessibilityHidden(true)
                  }
                  Text(leading && finished == nil && item.mode == .reminder
                       ? Agenda.focusTime(moment, now: now, language: language) : Agenda.day(moment, now: now, language: language))
                }
                .font(.system(size: 10, weight: .medium)).lineLimit(1).minimumScaleFactor(0.9)
                .foregroundStyle(secondaryText)
              } else {
                Text(language("未定时")).font(.system(size: 11)).foregroundStyle(secondaryText)
              }
            }.frame(width: 68, alignment: .leading)
            VStack(alignment: .leading, spacing: 3) {
              Text(item.title).font(.system(size: 14, weight: leading ? .semibold : .regular))
                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                .strikethrough(finished != nil)
            }
            Spacer(minLength: 0)
          }.frame(minHeight: 50).contentShape(Rectangle())
        }.buttonStyle(.plain).help(language.text("编辑「\(item.title)」", "Edit “\(item.title)”"))
          .accessibilityLabel(language.text("编辑「\(item.title)」", "Edit “\(item.title)”"))
          .accessibilityValue(
            moment.map { (finished != nil ? language("完成时间 ") : language(item.mode.title) + " ") + Agenda.stamp($0, now: now, language: language) }
              ?? language("未定时")
          )
          .accessibilityIdentifier("qishi.row.title.\(item.id.uuidString)")
        if !dueNow {
          CheckButton(
            done: finished != nil,
            label: finished == nil ? language.text("完成「\(item.title)」", "Complete “\(item.title)”") : language.text("恢复「\(item.title)」", "Restore “\(item.title)”")
          ) { toggle(item) }
          .accessibilityIdentifier("qishi.row.toggle.\(item.id.uuidString)")
        }
        Menu {
          actions(item)
        } label: {
          Image(systemName: "ellipsis").frame(width: 18, height: 28)
        }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help(language("更多操作"))
          .accessibilityLabel(language.text("「\(item.title)」的更多操作", "More actions for “\(item.title)”"))
      }
      if dueNow {
        HStack(spacing: 10) {
          Label(language("已到点"), systemImage: "bell.fill").fontWeight(.semibold)
          Spacer(minLength: 4)
          Button {
            toggle(item)
          } label: {
            Label(language("完成"), systemImage: "checkmark").fontWeight(.semibold)
          }.accessibilityLabel(language.text("完成「\(item.title)」", "Complete “\(item.title)”"))
            .accessibilityIdentifier("qishi.row.toggle.\(item.id.uuidString)")
          Button(language("稍后 10 分钟")) { snooze(item) }
            .accessibilityIdentifier("qishi.row.snooze.\(item.id.uuidString)")
          if desktop.alertID == item.id {
            Button(language("知道了")) { desktop.dismissAlert() }
              .accessibilityIdentifier("qishi.row.ack.\(item.id.uuidString)")
          }
        }.font(.system(size: 11)).buttonStyle(.plain)
          .padding(.bottom, 8)
      }
      Rectangle().fill(Ink.line).frame(height: 0.5)
    }.padding(.horizontal, 18).contextMenu { actions(item) }
  }

  @ViewBuilder private func actions(_ item: Reminder) -> some View {
    Button(language("编辑事项")) { edit(item) }
    if item.completedAt == nil && item.mode == .reminder { Button(language("10 分钟后提醒")) { snooze(item) } }
    Divider()
    Button(language("删除事项")) {
      store.remove(item.id)
      if store.errorMessage == nil { toast("已删除事项", undo: true) }
    }
  }
  private func edit(_ item: Reminder) {
    editing = Editing(item: item, title: item.title, due: item.due)
  }
  private func toggle(_ item: Reminder) {
    store.toggle(item.id)
    guard store.errorMessage == nil else { return }
    if desktop.alertID == item.id { desktop.dismissAlert() }
    toast(undo: true) { language in
      item.completedAt == nil
        ? language.text("已完成「\(item.title)」", "Completed “\(item.title)”")
        : language("已恢复到待办")
    }
  }
  private func snooze(_ item: Reminder) {
    store.snooze(item.id, minutes: 10)
    guard store.errorMessage == nil,
      let saved = store.items.first(where: { $0.id == item.id && $0.completedAt == nil }),
      let due = saved.due
    else { return }
    if desktop.alertID == item.id { desktop.dismissAlert() }
    let reference = Date()
    toast(undo: true) { language in
      let when = Agenda.stamp(due, now: reference, language: language)
      return language.text("\(when) 再提醒 · \(saved.title)", "Snoozed until \(when) · \(saved.title)")
    }
  }

  private var composer: some View {
    VStack(alignment: .leading, spacing: 8) {
      if let error = store.errorMessage {
        HStack {
          Text(language(error)).font(.caption)
          Spacer()
          ToolIcon(symbol: "xmark", label: language("关闭消息"), color: secondaryText) {
            store.errorMessage = nil
          }
        }
      } else if !draft.isEmpty || feedback != nil {
        HStack(spacing: 6) {
          if !draft.isEmpty {
            let parsed = capture
            Image(
              systemName: parsed.issue == nil
                ? (parsed.due == nil ? "list.bullet" : desktop.captureMode.symbol) : "exclamationmark.circle").accessibilityHidden(true)
            Text(
              parsed.issue.map { language($0) } ?? parsed.due.map {
                Agenda.stamp($0, now: now, language: language) + (desktop.captureMode == .quiet ? language(" · 安静记录") : language(" 提醒"))
              } ?? language("仅记录，不设提醒")
            )
            .lineLimit(parsed.issue == nil ? 1 : 2)
          } else if let info = feedback?[language] {
            Text(info).lineLimit(1).help(info).accessibilityLabel(info)
          }
          Spacer(minLength: 3)
          if let message = feedback?[language], let version = undoVersion,
            version == store.revision && store.canUndo
          {
            Button(language("撤销")) { if store.undo(ifRevision: version) { toast("已撤销", undo: false) } }
              .buttonStyle(.plain).fontWeight(.semibold).fixedSize()
              .help(language("撤销刚才的操作 · ") + message)
              .accessibilityIdentifier("qishi.undo")
          }
        }.font(.system(size: 11)).foregroundStyle(secondaryText)
      }
      HStack(spacing: 7) {
        Button {
          editing = Editing(
            item: nil, title: capture.due == nil ? draft : capture.title, due: capture.due)
        } label: {
          Image(systemName: "calendar.badge.plus").font(.system(size: 15)).frame(
            width: 24, height: 34)
        }
        .buttonStyle(.plain).foregroundStyle(secondaryText).help(language("选择日期和时间")).accessibilityLabel(
          language("选择日期和时间"))
          .accessibilityIdentifier("qishi.capture.calendar")
        ZStack(alignment: .leading) {
          if draft.isEmpty {
            Text(language("记一件事，可带时间")).foregroundStyle(secondaryText)
              .lineLimit(1).allowsHitTesting(false).accessibilityHidden(true)
          }
          TextField("", text: $draft).textFieldStyle(.plain)
            .focused($typing).onSubmit(add)
            .accessibilityLabel(language("输入时间和事项")).accessibilityIdentifier("qishi.capture.input")
            .onChange(of: draft) { _ in now = Date() }
        }.font(.system(size: 13))
        Button {
          desktop.captureMode = desktop.captureMode == .quiet ? .reminder : .quiet
        } label: {
          HStack(spacing: 4) {
            Image(systemName: desktop.captureMode.symbol).accessibilityHidden(true)
            Text(desktop.captureMode == .quiet ? language("安静") : language("提醒"))
          }.font(.system(size: 11)).fixedSize().frame(minHeight: 30).contentShape(Rectangle())
        }
        .buttonStyle(.plain).foregroundStyle(secondaryText)
        .help(desktop.captureMode == .quiet ? language("安静记录，到点不提醒。点击切换到提醒模式") : language("识别时间后到点提醒。点击切换到安静模式"))
        .accessibilityLabel(language("新事项模式")).accessibilityValue(language(desktop.captureMode.title))
        .accessibilityIdentifier("qishi.capture.mode")
        Button(action: add) {
          Image(systemName: "return").font(.system(size: 15, weight: .medium))
            .frame(width: 30, height: 32).contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(
          draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || capture.issue != nil
        )
        .help(language("添加事项（回车）")).accessibilityLabel(language("添加事项")).accessibilityIdentifier("qishi.capture.add")
      }.padding(.horizontal, 2).frame(height: 40)
        .overlay(alignment: .bottom) {
          Rectangle().fill(typing ? boardText : Ink.line).frame(height: typing ? 1.5 : 0.6)
            .allowsHitTesting(false)
        }
    }.padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 15)
  }
  private func add() {
    now = Date()
    let value = Agenda.parse(draft, now: now)
    guard value.issue == nil, store.add(title: value.title, due: value.due, mode: desktop.captureMode) else { return }
    draft = ""
    tab = .pending
    revealSavedID = store.items.last?.id
    typing = true
    toast(undo: true) { language in
      value.due.map {
        language(desktop.captureMode == .quiet ? "已安静记录 · " : "已设提醒 · ")
          + Agenda.stamp($0, now: now, language: language)
      } ?? language("已添加事项")
    }
  }
  private func toast(_ message: String, undo: Bool) {
    toast(undo: undo) { $0(message) }
  }
  private func toast(undo: Bool, render: (AppLanguage) -> String) {
    feedback = Dictionary(uniqueKeysWithValues: AppLanguage.allCases.map { ($0, render($0)) })
    undoVersion = undo ? store.revision : nil
    let id = UUID()
    feedbackID = id
    DispatchQueue.main.asyncAfter(deadline: .now() + 8) { if feedbackID == id { feedback = nil } }
  }
}
