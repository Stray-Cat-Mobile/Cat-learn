// Port of src/utils/speech.ts and SpeechRecognition in src/views/ListeningView.tsx
// Evidence: apps/Cat-learn/src/utils/speech.ts, apps/Cat-learn/src/views/ListeningView.tsx

import Foundation
import Combine
#if canImport(AVFoundation)
import AVFoundation
#endif
#if canImport(Speech)
import Speech
#endif

public final class SpeechSynthesizerService: NSObject, ObservableObject {
    public static let shared = SpeechSynthesizerService()

    @Published public private(set) var isPlaying: Bool = false
    @Published public private(set) var playbackProgress: Double = 0.0
    @Published public private(set) var elapsedSeconds: Double = 0.0
    @Published public private(set) var estimatedDurationSeconds: Double = 0.0
    @Published public private(set) var activeUtteranceTag: String? = nil
    @Published public private(set) var lastError: String? = nil

    #if canImport(AVFoundation)
    private let synthesizer = AVSpeechSynthesizer()
    private weak var activeUtterance: AVSpeechUtterance?
    private var activeUtteranceTotalChars: Int = 0
    private var audioPlayer: AVAudioPlayer?
    #endif
    private var playbackTimer: Timer?
    private var speechStartedAt: Date?
    private var onCompleteHandler: (() -> Void)?
    private var playbackGeneration: UInt64 = 0
    private var activeElevenLabsTask: Task<Void, Never>?
    private var audioCache: [String: Data] = [:]
    private var audioCacheOrder: [String] = []

    private var elevenLabsAPIKey: String = ""
    private var elevenLabsVoiceId: String = ""
    private var elevenLabsModel: String = "eleven_multilingual_v2"

    private static let defaultElevenLabsVoices: [VoicePreset: String] = [
        .keiko: "EXAVITQu4vr4xnSDxMaL",
        .kenji: "pNInz6obpgDQGcFmaJgB",
        .haruka: "XB0fDUnXU5powFXDhCwa",
    ]

    private override init() {
        super.init()
        #if canImport(AVFoundation)
        synthesizer.delegate = self
        #endif
    }

    public static func previewSampleText(for track: TrackKey) -> String {
        switch track {
        case .jlpt:
            return "明日テストがあるので、今夜は寝るわけにはいかない。"
        case .toeic:
            return "In spite of the delay, all staff are supposed to join the three PM briefing."
        case .hsk:
            return "天气越来越冷了，请把窗户关上吧。"
        case .topik:
            return "비가 오는 바람에 오늘 소풍을 못 갔어요."
        }
    }

    public func previewSampleText(for track: TrackKey) -> String {
        Self.previewSampleText(for: track)
    }

    public func configureElevenLabs(apiKey: String, voiceId: String, model: String) {
        self.elevenLabsAPIKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        self.elevenLabsVoiceId = voiceId.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanModel = model.trimmingCharacters(in: .whitespacesAndNewlines)
        self.elevenLabsModel = cleanModel.isEmpty ? "eleven_multilingual_v2" : cleanModel
    }

