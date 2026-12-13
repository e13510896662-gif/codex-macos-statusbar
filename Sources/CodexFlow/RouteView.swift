import AppKit
import FlowCore

final class RouteView: NSView {
    override var isFlipped: Bool { true }
    static let folder = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/ClaudeISP")
    static let file = folder.appendingPathComponent("menu.json")
    static let installed = FileManager.default.fileExists(atPath: file.path)
    private let icon = NSImageView()
    private let status = textLabel("", size: 12, weight: .medium)
    private let detail = textLabel("", size: 11, secondary: true)
    private let values = (0..<3).map { _ in textLabel("—", size: 12, weight: .medium) }
    private let check = NSButton(title: "复测", target: nil, action: nil)
    private let health = textLabel("", size: 11, secondary: true)
    private let pin = NSButton(checkboxWithTitle: "顶部状态条", target: nil, action: nil)
    private let small = NSButton(checkboxWithTitle: "仅图标", target: nil, action: nil)
    private let hide = NSButton(checkboxWithTitle: "隐藏线路", target: nil, action: nil)
    private let strip = NSPanel(contentRect: NSRect(x:0,y:0,width:168,height:30), styleMask:[.borderless,.nonactivatingPanel], backing:.buffered, defer:false)
    let stripButton = NSButton(title:"Claude", target:nil, action:nil)
    var indicator: String? { hide.state == .on ? nil : (small.state == .on ? "" : compact) }
    private var last = Date.distantPast
    private(set) var issue: String?
    var shieldColor: NSColor {
        switch ShieldState(issue: issue) {
        case .ready: return .systemGreen
        case .pending: return .systemYellow
        case .blocked: return .systemRed
        }
    }
    private(set) var summary = ""
    private(set) var compact = "待测"

