import os

/// 확인: /usr/bin/log show --last 5m --predicate 'subsystem == "local.dockguard.DockGuard"'
nonisolated enum Log {
    static let subsystem = "local.dockguard.DockGuard"
    static let app = Logger(subsystem: subsystem, category: "app")
    static let permission = Logger(subsystem: subsystem, category: "permission")
    static let tap = Logger(subsystem: subsystem, category: "tap")
}
