import SwiftUI
import CoreMotion
import Combine

@main
struct TremorCareWatchIOS_Watch_AppApp: App {
    @StateObject private var model = WatchTremorModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
        }
    }
}

@MainActor
final class WatchTremorModel: ObservableObject {
    @Published var intensity: Double = 0
    @Published var lastPhrase: String = ""

    let favoriteNumber = "+15550101"
    let emergencyNumber = "911"
    let doctorNumber = "+15550199"

    let quickPhrases = [
        "I need help",
        "I need water",
        "Please call doctor",
        "I need to rest",
        "I am in pain",
        "Please stay with me"
    ]

    private let motion = CMMotionManager()
    private var smoothed: Double = 1.5

    var progress: Double {
        min(max(intensity / 10.0, 0), 1)
    }

    var levelText: String {
        if intensity > 8 { return "Critical" }
        if intensity > 4 { return "Elevated" }
        return "Stable"
    }

    var levelColor: Color {
        if intensity > 8 { return .red }
        if intensity > 4 { return .orange }
        return .green
    }

    func start() {
        guard motion.isDeviceMotionAvailable else { return }
        guard !motion.isDeviceMotionActive else { return }

        motion.deviceMotionUpdateInterval = 0.08
        motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let self, let data else { return }

            let a = data.userAcceleration
            let magnitude = sqrt((a.x * a.x) + (a.y * a.y) + (a.z * a.z))
            let scaled = min(max(magnitude * 40.0, 0), 12)
            self.smoothed = (0.86 * self.smoothed) + (0.14 * scaled)
            self.intensity = min(max(self.smoothed, 0), 10)
        }
    }

    func manualAlert(note: String) {
        lastPhrase = note
    }
}
