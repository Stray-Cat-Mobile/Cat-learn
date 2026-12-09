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

public final class SpeechSynthesizerService: NSObject {
    public static let shared = SpeechSynthesizerService()

    #if canImport(AVFoundation)
    private let synthesizer = AVSpeechSynthesizer()
    #endif

    private override init() {
        super.init()
    }

    // Port of speakUtterance (src/utils/speech.ts L3-50)
    @discardableResult
    public func speak(
        _ text: String,
        lang: String,
        preset: VoicePreset = .keiko,
        rateOverride: Double? = nil
    ) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }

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

        synthesizer.speak(utterance)
        return true
        #else
        return false
        #endif
    }

    public func stop() {
        #if canImport(AVFoundation)
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        #endif
    }
}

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