    private func resolvedElevenLabsConfig() -> (apiKey: String, voiceId: String, model: String) {
        let key = elevenLabsAPIKey.isEmpty
            ? (UserDefaults.standard.string(forKey: "bunpro_elevenlabs_api_key") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            : elevenLabsAPIKey
        let voice = elevenLabsVoiceId.isEmpty
            ? (UserDefaults.standard.string(forKey: "bunpro_elevenlabs_voice_id") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            : elevenLabsVoiceId
        let rawModel = elevenLabsModel.isEmpty
            ? (UserDefaults.standard.string(forKey: "bunpro_elevenlabs_model") ?? "eleven_multilingual_v2")
            : elevenLabsModel
        let model = rawModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "eleven_multilingual_v2" : rawModel
        return (key, voice, model)
    }

    // Port of speakUtterance (src/utils/speech.ts) with optional ElevenLabs neural TTS
    @discardableResult
    public func speak(
        _ text: String,
        lang: String,
        preset: VoicePreset = .keiko,
        rateOverride: Double? = nil,
        tag: String? = nil,
        onComplete: (() -> Void)? = nil
    ) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }

        stop()

        let gen = playbackGeneration
        let effectiveRate = rateOverride ?? (preset == .haruka ? 0.82 : 1.0)
        let estDuration = Self.estimateDurationSeconds(for: trimmed, lang: lang, rate: effectiveRate)

        onCompleteHandler = onComplete
        runOnMain {
            self.isPlaying = true
            self.playbackProgress = 0.0
            self.elapsedSeconds = 0.0
            self.estimatedDurationSeconds = estDuration
            self.activeUtteranceTag = tag
            self.lastError = nil
        }

        let cfg = resolvedElevenLabsConfig()
        if !cfg.apiKey.isEmpty {
            activeElevenLabsTask = Task { [weak self] in
                guard let self = self else { return }
                do {
                    let audioData = try await self.fetchElevenLabsAudio(
                        text: trimmed,
                        preset: preset,
                        apiKey: cfg.apiKey,
                        voiceIdOverride: cfg.voiceId,
                        model: cfg.model
                    )
                    guard !Task.isCancelled else { return }
                    await MainActor.run {
                        guard self.playbackGeneration == gen else { return }
                        if !self.playAudioData(audioData, preset: preset, rateOverride: rateOverride) {
                            let started = self.speakWithSystemSynthesizer(
                                trimmed,
                                lang: lang,
                                preset: preset,
                                rateOverride: rateOverride
                            )
                            if !started {
                                self.lastError = "Audio playback unavailable."
                                self.resetPlaybackState(clearError: false)
                            }
                        }
                    }
                } catch {
                    guard !Task.isCancelled else { return }
                    await MainActor.run {
                        guard self.playbackGeneration == gen else { return }
                        let started = self.speakWithSystemSynthesizer(
                            trimmed,
                            lang: lang,
                            preset: preset,
                            rateOverride: rateOverride
                        )
                        if !started {
                            self.lastError = error.localizedDescription
                            self.resetPlaybackState(clearError: false)
                        }
                    }
                }
            }
            return true
        }

        let started = speakWithSystemSynthesizer(trimmed, lang: lang, preset: preset, rateOverride: rateOverride)
        if !started {
            runOnMain {
                self.lastError = "Speech synthesis unavailable."
            }
            resetPlaybackState(clearError: false)
        }
        return started
    }

    public func testElevenLabs(
        text: String,
        preset: VoicePreset,
        apiKey: String,
        voiceId: String,
        model: String
    ) async -> Result<Void, Error> {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanKey.isEmpty else {
            let err = NSError(domain: "ElevenLabs", code: 400, userInfo: [
                NSLocalizedDescriptionKey: "Please enter an ElevenLabs API key first."
            ])
            await MainActor.run {
                self.lastError = err.localizedDescription
            }
            return .failure(err)
        }
        let gen: UInt64 = await MainActor.run {
            self.stop()
            self.isPlaying = true
            self.activeUtteranceTag = "elevenlabs-preview"
            self.lastError = nil
            return self.playbackGeneration
        }
        do {
            let data = try await fetchElevenLabsAudio(
                text: trimmed.isEmpty ? "Welcome to Cat Learn voice preview." : trimmed,
                preset: preset,
                apiKey: cleanKey,
                voiceIdOverride: voiceId.trimmingCharacters(in: .whitespacesAndNewlines),
                model: model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "eleven_multilingual_v2" : model
            )
            await MainActor.run {
                guard self.playbackGeneration == gen else { return }
                if !self.playAudioData(data, preset: preset, rateOverride: nil) {
                    self.lastError = "Could not start ElevenLabs audio playback."
                    self.resetPlaybackState(clearError: false)
                }
            }
            return .success(())
        } catch {
            await MainActor.run {
                self.lastError = error.localizedDescription
                self.resetPlaybackState(clearError: false)
            }
            return .failure(error)
        }
    }

