import SwiftUI
import Combine
import AudioToolbox
import CoreMotion
import Foundation
import UserNotifications
#if canImport(Contacts)
import Contacts
#endif
#if canImport(UIKit)
import UIKit
#endif

final class AppModel: ObservableObject {
    let objectWillChange = ObservableObjectPublisher()

    @Published var onboardingComplete: Bool
    @Published var profile: UserProfile

    @Published var contacts: [BuddyContact]
    @Published var tasks: [TaskItem]
    @Published var quickPhrases: [String]
    @Published var symptomEntries: [SymptomEntry]
    @Published var tremorSamples: [TremorSample]

    @Published var latestLevel: TremorLevel = .normal
    @Published var lastAlertMessage: String?

    let minIntensity = 0.0
    let maxIntensity = 10.0
    let normalUpperBound = 4.0

    private let warningCooldown: TimeInterval = 15 * 60
    private let criticalCooldown: TimeInterval = 10 * 60
    private let medicationReminderCooldown: TimeInterval = 20 * 60
    private let detectionWindow: TimeInterval = 8.0
    private var lastWarningAt: Date?
    private var lastCriticalAt: Date?
    private var lastMedicationReminderAt: Date?
    private var timer: Timer?
    private let motionManager = CMMotionManager()
    private var smoothedIntensity: Double = 2.0
    private var lastEvaluationAt: Date = .distantPast
    private var randomWalkValue: Double = 3.0
    private var previousLevel: TremorLevel = .normal
    private var motionSamples: [MotionPoint] = []
    private var warningStreak = 0
    private var criticalStreak = 0

    @Published var hapticsEnabled = false

    private enum Keys {
        static let onboardingComplete = "onboardingComplete"
        static let profile = "profile"
        static let contacts = "contacts"
        static let tasks = "tasks"
        static let quickPhrases = "quickPhrases"
        static let symptomEntries = "symptomEntries"
        static let tremorSamples = "tremorSamples"
    }

    private struct MotionPoint {
        let time: Date
        let magnitude: Double
        let rotation: Double
    }

    init() {
        let defaults = UserDefaults.standard
        onboardingComplete = defaults.bool(forKey: Keys.onboardingComplete)
        profile = Self.load(UserProfile.self, key: Keys.profile) ?? UserProfile()

        contacts = Self.load([BuddyContact].self, key: Keys.contacts) ?? [
            BuddyContact(name: "Priya", phone: "+1 555-0101", email: "priya@example.com", role: .favorite),
            BuddyContact(name: "Emergency Desk", phone: "911", email: "", role: .emergency),
            BuddyContact(name: "Dr. Chen", phone: "+1 555-0199", email: "dr.chen@clinic.com", role: .doctor)
        ]

        tasks = Self.load([TaskItem].self, key: Keys.tasks) ?? [
            TaskItem(title: "Levodopa", dueAt: Date().addingTimeInterval(60 * 60), notes: "Take with water", done: false),
            TaskItem(title: "Morning Stretch", dueAt: Date().addingTimeInterval(60 * 60 * 2), notes: "10 mins", done: false)
        ]

        quickPhrases = Self.load([String].self, key: Keys.quickPhrases) ?? [
            "Yes", "No", "Thank you", "I need help", "Water please", "I need to rest", "Bathroom", "I am in pain"
        ]

        symptomEntries = Self.load([SymptomEntry].self, key: Keys.symptomEntries) ?? Self.seedSymptoms()
        tremorSamples = Self.load([TremorSample].self, key: Keys.tremorSamples) ?? Self.seedTremorSamples()
    }

    func completeOnboarding() {
        onboardingComplete = true
        UserDefaults.standard.set(true, forKey: Keys.onboardingComplete)
        persistProfile()
    }

