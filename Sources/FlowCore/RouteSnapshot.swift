import Foundation

public struct RouteSnapshot: Decodable {
    public let checked: Double
    public let tested: Double
    public let reason: String
    public let exit: String
    public let metrics: [String: Int]
    public let processes: Int

    public func issue(at now: Date) -> String? {
        let seconds = now.timeIntervalSince1970
        if abs(seconds - checked) > 16 { return "检查程序失联" }
        if !reason.isEmpty { return reason }
        if !exit.isEmpty { return exit }
        if abs(seconds - tested) > 75 { return "出口检测已过期" }
        if !Self.hosts.allSatisfy({ (metrics[$0] ?? -1) > 0 }) { return "等待出口验证" }
        return nil
    }
    public static let hosts = ["api.anthropic.com", "claude.ai", "claude.com"]
}

public enum ShieldState {
    case ready, pending, blocked
    public init(issue: String?) {
        guard let issue else { self = .ready; return }
        self = ["正在验证出口", "等待出口验证", "无法验证住宅出口", "出口检测超时", "出口检测已过期"].contains(issue) ? .pending : .blocked
    }
}
