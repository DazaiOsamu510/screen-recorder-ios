import Foundation

/// 本体アプリとBroadcast Extensionで共有する設定・保存先。
/// Bundle ID / App Group を変える場合はここだけ直せばよい（entitlements側も合わせること）。
enum SharedConfig {
    static let appGroupID = "group.jp.novellia.screenrecorder"

    /// サイドロード時に署名ツールがBundle IDへTeam ID等を付け足しても
    /// ピッカーが拡張を見つけられるよう、実行時のBundle IDから組み立てる。
    /// 本体プロセスでは本体ID + ".broadcast"、拡張プロセスでは自分自身。
    static var extensionBundleID: String {
        let bundleID = Bundle.main.bundleIdentifier ?? "jp.novellia.screenrecorder"
        return bundleID.hasSuffix(".broadcast") ? bundleID : bundleID + ".broadcast"
    }

    enum Key {
        static let bitrateMbps = "bitrateMbps"
        static let segmentMinutes = "segmentMinutes"
    }

    static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }

    static var bitrateMbps: Int {
        let value = defaults.integer(forKey: Key.bitrateMbps)
        return value == 0 ? 12 : value
    }

    /// 0 = 分割なし
    static var segmentMinutes: Int {
        if defaults.object(forKey: Key.segmentMinutes) == nil { return 10 }
        return defaults.integer(forKey: Key.segmentMinutes)
    }

    static var containerURL: URL {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
            ?? FileManager.default.temporaryDirectory
    }

    static var recordingsURL: URL {
        containerURL.appendingPathComponent("Recordings", isDirectory: true)
    }

    static var markersURL: URL {
        containerURL.appendingPathComponent("markers.txt")
    }

    /// 盛り上がった瞬間の時刻を1行追記する。録画セッションとは時刻で突き合わせる。
    static func appendMarker(date: Date = Date()) {
        let line = ISO8601DateFormatter().string(from: date) + "\n"
        if let handle = try? FileHandle(forWritingTo: markersURL) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: Data(line.utf8))
        } else {
            try? line.write(to: markersURL, atomically: true, encoding: .utf8)
        }
    }

    static func loadMarkers() -> [Date] {
        guard let text = try? String(contentsOf: markersURL, encoding: .utf8) else { return [] }
        let formatter = ISO8601DateFormatter()
        return text.split(separator: "\n").compactMap { formatter.date(from: String($0)) }
    }
}
