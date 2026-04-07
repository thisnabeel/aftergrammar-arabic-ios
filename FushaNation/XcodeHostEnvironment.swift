import Foundation

/// Detects Xcode SwiftUI Canvas / JIT preview (and playground-style agents), not a normal run.
enum XcodeHostEnvironment {
    static var isSwiftUIPreviewHost: Bool {
        let e = ProcessInfo.processInfo.environment
        return e["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
            || e["XCODE_RUNNING_FOR_PLAYGROUNDS"] == "1"
    }
}