    private func fetchElevenLabsAudio(
        text: String,
        preset: VoicePreset,
        apiKey: String,
        voiceIdOverride: String,
        model: String
    ) async throws -> Data {
        let effectiveVoiceId = voiceIdOverride.isEmpty
            ? (Self.defaultElevenLabsVoices[preset] ?? "EXAVITQu4vr4xnSDxMaL")
            : voiceIdOverride
        let effectiveModel = model.isEmpty ? "eleven_multilingual_v2" : model
        let cacheKey = "\(effectiveVoiceId)|\(effectiveModel)|\(text)"
        if let cached = audioCache[cacheKey] {
            return cached
        }

        let encodedVoice = effectiveVoiceId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? effectiveVoiceId
        guard let url = URL(string: "https://api.elevenlabs.io/v1/text-to-speech/\(encodedVoice)") else {
            throw URLError(.badURL)
        }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 20
        req.setValue(apiKey, forHTTPHeaderField: "xi-api-key")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("audio/mpeg", forHTTPHeaderField: "Accept")

        let payload: [String: Any] = [
            "text": text,
            "model_id": effectiveModel,
            "voice_settings": [
                "stability": 0.5,
                "similarity_boost": 0.75,
            ],
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: req)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            let errBody = String(data: data, encoding: .utf8) ?? ""
            let msg = errBody.isEmpty ? "HTTP \(http.statusCode)" : "HTTP \(http.statusCode): \(errBody)"
            throw NSError(domain: "ElevenLabs", code: http.statusCode, userInfo: [
                NSLocalizedDescriptionKey: msg
            ])
        }

