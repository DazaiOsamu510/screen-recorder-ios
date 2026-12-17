import ReplayKit
import AVFoundation
import CoreMedia
import CoreVideo
import VideoToolbox

/// ReplayKitから映像・アプリ音声・マイク音声を受け取り、
/// AVAssetWriterでHEVC/AACへその場でエンコードしてファイルへ書く。
///
/// 設計上の注意:
/// - Broadcast Extensionはメモリ上限が厳しいため、フレームを溜め込まず即書きする。
/// - 映像はピクセルバッファアダプタ経由、音声は2トラック（アプリ音 / マイク）に分ける。
/// - 一定時間ごとにファイルを分割し、異常終了時の全損を避ける。
final class SampleHandler: RPBroadcastSampleHandler {

    private var sessionDirectory: URL?
    private var segmentIndex = 0
    private var writer: AVAssetWriter?
    private var videoInput: AVAssetWriterInput?
    private var pixelAdaptor: AVAssetWriterInputPixelBufferAdaptor?
    private var appAudioInput: AVAssetWriterInput?
    private var micAudioInput: AVAssetWriterInput?
    private var segmentStartPTS: CMTime?
    private var videoSize: CGSize?
    private var pixelFormat: OSType = kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
    private var droppedVideoFrames = 0

    private var bitrateMbps: Int { SharedConfig.bitrateMbps }
    private var segmentSeconds: Double { Double(SharedConfig.segmentMinutes) * 60 }

    // MARK: - Broadcast lifecycle

    override func broadcastStarted(withSetupInfo setupInfo: [String: NSObject]?) {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let directory = SharedConfig.recordingsURL
            .appendingPathComponent(formatter.string(from: Date()), isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        sessionDirectory = directory
        segmentIndex = 0

        let sessionInfo: [String: Any] = [
            "startedAt": ISO8601DateFormatter().string(from: Date()),
            "bitrateMbps": bitrateMbps,
            "segmentMinutes": SharedConfig.segmentMinutes
        ]
        if let data = try? JSONSerialization.data(withJSONObject: sessionInfo, options: [.prettyPrinted]) {
            try? data.write(to: directory.appendingPathComponent("session.json"))
        }
    }

    override func broadcastPaused() {
        // タイムスタンプは実時間のまま進むため、再開後に空白として残る。
    }

    override func broadcastResumed() {}

    override func broadcastFinished() {
        finishCurrentSegment()
        sessionDirectory = nil
    }

    // MARK: - Sample buffers

    override func processSampleBuffer(_ sampleBuffer: CMSampleBuffer, with sampleBufferType: RPSampleBufferType) {
        switch sampleBufferType {
        case .video:
            handleVideo(sampleBuffer)
        case .audioApp:
            appendAudio(sampleBuffer, to: appAudioInput)
        case .audioMic:
            appendAudio(sampleBuffer, to: micAudioInput)
        @unknown default:
            break
        }
    }

    private func handleVideo(_ sampleBuffer: CMSampleBuffer) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)

        if writer == nil {
            videoSize = CGSize(
                width: CVPixelBufferGetWidth(pixelBuffer),
                height: CVPixelBufferGetHeight(pixelBuffer)
            )
            pixelFormat = CVPixelBufferGetPixelFormatType(pixelBuffer)
            startSegment(startPTS: pts)
        } else if segmentSeconds > 0,
                  let start = segmentStartPTS,
                  CMTimeGetSeconds(pts - start) >= segmentSeconds {
            finishCurrentSegment()
            segmentIndex += 1
            startSegment(startPTS: pts)
        }

        guard let videoInput, let pixelAdaptor else { return }
        if videoInput.isReadyForMoreMediaData {
            if !pixelAdaptor.append(pixelBuffer, withPresentationTime: pts) {
                droppedVideoFrames += 1
            }
        } else {
            droppedVideoFrames += 1
        }
    }

    private func appendAudio(_ sampleBuffer: CMSampleBuffer, to input: AVAssetWriterInput?) {
        guard let input, writer?.status == .writing else { return }
        let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
        if let start = segmentStartPTS, pts < start { return }
        if input.isReadyForMoreMediaData {
            input.append(sampleBuffer)
        }
    }

    // MARK: - Writer

    private func startSegment(startPTS: CMTime) {
        guard let sessionDirectory, let videoSize else { return }
        let fileURL = sessionDirectory.appendingPathComponent(
            String(format: "segment-%03d.mov", segmentIndex)
        )
        try? FileManager.default.removeItem(at: fileURL)

        do {
            let writer = try AVAssetWriter(outputURL: fileURL, fileType: .mov)

            let videoSettings: [String: Any] = [
                AVVideoCodecKey: AVVideoCodecType.hevc,
                AVVideoWidthKey: Int(videoSize.width),
                AVVideoHeightKey: Int(videoSize.height),
                AVVideoCompressionPropertiesKey: [
                    AVVideoAverageBitRateKey: bitrateMbps * 1_000_000,
                    AVVideoExpectedSourceFrameRateKey: 30,
                    AVVideoMaxKeyFrameIntervalKey: 60,
                    AVVideoProfileLevelKey: kVTProfileLevel_HEVC_Main_AutoLevel as String,
                    AVVideoAllowFrameReorderingKey: false
                ]
            ]
            let videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
            videoInput.expectsMediaDataInRealTime = true
            let adaptor = AVAssetWriterInputPixelBufferAdaptor(
                assetWriterInput: videoInput,
                sourcePixelBufferAttributes: [
                    kCVPixelBufferPixelFormatTypeKey as String: pixelFormat,
                    kCVPixelBufferWidthKey as String: Int(videoSize.width),
                    kCVPixelBufferHeightKey as String: Int(videoSize.height)
                ]
            )

            let audioSettings: [String: Any] = [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 48_000,
                AVNumberOfChannelsKey: 2,
                AVEncoderBitRateKey: 256_000
            ]
            let appAudioInput = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
            appAudioInput.expectsMediaDataInRealTime = true
            let micAudioInput = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
            micAudioInput.expectsMediaDataInRealTime = true

            for input in [videoInput, appAudioInput, micAudioInput] where writer.canAdd(input) {
                writer.add(input)
            }

            guard writer.startWriting() else {
                finishBroadcastWithError(writer.error ?? NSError(
                    domain: "ScreenRecorder", code: 1,
                    userInfo: [NSLocalizedDescriptionKey: "録画ファイルを開始できませんでした"]
                ))
                return
            }
            writer.startSession(atSourceTime: startPTS)

            self.writer = writer
            self.videoInput = videoInput
            self.pixelAdaptor = adaptor
            self.appAudioInput = appAudioInput
            self.micAudioInput = micAudioInput
            self.segmentStartPTS = startPTS
        } catch {
            finishBroadcastWithError(error)
        }
    }

    private func finishCurrentSegment() {
        guard let writer else { return }
        videoInput?.markAsFinished()
        appAudioInput?.markAsFinished()
        micAudioInput?.markAsFinished()

        let semaphore = DispatchSemaphore(value: 0)
        writer.finishWriting {
            semaphore.signal()
        }
        // 拡張プロセスが終了する前に書き込み完了を待つ（上限付き）。
        _ = semaphore.wait(timeout: .now() + 4)

        self.writer = nil
        videoInput = nil
        pixelAdaptor = nil
        appAudioInput = nil
        micAudioInput = nil
        segmentStartPTS = nil
    }
}