    override init(frame: NSRect) {
        super.init(frame: frame)
        func add(_ v: NSView, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
            v.frame = NSRect(x: x, y: y, width: w, height: h)
            addSubview(v)
        }
        add(icon, 0, 10, 18, 18)
        add(textLabel("Claude 线路", size: 13, weight: .semibold), 23, 10, 84, 19)
        let logs = NSButton(title: "日志", target: self, action: #selector(showLog))
        check.target = self; check.action = #selector(recheck)
        let cleanup = NSButton(title: "清理", target: self, action: #selector(openCleanup))
        cleanup.toolTip = "在终端检查 Claude 缓存和日志，确认后才清理"
        let available = FileManager.default.fileExists(atPath: Self.folder.deletingLastPathComponent()
            .appendingPathComponent("ClaudeCleanup/scripts/claude_cleanup.py").path)
        var actions = available ? [cleanup,logs,check] : [logs,check]
        if FileManager.default.fileExists(atPath: Self.folder.appendingPathComponent("LineTest.command").path) {
            let speed = NSButton(title:"测速", target:self, action:#selector(testLines))
            speed.toolTip = "对比美国01–10 到住宅代理的连接，选择 Claude 专用中转"
            actions.insert(speed, at: 0)
        }
        for (i,b) in actions.enumerated() {
            b.bezelStyle = .rounded; b.controlSize = .small
            add(b, 300 - CGFloat(actions.count-i)*48, 7, 44, 24)
        }
        add(status, 0, 34, 296, 18)
        add(detail, 0, 54, 296, 16)
        for (i,host) in RouteSnapshot.hosts.enumerated() {
            let x = CGFloat(i)*101
            let label = textLabel(i == 0 ? "API" : host, size: 11, secondary: true)
            label.toolTip = host
            add(label, x, 76, 94, 16)
            add(values[i], x, 93, 94, 18)
        }
        add(health, 0, 116, 296, 17)
        for (i,title) in ["Claude", "FlClash", "凭据中心"].enumerated() {
            let b = NSButton(title:title, target:self, action:#selector(launch(_:)))
            b.controlSize = .small
            b.bezelStyle = .rounded
            add(b, CGFloat(i)*101, 139, 94, 26)
        }
        strip.level = .floating
        strip.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        strip.isOpaque = false
        strip.backgroundColor = .clear
        stripButton.frame = strip.contentView!.bounds
        strip.contentView?.addSubview(stripButton)
        if let screen = NSScreen.main {
            strip.setFrameTopLeftPoint(NSPoint(x:screen.visibleFrame.maxX-180,y:screen.visibleFrame.maxY-6))
        }
        for (i,b) in [small,pin,hide].enumerated() {
            b.target = self
            b.action = #selector(changeDisplay)
            b.font = .systemFont(ofSize:11)
            b.state = UserDefaults.standard.bool(forKey:"routeOption"+String(i)) ? .on : .off
            add(b, [0,85,205][i], 176, [81,115,91][i], 23)
        }
        hide.toolTip = "关闭菜单栏线路显示，保留后台保护。可在面板中重新开启。"
        changeDisplay()
    }
    @objc private func launch(_ sender: NSButton) {
        refresh()
        if sender.title == "Claude" && issue != nil {
            detail.stringValue = "保护未就绪，请先检查 FlClash 和线路状态"
            return
        }
        let url = URL(fileURLWithPath:"/Applications/").appendingPathComponent(sender.title+".app")
        if !NSWorkspace.shared.open(url) { detail.stringValue = "无法打开 " + sender.title }
    }
    @objc private func changeDisplay() {
        if hide.state == .on { pin.state = .off }
        pin.isEnabled = hide.state == .off
        small.isEnabled = hide.state == .off
        for (i,b) in [small,pin,hide].enumerated() {
            UserDefaults.standard.set(b.state == .on, forKey:"routeOption"+String(i))
        }
        refresh()
        if pin.state == .on { strip.orderFrontRegardless() } else { strip.orderOut(nil) }
    }
    required init?(coder: NSCoder) { fatalError() }
    func refresh() {
        let data = try? Data(contentsOf: Self.file)
        let s = data.flatMap { try? JSONDecoder().decode(RouteSnapshot.self, from: $0) }
        let now = Date()
        issue = s == nil ? "无法读取检查状态" : s?.issue(at: now)
        let good = issue == nil
        status.stringValue = issue.map { "禁止运行 · " + $0 } ?? "可用 · 出口已验证"
        status.toolTip = status.stringValue
        status.textColor = good ? .labelColor : (ShieldState(issue:issue) == .pending ? .systemOrange : .systemRed)
        icon.image = NSImage(systemSymbolName: good ? "checkmark.shield.fill" : "exclamationmark.shield.fill", accessibilityDescription: status.stringValue)
        icon.contentTintColor = shieldColor
        let df = DateFormatter(); df.dateFormat = "HH:mm:ss"
        let time = s.map { df.string(from: Date(timeIntervalSince1970: $0.tested)) } ?? "—"
        detail.stringValue = good ? "HTTPS 新连接耗时 · \(time)" : (issue == "住宅分流未加载" ? "请在 FlClash 扩展中应用 ClaudeISP" : "请检查线路和保护日志")
        for (i,h) in RouteSnapshot.hosts.enumerated() {
            values[i].stringValue = good ? "\(s?.metrics[h] ?? 0) ms" : "—"
        }
        if let issue {
            compact = ShieldState(issue:issue) == .pending ? "待验证" : issue == "住宅分流未加载" ? "未接入" : (issue == "检查程序失联" ? "失联" : "异常")
        } else {
            let ms = s?.metrics[RouteSnapshot.hosts[0]] ?? 0
            compact = ms < 1000 ? "\(ms)ms" : String(format: "%.1fs", Double(ms) / 1000)
        }
        let checked = s.map { df.string(from:Date(timeIntervalSince1970:$0.checked)) } ?? "—"
        let live = abs(now.timeIntervalSince1970 - (s?.checked ?? 0)) <= 16
        health.stringValue = (live ? "后台运行中" : "检查失联") + " · 进程 " + String(s?.processes ?? 0) + " · 本机检查 " + checked
        stripButton.title = "Claude  ·  " + compact
        stripButton.image = icon.image
        stripButton.imagePosition = .imageLeading
        stripButton.imageScaling = .scaleProportionallyDown
        stripButton.contentTintColor = shieldColor
        summary = "Claude · " + status.stringValue + (good ? " · API " + values[0].stringValue : "")
        check.isEnabled = now.timeIntervalSince(last) > 10 && abs(now.timeIntervalSince1970 - (s?.checked ?? 0)) <= 16
        check.title = now.timeIntervalSince(last) > 10 ? "复测" : "已请求"
    }
    @objc private func recheck() {
        do {
            try Data().write(to: Self.folder.appendingPathComponent("refresh.request"), options: .atomic)
            last = Date(); refresh()
        } catch { status.stringValue = "无法提交复测请求" }
    }
    @objc private func testLines() {
        let command = Self.folder.appendingPathComponent("LineTest.command")
        guard let terminal = NSWorkspace.shared.urlForApplication(withBundleIdentifier:"com.apple.Terminal") else { return }
        NSWorkspace.shared.open([command], withApplicationAt:terminal, configuration:.init()) { [weak self] _, error in
            if error != nil {
                DispatchQueue.main.async { self?.detail.stringValue = "无法打开测速工具" }
            }
        }
    }
    @objc private func openCleanup() {
        guard let url = Bundle.main.url(forResource: "ClaudeCleanup", withExtension: "command"),
              let terminal = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") else {
            detail.stringValue = "无法找到清理工具或终端"
            return
        }
        NSWorkspace.shared.open([url], withApplicationAt: terminal, configuration: .init()) { [weak self] _, error in
            if error != nil {
                DispatchQueue.main.async { self?.detail.stringValue = "无法打开清理终端" }
            }
        }
    }
    @objc private func showLog() {
        NSWorkspace.shared.open(Self.folder.appendingPathComponent("guard.log"))
    }
}
