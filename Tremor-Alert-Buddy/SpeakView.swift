import AVFoundation
import SwiftUI

struct SpeakView: View {
    private enum Field: Hashable {
        case input
        case addPhrase
    }

    @EnvironmentObject private var model: AppModel

    @State private var speech = SpeechEngine()
    @State private var text = ""
    @State private var newPhrase = ""
    @FocusState private var focusedField: Field?

    var body: some View {
        NavigationStack {
            ZStack {
                AppScreenBackground()

                List {
                    Section("Speak") {
                        TextEditor(text: $text)
                            .focused($focusedField, equals: .input)
                            .frame(minHeight: 120)

                        HStack {
                            Button("Speak Out Loud") {
                                focusedField = nil
                                speech.speak(text)
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                            Button("Clear") {
                                focusedField = nil
                                speech.stop()
                                text = ""
                            }
                            .buttonStyle(.bordered)
                        }
                    }

                    Section("Quick Phrases") {
                        ForEach(model.quickPhrases, id: \.self) { phrase in
                            Button(phrase) {
                                focusedField = nil
                                text = phrase
                                speech.speak(phrase)
                            }
                        }
                        .onDelete(perform: model.deletePhrase)

                        HStack {
                            TextField("Add phrase", text: $newPhrase)
                                .focused($focusedField, equals: .addPhrase)
                            Button("Add") {
                                model.addPhrase(newPhrase)
                                newPhrase = ""
                                focusedField = nil
                            }
                            .disabled(newPhrase.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .scrollDismissesKeyboard(.interactively)
            }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focusedField = nil }
                }
            }
            .navigationTitle("Speak")
        }
    }
}

final class SpeechEngine {
    private let synthesizer = AVSpeechSynthesizer()

    init() {
        configureAudioSession()
    }

    func speak(_ source: String) {
        let cleaned = source.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }

        configureAudioSession()

        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        let utterance = AVSpeechUtterance(string: cleaned)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = 0.5
        synthesizer.speak(utterance)
    }

    func stop() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
    }

    private func configureAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.duckOthers])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            // Intentionally ignored; speech may still work with default session.
        }
    }
}