    func requestNotificationPermission() async {
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])
            if granted {
                lastAlertMessage = "Notifications enabled"
            }
        } catch {
            lastAlertMessage = "Notifications permission failed"
        }
    }

    func requestContactsPermission() {
#if canImport(Contacts)
        CNContactStore().requestAccess(for: .contacts) { [weak self] granted, _ in
            let message = granted ? "Contacts access enabled" : "Contacts access denied"
            DispatchQueue.main.async { [weak self] in
                self?.lastAlertMessage = message
            }
        }
#else
        lastAlertMessage = "Contacts permission is not supported on this device."
#endif
    }

    func startTremorEngineIfNeeded() {
        if motionManager.isDeviceMotionAvailable, !motionManager.isDeviceMotionActive {
            // 20 Hz lets us estimate Parkinsonian tremor band (~3-7 Hz) reliably.
            motionManager.deviceMotionUpdateInterval = 0.05
            motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
                guard let motion else { return }
                self?.handleDeviceMotion(motion)
            }
            return
        }

        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            self?.generateFallbackReading()
        }
    }

    func stopTremorEngine() {
        if motionManager.isDeviceMotionActive {
            motionManager.stopDeviceMotionUpdates()
        }
        timer?.invalidate()
        timer = nil
    }

    func addTask(_ task: TaskItem) {
        tasks.append(task)
        sortTasks()
        persistTasks()
    }

    func updateTask(_ task: TaskItem) {
        guard let index = tasks.firstIndex(where: { $0.id == task.id }) else { return }
        tasks[index] = task
        sortTasks()
        persistTasks()
    }

    func toggleTask(_ task: TaskItem) {
        guard let index = tasks.firstIndex(where: { $0.id == task.id }) else { return }
        tasks[index].done.toggle()
        persistTasks()
    }

    func deleteTask(_ task: TaskItem) {
        tasks.removeAll { $0.id == task.id }
        persistTasks()
    }

    func addContact(_ contact: BuddyContact) {
        contacts.append(contact)
        persistContacts()
    }

    func updateContact(_ contact: BuddyContact) {
        guard let index = contacts.firstIndex(where: { $0.id == contact.id }) else { return }
        contacts[index] = contact
        persistContacts()
    }

    func deleteContact(_ contact: BuddyContact) {
        contacts.removeAll { $0.id == contact.id }
        persistContacts()
    }

    func contacts(for role: ContactRole) -> [BuddyContact] {
        contacts.filter { $0.role == role }
    }

    func manualTremorAlert(note: String = "Manual tremor check requested.") {
        let value = max(clampedCurrentIntensity, normalUpperBound + 0.6)
        let message = "\(note) Current intensity \(String(format: "%.1f", value))/\(Int(maxIntensity))."
        lastAlertMessage = message
        scheduleNotification(title: "TremorCare Check-In", body: message)
        maybeScheduleMedicationReminder(level: value > maxIntensity ? .critical : .warning)
    }

    func addPhrase(_ phrase: String) {
        let cleaned = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        guard !quickPhrases.contains(cleaned) else { return }
        quickPhrases.append(cleaned)
        persistPhrases()
    }

    func deletePhrase(at offsets: IndexSet) {
        quickPhrases.remove(atOffsets: offsets)
        persistPhrases()
    }

    func addSymptom(tremor: Double, stiffness: Double, balance: Double, date: Date = .now) {
        symptomEntries.append(SymptomEntry(date: date, tremor: tremor, stiffness: stiffness, balance: balance))
        symptomEntries.sort { $0.date < $1.date }
        persistSymptoms()
    }

    func filteredSymptoms(window: TrendWindow) -> [SymptomEntry] {
        let cutoff = Date().addingTimeInterval(-window.span)
        return symptomEntries.filter { $0.date >= cutoff }
    }

    var clampedCurrentIntensity: Double {
        let raw = tremorSamples.last?.rawValue ?? 0
        return min(max(raw, minIntensity), maxIntensity)
    }

    private func handleDeviceMotion(_ motion: CMDeviceMotion) {
        let a = motion.userAcceleration
        let magnitude = sqrt((a.x * a.x) + (a.y * a.y) + (a.z * a.z))
        let r = motion.rotationRate
        let rotation = sqrt((r.x * r.x) + (r.y * r.y) + (r.z * r.z))

        motionSamples.append(MotionPoint(time: .now, magnitude: magnitude, rotation: rotation))
        let cutoff = Date().addingTimeInterval(-detectionWindow)
        motionSamples.removeAll { $0.time < cutoff }

        let now = Date()
        guard now.timeIntervalSince(lastEvaluationAt) > 1.0 else { return }
        lastEvaluationAt = now

        let estimated = estimateParkinsonLikeIntensity()
        smoothedIntensity = (0.82 * smoothedIntensity) + (0.18 * estimated)
        appendReading(smoothedIntensity)
        evaluateTremor(rawValue: smoothedIntensity)
    }

    private func generateFallbackReading() {
        let delta = Double.random(in: -1.4 ... 1.6)
        randomWalkValue = min(max(randomWalkValue + delta, 0), 12)

        if Int.random(in: 0 ... 22) == 0 {
            randomWalkValue = Double.random(in: 8.5 ... 12)
        }
        appendReading(randomWalkValue)
        evaluateTremor(rawValue: randomWalkValue)
    }

    private func appendReading(_ value: Double) {
        tremorSamples.append(TremorSample(timestamp: .now, rawValue: value))
        if tremorSamples.count > 320 {
            tremorSamples.removeFirst(tremorSamples.count - 320)
        }
        persistTremorSamples()
    }

    private func evaluateTremor(rawValue: Double) {
        let newLevel: TremorLevel
        if rawValue > maxIntensity {
            newLevel = .critical
        } else if rawValue > normalUpperBound {
            newLevel = .warning
        } else {
            newLevel = .normal
        }

        latestLevel = newLevel

        switch newLevel {
        case .normal:
            warningStreak = 0
            criticalStreak = 0
        case .warning:
            warningStreak += 1
            criticalStreak = 0
            if warningStreak >= 3 && (previousLevel != .warning || warningStreak % 3 == 0) {
                notifyWarningIfNeeded(rawValue: rawValue)
            }
        case .critical:
            criticalStreak += 1
            warningStreak = 0
            if criticalStreak >= 2 && (previousLevel != .critical || criticalStreak % 2 == 0) {
                notifyCritical(rawValue: rawValue)
            }
        }

        previousLevel = newLevel
    }

    // Heuristic detector tuned to reduce false positives from normal phone movement.
    // It checks for sustained oscillation in Parkinsonian frequency range (3-7 Hz),
    // regularity of peaks, and rejects broad motion / high rotation.
    private func estimateParkinsonLikeIntensity() -> Double {
        guard motionSamples.count >= 80 else { return 0 } // ~4s @20Hz minimum

        let sorted = motionSamples.sorted { $0.time < $1.time }
        guard let start = sorted.first?.time, let end = sorted.last?.time else { return 0 }
        let duration = end.timeIntervalSince(start)
        guard duration >= 4.0 else { return 0 }

        let mags = sorted.map(\.magnitude)
        let rots = sorted.map(\.rotation)
        let mean = mags.reduce(0, +) / Double(mags.count)
        let centered = mags.map { $0 - mean }

        let rms = sqrt(centered.reduce(0) { $0 + ($1 * $1) } / Double(centered.count))
        let avgRotation = rots.reduce(0, +) / Double(max(rots.count, 1))

        // Reject obvious intentional movement/walking/gestures.
        if avgRotation > 1.2 || mean > 0.22 {
            return 0
        }

        // Peak detection on detrended signal.
        var peaks: [Date] = []
        let peakThreshold = max(0.012, rms * 0.6)
        var lastPeakTime: Date?

        if centered.count > 2 {
            for i in 1..<(centered.count - 1) {
                let v0 = centered[i - 1]
                let v1 = centered[i]
                let v2 = centered[i + 1]
                guard v1 > v0 && v1 > v2 && v1 > peakThreshold else { continue }

                let time = sorted[i].time
                if let last = lastPeakTime, time.timeIntervalSince(last) < 0.11 {
                    continue
                }
                peaks.append(time)
                lastPeakTime = time
            }
        }

        guard peaks.count >= 6 else { return 0 }
        let freq = Double(peaks.count) / duration
        guard freq >= 3.0 && freq <= 7.0 else { return 0 }

        // Interval regularity (lower CV means more tremor-like periodicity).
        var intervals: [Double] = []
        for i in 1..<peaks.count {
            intervals.append(peaks[i].timeIntervalSince(peaks[i - 1]))
        }
        let meanInterval = intervals.reduce(0, +) / Double(max(intervals.count, 1))
        let variance = intervals.reduce(0) { $0 + pow($1 - meanInterval, 2) } / Double(max(intervals.count, 1))
        let cv = meanInterval > 0 ? sqrt(variance) / meanInterval : 1.0

        let amplitudeScore = clamp((rms - 0.01) / 0.09, min: 0, max: 1)
        let freqScore = clamp(1.0 - abs(freq - 5.0) / 2.0, min: 0, max: 1)
        let periodicityScore = clamp(1.0 - cv / 0.55, min: 0, max: 1)
        let motionPenalty = clamp((avgRotation - 0.35) / 0.9, min: 0, max: 1)

        let confidence = (0.42 * amplitudeScore) + (0.33 * freqScore) + (0.25 * periodicityScore) - (0.45 * motionPenalty)
        guard confidence > 0.34 else { return 0 }

        return clamp(confidence * 11.0, min: minIntensity, max: 12.0)
    }

    private func clamp(_ value: Double, min: Double, max: Double) -> Double {
        Swift.min(Swift.max(value, min), max)
    }

    private func notifyWarningIfNeeded(rawValue: Double) {
        let now = Date()
        if let lastWarningAt, now.timeIntervalSince(lastWarningAt) < warningCooldown {
            return
        }
        lastWarningAt = now

        let message = "Tremor rose to \(String(format: "%.1f", rawValue))/\(Int(maxIntensity)). Consider rest and hydration."
        lastAlertMessage = message

        if hapticsEnabled {
#if canImport(UIKit)
            let haptic = UINotificationFeedbackGenerator()
            haptic.notificationOccurred(.warning)
            AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
#endif
        }
        scheduleNotification(title: "Tremor Warning", body: message)
        maybeScheduleMedicationReminder(level: .warning)
    }

    private func notifyCritical(rawValue: Double) {
        let now = Date()
        if let lastCriticalAt, now.timeIntervalSince(lastCriticalAt) < criticalCooldown {
            return
        }
        lastCriticalAt = now

        let recipients = contacts.filter { $0.role == .favorite || $0.role == .emergency || $0.role == .doctor }
        let names = recipients.map(\.name).joined(separator: ", ")
        let message = "Critical tremor \(String(format: "%.1f", rawValue)) detected. Alert prepared for: \(names.isEmpty ? "No emergency contacts" : names)."

        lastAlertMessage = message

        if hapticsEnabled {
#if canImport(UIKit)
            let haptic = UINotificationFeedbackGenerator()
            haptic.notificationOccurred(.error)
            AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
#endif
        }
        scheduleNotification(title: "Critical Tremor Alert", body: message)
        maybeScheduleMedicationReminder(level: .critical)
    }

    private func maybeScheduleMedicationReminder(level: TremorLevel) {
        let now = Date()
        if let lastMedicationReminderAt, now.timeIntervalSince(lastMedicationReminderAt) < medicationReminderCooldown {
            return
        }

        guard let task = nextMedicationTask() else { return }
        lastMedicationReminderAt = now

        let title = level == .critical ? "Urgent Medication Reminder" : "Medication Reminder"
        let body = "Tremor is \(level == .critical ? "critical" : "elevated"). Check: \(task.title) at \(task.dueAt.formatted(date: .omitted, time: .shortened))."
        scheduleNotification(title: title, body: body)
    }

    private func nextMedicationTask() -> TaskItem? {
        let now = Date()
        return tasks
            .filter { task in
                let lower = task.title.lowercased()
                let seemsMedication = lower.contains("levodopa") || lower.contains("med")
                return !task.done && seemsMedication
            }
            .sorted { lhs, rhs in
                abs(lhs.dueAt.timeIntervalSince(now)) < abs(rhs.dueAt.timeIntervalSince(now))
            }
            .first
    }

    private func scheduleNotification(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1.0, repeats: false)
        )
        UNUserNotificationCenter.current().add(request)
    }

    private func sortTasks() {
        tasks.sort { $0.dueAt < $1.dueAt }
    }

    private func persistProfile() {
        Self.save(profile, key: Keys.profile)
    }

    func saveProfile(_ profile: UserProfile) {
        self.profile = profile
        persistProfile()
    }

    private func persistContacts() {
        Self.save(contacts, key: Keys.contacts)
    }

    private func persistTasks() {
        Self.save(tasks, key: Keys.tasks)
    }

    private func persistPhrases() {
        Self.save(quickPhrases, key: Keys.quickPhrases)
    }

    private func persistSymptoms() {
        Self.save(symptomEntries, key: Keys.symptomEntries)
    }

    private func persistTremorSamples() {
        Self.save(tremorSamples, key: Keys.tremorSamples)
    }

    private static func save<T: Encodable>(_ value: T, key: String) {
        if let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private static func load<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    private static func seedSymptoms() -> [SymptomEntry] {
        var entries: [SymptomEntry] = []
        let now = Date()
        for i in 0 ..< 35 {
            let date = Calendar.current.date(byAdding: .day, value: -i, to: now) ?? now
            entries.append(SymptomEntry(
                date: date,
                tremor: Double.random(in: 2.0 ... 8.5),
                stiffness: Double.random(in: 1.5 ... 7.5),
                balance: Double.random(in: 1.0 ... 6.5)
            ))
        }
        return entries.sorted { $0.date < $1.date }
    }

    private static func seedTremorSamples() -> [TremorSample] {
        var points: [TremorSample] = []
        let now = Date()
        for i in 0 ..< 40 {
            let time = now.addingTimeInterval(Double(-i) * 60 * 8)
            points.append(TremorSample(timestamp: time, rawValue: Double.random(in: 1.5 ... 8.0)))
        }
        return points.sorted { $0.timestamp < $1.timestamp }
    }
}
