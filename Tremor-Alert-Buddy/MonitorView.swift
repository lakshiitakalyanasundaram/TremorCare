import SwiftUI

struct MonitorView: View {
    @EnvironmentObject private var model: AppModel

    @State private var window: TrendWindow = .weekly
    @State private var showLogSheet = false
    @State private var shareItem: ShareItem?

    var body: some View {
        NavigationStack {
            ZStack {
                AppScreenBackground()

                ScrollView {
                    VStack(spacing: 14) {
                        AppCard {
                            Text("Live Tremor Intensity")
                                .font(.headline)
                            LineChartView(values: model.tremorSamples.suffix(40).map(\.rawValue), color: .blue)
                                .frame(height: 180)

                            HStack {
                                Text("Current")
                                Spacer()
                                Text(String(format: "%.1f", model.clampedCurrentIntensity))
                                    .font(.headline)
                            }
                            .font(.subheadline)
                        }

                        AppCard {
                            Text("Symptom Trends")
                                .font(.headline)

                            Picker("Window", selection: $window) {
                                ForEach(TrendWindow.allCases) { option in
                                    Text(option.title).tag(option)
                                }
                            }
                            .pickerStyle(.segmented)

                            MultiMetricChartView(
                                tremor: symptomWindowValues(\.tremor),
                                stiffness: symptomWindowValues(\.stiffness),
                                balance: symptomWindowValues(\.balance)
                            )
                            .frame(height: 220)

                            HStack(spacing: 12) {
                                Label("Tremor", systemImage: "line.diagonal")
                                    .foregroundStyle(.blue)
                                Label("Stiffness", systemImage: "line.diagonal")
                                    .foregroundStyle(.orange)
                                Label("Balance", systemImage: "line.diagonal")
                                    .foregroundStyle(.green)
                            }
                            .font(.caption)
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Monitor")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Log") { showLogSheet = true }
                    Button("PDF") {
                        let data = model.filteredSymptoms(window: window)
                        if let url = PDFExporter.exportSymptomReport(profile: model.profile, entries: data, window: window) {
                            shareItem = ShareItem(url: url)
                        }
                    }
                }
            }
            .sheet(isPresented: $showLogSheet) {
                LogSymptomSheet()
                    .environmentObject(model)
            }
            .sheet(item: $shareItem) { item in
                ShareSheet(items: [item.url])
            }
        }
    }

    private func symptomWindowValues(_ keyPath: KeyPath<SymptomEntry, Double>) -> [Double] {
        let data = model.filteredSymptoms(window: window)
        return data.isEmpty ? [0] : data.map { $0[keyPath: keyPath] }
    }
}

private struct LogSymptomSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var tremor = 4.0
    @State private var stiffness = 3.0
    @State private var balance = 2.0

    var body: some View {
        NavigationStack {
            Form {
                VStack(alignment: .leading) {
                    Text("Tremor: \(String(format: "%.1f", tremor))")
                    Slider(value: $tremor, in: 0 ... 10, step: 0.1)
                }

                VStack(alignment: .leading) {
                    Text("Stiffness: \(String(format: "%.1f", stiffness))")
                    Slider(value: $stiffness, in: 0 ... 10, step: 0.1)
                }

                VStack(alignment: .leading) {
                    Text("Balance Impact: \(String(format: "%.1f", balance))")
                    Slider(value: $balance, in: 0 ... 10, step: 0.1)
                }
            }
            .navigationTitle("Log Symptom")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        model.addSymptom(tremor: tremor, stiffness: stiffness, balance: balance)
                        dismiss()
                    }
                }
            }
        }
    }
}

private struct ShareItem: Identifiable {
    let id = UUID()
    let url: URL
}
