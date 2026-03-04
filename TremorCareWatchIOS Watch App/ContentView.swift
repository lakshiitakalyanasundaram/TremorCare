import SwiftUI
import WatchKit

struct ContentView: View {
    @EnvironmentObject private var model: WatchTremorModel

    var body: some View {
        TabView {
            WatchTremorView()
            WatchAlertView()
            WatchSpeakView()
        }
    }
}

private struct WatchTremorView: View {
    @EnvironmentObject private var model: WatchTremorModel

    var body: some View {
        VStack(spacing: 8) {
            Text("Tremor")
                .font(.headline)

            ProgressView(value: model.progress)
                .tint(model.levelColor)

            Text(String(format: "%.1f / 10", model.intensity))
                .font(.title3.monospacedDigit())

            Text(model.levelText)
                .font(.caption.weight(.semibold))
                .foregroundStyle(model.levelColor)

            Button("Notify Tremor") {
                model.manualAlert(note: "Watch user reported tremor")
                WKInterfaceDevice.current().play(.notification)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(8)
        .task { model.start() }
    }
}

private struct WatchAlertView: View {
    @EnvironmentObject private var model: WatchTremorModel

    var body: some View {
        List {
            Section("Notify") {
                Button("Favorite") { model.manualAlert(note: "Notify favorite contact") }
                Button("Emergency") { model.manualAlert(note: "Notify emergency contact") }
                Button("Doctor") { model.manualAlert(note: "Notify doctor") }
            }

            Section("Call") {
                callRow(label: "Call Fav", number: model.favoriteNumber)
                callRow(label: "Call EMG", number: model.emergencyNumber)
                callRow(label: "Call Doc", number: model.doctorNumber)
            }
        }
    }

    private func callRow(label: String, number: String) -> some View {
        Button(label) {
            let cleaned = number.filter { $0.isNumber || $0 == "+" }
            guard let url = URL(string: "tel://\(cleaned)") else { return }
            WKExtension.shared().openSystemURL(url)
        }
    }
}

private struct WatchSpeakView: View {
    @EnvironmentObject private var model: WatchTremorModel

    var body: some View {
        List {
            Section("Speak") {
                if !model.lastPhrase.isEmpty {
                    Text(model.lastPhrase)
                        .font(.headline)
                        .foregroundStyle(.green)
                } else {
                    Text("Tap a phrase")
                        .foregroundStyle(.secondary)
                }
            }

            Section("Quick Phrases") {
                ForEach(model.quickPhrases, id: \.self) { phrase in
                    Button(phrase) {
                        model.lastPhrase = phrase
                        WKInterfaceDevice.current().play(.click)
                    }
                }
            }
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(WatchTremorModel())
}