        if audioCacheOrder.count >= 25, let oldest = audioCacheOrder.first {
            audioCacheOrder.removeFirst()
            audioCache.removeValue(forKey: oldest)
        }
        audioCache[cacheKey] = data
        audioCacheOrder.append(cacheKey)
        return data
    }

    @discardableResult
    private func playAudioData(_ data: Data, preset: VoicePreset, rateOverride: Double?) -> Bool {
        #if canImport(AVFoundation)
        #if os(iOS)
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true)
        } catch {
            // Continue with default audio route
        }
        #endif
        do {
            let player = try AVAudioPlayer(data: data)
            player.delegate = self
            player.enableRate = true
            let rate = Float(rateOverride ?? (preset == .haruka ? 0.85 : 1.0))
            player.rate = min(2.0, max(0.5, rate))
            player.prepareToPlay()
            audioPlayer = player
            let started = player.play()
            if started {
                let dur = max(0.0, player.duration)
                runOnMain {
                    self.isPlaying = true
                    self.elapsedSeconds = 0.0
                    self.playbackProgress = 0.0
                    if dur > 0 {
                        self.estimatedDurationSeconds = dur
                    }
                    self.startProgressTimer(forAudioPlayer: true)
                }
            }
            return started
        } catch {
            return false
        }
        #else
        return false
        #endif
    }

    @discardableResult
    private func speakWithSystemSynthesizer(
        _ trimmed: String,
        lang: String,
        preset: VoicePreset,
        rateOverride: Double?
    ) -> Bool {
        #if canImport(AVFoundation)
        #if os(iOS)
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true)
        } catch {
            // Continue with default audio route if session activation is unavailable
        }
        #endif

        if synthesizer.isSpeaking {
            activeUtterance = nil
            synthesizer.stopSpeaking(at: .immediate)
        }

        let utterance = AVSpeechUtterance(string: trimmed)
        let effectiveLang = lang.isEmpty ? "ja-JP" : lang
        let langPrefix = effectiveLang.split(separator: "-").first.map(String.init)?.lowercased() ?? "ja"

        let matchingVoices = AVSpeechSynthesisVoice.speechVoices().filter {
            $0.language.lowercased().hasPrefix(langPrefix)
        }
        if !matchingVoices.isEmpty {
            if preset == .kenji {
                let male = matchingVoices.first {
                    let lower = $0.name.lowercased()
                    return lower.contains("male") || lower.contains("kenji") || lower.contains("otoya")
                        || lower.contains("david") || lower.contains("daniel") || lower.contains("aaron")
                }
                utterance.voice = male ?? matchingVoices.last
            } else {
                utterance.voice = matchingVoices.first
            }
        } else {
            utterance.voice = AVSpeechSynthesisVoice(language: effectiveLang)
        }

        // Map web SpeechSynthesis rate (0.82x..1.25x) cleanly to AVSpeechUtterance rate scale
        let webRate: Float
        if let rateOverride = rateOverride {
            webRate = Float(rateOverride)
        } else if preset == .haruka {
            webRate = 0.82
        } else {
            webRate = 1.0
        }
        let scaledRate = AVSpeechUtteranceDefaultSpeechRate * webRate
        utterance.rate = min(AVSpeechUtteranceMaximumSpeechRate, max(AVSpeechUtteranceMinimumSpeechRate, scaledRate))

        switch preset {
        case .kenji:
            utterance.pitchMultiplier = 0.88
        case .haruka:
            utterance.pitchMultiplier = 1.05
        case .keiko:
            utterance.pitchMultiplier = 1.0
        }

        activeUtterance = utterance
        activeUtteranceTotalChars = (trimmed as NSString).length
        let estDuration = Self.estimateDurationSeconds(for: trimmed, lang: effectiveLang, rate: Double(webRate))
        runOnMain {
            self.isPlaying = true
            self.playbackProgress = 0.0
            self.elapsedSeconds = 0.0
            self.estimatedDurationSeconds = estDuration
            self.speechStartedAt = Date()
            self.startProgressTimer(forAudioPlayer: false)
        }

        synthesizer.speak(utterance)
        return true
        #else
        return false
        #endif
    }

    public func stop() {
        playbackGeneration &+= 1
        activeElevenLabsTask?.cancel()
        activeElevenLabsTask = nil
        #if canImport(AVFoundation)
        activeUtterance = nil
        activeUtteranceTotalChars = 0
        if let player = audioPlayer {
            player.delegate = nil
            if player.isPlaying {
                player.stop()
            }
        }
        audioPlayer = nil
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        #endif
        resetPlaybackState(clearError: true)
    }

    private static func estimateDurationSeconds(for text: String, lang: String, rate: Double) -> Double {
        let prefix = lang.split(separator: "-").first.map(String.init)?.lowercased() ?? "ja"
        let secondsPerChar: Double = (prefix == "en") ? 0.075 : 0.16
        let safeRate = max(0.5, rate)
        return max(1.5, (Double(text.count) * secondsPerChar) / safeRate)
    }

    private func runOnMain(_ block: @escaping () -> Void) {
        if Thread.isMainThread {
            block()
        } else {
            DispatchQueue.main.async(execute: block)
        }
    }

    private func resetPlaybackState(clearError: Bool) {
        runOnMain {
            self.playbackTimer?.invalidate()
            self.playbackTimer = nil
            self.speechStartedAt = nil
            self.onCompleteHandler = nil
            self.isPlaying = false
            self.playbackProgress = 0.0
            self.elapsedSeconds = 0.0
            self.estimatedDurationSeconds = 0.0
            self.activeUtteranceTag = nil
            if clearError {
                self.lastError = nil
            }
        }
    }

    private func startProgressTimer(forAudioPlayer: Bool) {
        playbackTimer?.invalidate()
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            if forAudioPlayer {
                self.tickAudioPlayerProgress()
            } else {
                self.tickSystemSpeechElapsed()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        playbackTimer = timer
    }

    private func tickAudioPlayerProgress() {
        #if canImport(AVFoundation)
        guard let player = audioPlayer, player.isPlaying else { return }
        let dur = player.duration
        let cur = player.currentTime
        elapsedSeconds = max(0.0, cur)
        if dur > 0 {
            estimatedDurationSeconds = dur
            playbackProgress = min(1.0, max(0.0, cur / dur))
        }
        #endif
    }

    private func tickSystemSpeechElapsed() {
        guard isPlaying, let start = speechStartedAt else { return }
        elapsedSeconds = max(0.0, Date().timeIntervalSince(start))
    }
}

#if canImport(AVFoundation)
extension SpeechSynthesizerService: AVSpeechSynthesizerDelegate {
    public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        runOnMain {
            guard self.activeUtterance === utterance else { return }
            self.speechStartedAt = Date()
            self.isPlaying = true
            self.elapsedSeconds = 0.0
            self.playbackProgress = 0.0
        }
    }

    public func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        willSpeakRangeOfSpeechString characterRange: NSRange,
        utterance: AVSpeechUtterance
    ) {
        runOnMain {
            guard self.activeUtterance === utterance else { return }
            let totalChars = self.activeUtteranceTotalChars > 0
                ? self.activeUtteranceTotalChars
                : (utterance.speechString as NSString).length
            if totalChars > 0 {
                let spoken = characterRange.location + characterRange.length
                self.playbackProgress = min(1.0, max(0.0, Double(spoken) / Double(totalChars)))
            }
            if let start = self.speechStartedAt {
                self.elapsedSeconds = max(0.0, Date().timeIntervalSince(start))
            }
        }
    }

    public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        runOnMain {
            guard self.activeUtterance === utterance else { return }
            let complete = self.onCompleteHandler
            self.activeUtterance = nil
            self.activeUtteranceTotalChars = 0
            self.resetPlaybackState(clearError: true)
            complete?()
        }
    }

    public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        runOnMain {
            guard self.activeUtterance === utterance else { return }
            self.activeUtterance = nil
            self.activeUtteranceTotalChars = 0
            self.resetPlaybackState(clearError: true)
        }
    }
}

