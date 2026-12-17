import SwiftUI
import ReplayKit

struct ContentView: View {
    @StateObject private var store = RecordingStore()
    @AppStorage(SharedConfig.Key.bitrateMbps,
                store: UserDefaults(suiteName: SharedConfig.appGroupID))
    private var bitrateMbps: Int = 12
    @AppStorage(SharedConfig.Key.segmentMinutes,
                store: UserDefaults(suiteName: SharedConfig.appGroupID))
    private var segmentMinutes: Int = 10
    @State private var markerCount: Int = 0

    var body: some View {
        NavigationStack {
            List {
                Section("録画") {
                    HStack {
                        Text("録画開始")
                        Spacer()
                        BroadcastPickerView()
                            .frame(width: 44, height: 44)
                    }
                    Text("開始画面でマイクがオンになっているか確認すること。自分の声はマイク側トラックに入る。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button {
                        SharedConfig.appendMarker()
                        markerCount = SharedConfig.loadMarkers().count
                    } label: {
                        Label("今の瞬間にマーカー（計\(markerCount)件）", systemImage: "bookmark")
                    }
                }

                Section("画質・分割") {
                    Picker("ビットレート", selection: $bitrateMbps) {
                        Text("6 Mbps（1時間約2.7GB）").tag(6)
                        Text("12 Mbps（1時間約5.4GB）").tag(12)
                        Text("20 Mbps（1時間約9GB）").tag(20)
                    }
                    Picker("分割保存", selection: $segmentMinutes) {
                        Text("5分ごと").tag(5)
                        Text("10分ごと").tag(10)
                        Text("30分ごと").tag(30)
                        Text("分割なし").tag(0)
                    }
                    Text("解像度は端末そのまま、30fps、HEVC。音声はアプリ音とマイクを別トラックでAAC 48kHz・256kbps保存。設定は次の録画開始から反映される。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("録画ファイル") {
                    if store.files.isEmpty {
                        Text("まだ録画がありません")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(store.files) { file in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(file.url.lastPathComponent)
                                    .font(.subheadline)
                                Text("\(file.date.formatted(date: .abbreviated, time: .shortened)) ・ \(file.sizeText)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            ShareLink(item: file.url) {
                                Image(systemName: "square.and.arrow.up")
                            }
                        }
                    }
                    .onDelete { offsets in
                        store.delete(at: offsets)
                    }
                }
            }
            .navigationTitle("画録")
            .toolbar {
                Button {
                    store.reload()
                    markerCount = SharedConfig.loadMarkers().count
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
            }
            .onAppear {
                store.reload()
                markerCount = SharedConfig.loadMarkers().count
            }
        }
    }
}

/// システムのブロードキャスト開始ピッカー（マイクボタン付き）。
struct BroadcastPickerView: UIViewRepresentable {
    func makeUIView(context: Context) -> RPSystemBroadcastPickerView {
        let picker = RPSystemBroadcastPickerView(frame: CGRect(x: 0, y: 0, width: 44, height: 44))
        picker.preferredExtension = SharedConfig.extensionBundleID
        picker.showsMicrophoneButton = true
        return picker
    }

    func updateUIView(_ uiView: RPSystemBroadcastPickerView, context: Context) {}
}
