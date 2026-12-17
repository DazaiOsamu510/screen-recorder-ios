import Foundation

struct RecordingFile: Identifiable {
    let url: URL
    let size: Int64
    let date: Date

    var id: String { url.path }

    var sizeText: String {
        ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }
}

@MainActor
final class RecordingStore: ObservableObject {
    @Published private(set) var files: [RecordingFile] = []

    func reload() {
        let root = SharedConfig.recordingsURL
        var found: [RecordingFile] = []
        if let enumerator = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: [.fileSizeKey, .creationDateKey]
        ) {
            for case let url as URL in enumerator where url.pathExtension.lowercased() == "mov" {
                let values = try? url.resourceValues(forKeys: [.fileSizeKey, .creationDateKey])
                found.append(RecordingFile(
                    url: url,
                    size: Int64(values?.fileSize ?? 0),
                    date: values?.creationDate ?? .distantPast
                ))
            }
        }
        files = found.sorted { $0.date > $1.date }
    }

    func delete(at offsets: IndexSet) {
        for index in offsets {
            try? FileManager.default.removeItem(at: files[index].url)
        }
        reload()
    }
}
