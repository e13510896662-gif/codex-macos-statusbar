import Foundation
import Testing
import FlowCore
@Test func routeStatusChecksFreshnessAndFailures() throws {
    let now = Date(timeIntervalSince1970: 1000)
    func issue(_ age: Int, reason: String = "", ms: Int = 800) throws -> String? {
        let data = try JSONSerialization.data(withJSONObject: [
            "checked":1000,"tested":1000-age,"reason":reason,"exit":"","processes":1,
            "metrics":Dictionary(uniqueKeysWithValues:RouteSnapshot.hosts.map { ($0,ms) })
        ])
        return try JSONDecoder().decode(RouteSnapshot.self, from:data).issue(at:now)
    }
    #expect(try issue(1) == nil)
    #expect(try issue(76) == "出口检测已过期")
    #expect(try issue(1, reason:"未加载") == "未加载")
    #expect(try issue(1, ms:-1) == "等待出口验证")
}

@Test func loggedQuotaOnlyAcceptsCodex() {
    var task = TaskState(id:"1",title:"")
    let line = #"{"timestamp":"2026-12-13T10:00:00Z","type":"event_msg","payload":{"type":"token_count","rate_limits":{"limit_id":"codex","primary":{"used_percent":5,"window_minutes":300}}}}"#
    task.consume(Data(line.replacingOccurrences(of:"codex",with:"other").utf8))
    #expect(task.localUsage == nil)
    task.consume(Data(line.utf8))
    #expect(task.localUsage?.windows.first?.percentText == "95%")
}

@Test func shieldRequiresVerifiedRoute() {
    #expect(ShieldState(issue:nil) == .ready)
    #expect(ShieldState(issue:"正在验证出口") == .pending)
    #expect(ShieldState(issue:"无法验证住宅出口") == .pending)
    #expect(ShieldState(issue:"检查程序失联") == .blocked)
    #expect(ShieldState(issue:"出口不符") == .blocked)
}