extension SpeechSynthesizerService: AVAudioPlayerDelegate {
    public func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        runOnMain {
            guard self.audioPlayer === player else { return }
            let complete = self.onCompleteHandler
            self.audioPlayer = nil
            if !flag {
                self.lastError = "Audio playback did not finish cleanly."
            }
            self.resetPlaybackState(clearError: flag)
            if flag {
                complete?()
            }
        }
    }

    public func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        runOnMain {
            guard self.audioPlayer === player else { return }
            self.audioPlayer = nil
            self.lastError = error?.localizedDescription ?? "Audio decode error."
            self.resetPlaybackState(clearError: false)
        }
    }
}
#endif

// Port of Web SpeechRecognition shadowing flow in src/views/ListeningView.tsx (L217-275)
public final class ShadowingSpeechRecorder: ObservableObject {
    @Published public var isRecording: Bool = false
    @Published public var lastTranscript: String = ""

    #if canImport(AVFoundation) && canImport(Speech) && os(iOS)
    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var speechRecognizer: SFSpeechRecognizer?
    #endif

    private var onComplete: ((String) -> Void)?

    public init() {}

    public func start(langCode: String, onComplete: @escaping (String) -> Void) {
        self.onComplete = onComplete
        self.lastTranscript = ""
        self.isRecording = true

        #if canImport(AVFoundation) && canImport(Speech) && os(iOS)
        SFSpeechRecognizer.requestAuthorization { [weak self] authStatus in
            DispatchQueue.main.async {
                guard let self = self else { return }
                guard authStatus == .authorized else {
                    // Fallback gracefully when simulator/device denies Speech authorization
                    return
                }
                AVAudioSession.sharedInstance().requestRecordPermission { [weak self] granted in
                    DispatchQueue.main.async {
                        guard let self = self else { return }
                        if granted {
                            self.beginRecognitionSession(langCode: langCode)
                        }
                    }
                }
            }
        }
        #endif
    }

    public func stop() {
        #if canImport(AVFoundation) && canImport(Speech) && os(iOS)
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionRequest = nil
        recognitionTask = nil
        #endif

        let wasRecording = isRecording
        isRecording = false
        if wasRecording {
            onComplete?(lastTranscript)
            onComplete = nil
        }
    }

    #if canImport(AVFoundation) && canImport(Speech) && os(iOS)
    private func beginRecognitionSession(langCode: String) {
        guard isRecording else { return }
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        recognitionTask?.cancel()
        recognitionTask = nil

        let recognizer = SFSpeechRecognizer(locale: Locale(identifier: langCode))
        guard let recognizer = recognizer, recognizer.isAvailable else {
            return
        }
        self.speechRecognizer = recognizer

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .duckOthers])
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            self.recognitionRequest = request

            let inputNode = audioEngine.inputNode
            let recordingFormat = inputNode.outputFormat(forBus: 0)
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
                request.append(buffer)
            }

            audioEngine.prepare()
            try audioEngine.start()

            recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    if let result = result {
                        self.lastTranscript = result.bestTranscription.formattedString
                        if result.isFinal {
                            let finalTxt = self.lastTranscript
                            self.finishActiveSession(transcript: finalTxt)
                        }
                    } else if error != nil {
                        self.finishActiveSession(transcript: self.lastTranscript)
                    }
                }
            }
        } catch {
            // Keep manual stop fallback active
        }
    }

    private func finishActiveSession(transcript: String) {
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        recognitionRequest = nil
        recognitionTask = nil
        if isRecording {
            isRecording = false
            onComplete?(transcript)
            onComplete = nil
        }
    }
    #endif
}
