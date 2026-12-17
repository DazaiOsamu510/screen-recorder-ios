import AppIntents

/// ショートカット／アクションボタン／ロック画面ウィジェットから
/// 配信中にマーカーを打つためのIntent。
struct MarkMomentIntent: AppIntent {
    static var title: LocalizedStringResource = "画録マーカーを打つ"
    static var description = IntentDescription("現在の時刻を画録マーカーとして記録します。")

    func perform() async throws -> some IntentResult & ProvidesDialog {
        SharedConfig.appendMarker()
        return .result(dialog: "マーカーを記録しました")
    }
}

struct ScreenRecorderShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: MarkMomentIntent(),
            phrases: ["\(.applicationName)でマーカーを打つ"],
            shortTitle: "画録マーカー",
            systemImageName: "bookmark"
        )
    }
}
