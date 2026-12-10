import Foundation

enum AppLanguage: String, CaseIterable {
    case chinese = "zh-Hans"
    case english = "en"

    static let preferenceKey = "ui.language"
    var locale: Locale { Locale(identifier: self == .chinese ? "zh_CN" : "en_US") }
    var name: String { self == .chinese ? "简体中文" : "English" }

    static func initial(defaults: UserDefaults, hasItems: Bool,
                        preferredLanguages: [String] = Locale.preferredLanguages) -> AppLanguage {
        if let id = defaults.string(forKey: preferenceKey), let saved = Self(rawValue: id) { return saved }
        let existingPreferences = defaults.dictionaryRepresentation().keys.contains {
            $0.hasPrefix("desk.") || $0 == "draft.capture" || $0 == "capture.mode"
        }
        if hasItems || existingPreferences { return .chinese }
        return preferredLanguages.first?.lowercased().hasPrefix("zh") == true ? .chinese : .english
    }

    func text(_ chinese: String, _ english: String) -> String { self == .chinese ? chinese : english }

    // Only pass application-owned labels and diagnostics here. Item titles and drafts are user content.
    func callAsFunction(_ source: String) -> String {
        self == .chinese ? source : Self.englishLabels[source] ?? source
    }

    private static let englishLabels = [
        "待办": "To Do",
        "已完成": "Done",
        "拖动窗口，双击收起": "Drag to move. Double-click to tuck away.",
        "展开完整清单": "Show full list",
        "切换为紧凑悬浮": "Switch to compact view",
        "桌面设置": "Desktop Settings",
        "将清单置顶": "Keep on top",
        "将清单置底": "Send to desktop",
        "窗口层级": "Window level",
        "置顶": "On top",
        "普通": "Normal",
        "置底": "Behind",
        "收起到屏幕边缘": "Tuck into screen edge",
        "按完成时间": "By completion time",
        "已添加事项": "Item added",
        "已更新事项": "Item updated",
        "暂无已完成事项": "No completed items yet",
        "暂无待办": "Nothing to do yet",
        "明天 09:30 开会": "Meeting tomorrow at 9:30 am",
        "试写「明天 09:30 开会」": "Try “Meeting tomorrow at 9:30 am”",
        "将这个例子填入输入框": "Use this example",
        "待办已清空": "All done",
        "查看已完成事项": "View completed items",
        "未定时": "No time",
        "完成时间 ": "Completed ",
        "更多操作": "More actions",
        "已到点": "Due now",
        "完成": "Done",
        "稍后 10 分钟": "Snooze 10 min",
        "知道了": "Dismiss",
        "编辑事项": "Edit item",
        "10 分钟后提醒": "Snooze for 10 minutes",
        "删除事项": "Delete item",
        "已删除事项": "Item deleted",
        "已恢复到待办": "Moved back to To Do",
        "关闭消息": "Dismiss message",
        " · 安静记录": " · Quiet",
        " 提醒": " · Reminder",
        "仅记录，不设提醒": "Untimed note",
        "撤销": "Undo",
        "已撤销": "Undone",
        "撤销刚才的操作 · ": "Undo last action · ",
        "选择日期和时间": "Choose date and time",
        "记一件事，可带时间": "Add an item, with or without a time",
        "输入时间和事项": "Enter an item and an optional time",
        "安静": "Quiet",
        "提醒": "Remind",
        "安静模式": "Quiet",
        "提醒模式": "Remind",
        "安静记录，到点不提醒。点击切换到提醒模式": "Save quietly. Click to enable reminders.",
        "识别时间后到点提醒。点击切换到安静模式": "Notify at the detected time. Click to switch to quiet mode.",
        "新事项模式": "New item mode",
        "添加事项（回车）": "Add item (Return)",
        "添加事项": "Add item",
        "已安静记录 · ": "Saved quietly · ",
        "已设提醒 · ": "Reminder set · ",
        "关闭编辑": "Close editor",
        "事项名称": "Item name",
        "事项模式": "Mode",
        "设置时间": "Set a time",
        "日期与时间": "Date and time",
        "保留事项时间，到点不提醒": "Keep the time without sending a notification.",
        "在所选时间提醒": "Notify at the selected time.",
        "取消": "Cancel",
        "保存": "Save",
        "保留原文，不设时间": "Keep the text without a time",
        "这条事项已不存在，请关闭编辑并查看最新清单。": "This item is no longer available. Close the editor to see the current list.",
        "macOS 已开启「降低透明度」": "Reduce Transparency is on in macOS.",
        "关闭设置": "Close settings",
        "紧凑悬浮": "Compact view",
        "背景不透明度": "Background opacity",
        "收起位置": "Screen edge",
        "左侧": "Left",
        "右侧": "Right",
        "到点提醒": "Reminders",
        "通知设置": "Notifications",
        "没有待办": "No pending items",
        "下一件 · ": "Up next · ",
        "安静事项 · ": "Quiet item · ",
        "已到点 · ": "Due now · ",
        "标为完成": "Mark as done",
        "ReTime · 桌面提醒": "ReTime · Desktop Reminders",
        "ReTime · 到点提醒": "ReTime · Reminder",
        "ReTime 提醒": "ReTime Reminders",
        "展开提醒清单": "Show reminder list",
        "快速记一件": "Quick add",
        "退出 ReTime": "Quit ReTime",
        "隐藏 ReTime": "Hide ReTime",
        "事项": "Items",
        "编辑": "Edit",
        "剪切": "Cut",
        "复制": "Copy",
        "粘贴": "Paste",
        "全选": "Select All",
        "窗口": "Window",
        "最小化": "Minimize",
        "尚未开启系统通知": "System notifications are not enabled.",
        "通知已开启，横幅已关闭": "Notifications are on. Banners are off.",
        "系统通知已开启": "System notifications are on.",
        "系统通知已关闭，运行时在应用内提醒": "System notifications are off. ReTime will alert you while it’s running.",
        "部分事项将在运行时提醒": "Some reminders will appear only while ReTime is running.",
        "展开 ReTime · ": "Open ReTime · ",
        "点击展开提醒清单": "Click to show the reminder list",
        "关闭此提醒": "Dismiss this reminder",
        "10 分钟后": "Snooze 10 min",
        "无法读取本机事项。请检查数据文件后重新打开 ReTime。": "Couldn’t read your items. Check the local data file and reopen ReTime.",
        "事项已在其他窗口更新。已读取最新内容，请再试一次。": "Items changed in another window. The latest list is loaded. Please try again.",
        "事项未能保存，请检查本机数据文件和磁盘空间后重试。": "Couldn’t save your items. Check the local data file and free disk space, then try again.",
        "有多个可能的时间，请保留一个，或点日历选择": "More than one time found. Keep one, or choose a time in the calendar.",
        "请在日期后补上时间，或点日历选择": "Add a time for that date, or use the calendar.",
        "日期不够明确，请点日历选择具体日期": "Choose a specific date in the calendar.",
        "还差事项名称，例如「开会」": "Add an item name, such as “Meeting”.",
        "日期超出了支持范围，请另选日期": "This date is out of range. Choose another date.",
        "时长超出了支持范围，请另选时间": "That duration is too long. Choose a different time.",
        "请输入大于零的时长": "Enter a duration greater than zero.",
        "请补全时间，例如 09:30 开会": "Finish entering the time, such as “Meeting at 9:30 am”.",
        "请检查时间，可写成 14:30 开会": "Check the time, such as “Meeting at 2:30 pm”.",
        "请检查月、日，或点日历选日期": "Check the month and day, or choose a date in the calendar.",
        "当地在夏令时切换时没有这个时刻，请另选时间": "That local time is skipped by daylight saving time. Choose a different time."
    ]
}
