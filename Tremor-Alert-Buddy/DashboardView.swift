import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var model: AppModel
    @Binding var selectedTab: ContentView.AppTab

    @State private var showProfile = false

    var body: some View {
        NavigationStack {
            ZStack {
                AppScreenBackground()

                ScrollView {
                    VStack(spacing: 16) {
                        header
                        statusCard
                        AppCard {
                            Toggle("Vibration Alerts", isOn: $model.hapticsEnabled)
                            Text("Off by default. Notifications still work.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        quickActions
                        alertCard
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Home")
            .toolbar {
                Button("Profile") {
                    showProfile = true
                }
            }
            .sheet(isPresented: $showProfile) {
                ProfileSheet()
                    .environmentObject(model)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Good morning,")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(model.profile.name.isEmpty ? "Patient" : model.profile.name)
                    .font(.system(size: 46, weight: .bold, design: .default))
            }
            Spacer()
        }
    }

    private var statusCard: some View {
        AppCard {
            HStack {
                Text("Current Status")
                    .font(.headline)
                Spacer()
                Label(levelTitle, systemImage: "circle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(levelColor)
            }

            Text(levelTitle == "Stable" ? "Normal" : levelTitle)
                .font(.system(size: 38, weight: .bold, design: .default))
                .foregroundStyle(.primary)

            Text("Tremor: \(String(format: "%.1f", model.clampedCurrentIntensity)) / \(Int(model.maxIntensity))")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var quickActions: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            actionTile("Communicate", symbol: "message.fill", style: .primaryBlue) { selectedTab = .speak }
            actionTile("Medications", symbol: "pills.fill", style: .plain) { selectedTab = .tasks }
            actionTile("Log Symptoms", symbol: "drop.fill", style: .plain) { selectedTab = .monitor }
            actionTile("Call Caregiver", symbol: "phone.fill", style: .danger) { selectedTab = .contacts }
        }
    }

    private var alertCard: some View {
        AppCard {
            Label("Recent Alert", systemImage: "exclamationmark.bubble.fill")
                .font(.headline)
                .foregroundStyle(.orange)
            Text(model.lastAlertMessage ?? "No recent high-priority alerts.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private enum TileStyle {
        case primaryBlue
        case plain
        case danger
    }

    private func actionTile(_ title: String, symbol: String, style: TileStyle, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: symbol)
                    .font(.title2.weight(.bold))
                Text(title)
                    .font(.headline.weight(.bold))
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: 90, alignment: .leading)
            .padding(14)
        }
        .buttonStyle(.plain)
        .foregroundStyle(tileForeground(style))
        .background(tileBackground(style), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func tileForeground(_ style: TileStyle) -> Color {
        switch style {
        case .primaryBlue: return .white
        case .plain: return .primary
        case .danger: return .red
        }
    }

    private func tileBackground(_ style: TileStyle) -> AnyShapeStyle {
        switch style {
        case .primaryBlue:
            return AnyShapeStyle(LinearGradient(colors: [.blue, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing))
        case .plain:
            return AnyShapeStyle(Color(uiColor: .secondarySystemGroupedBackground))
        case .danger:
            return AnyShapeStyle(Color.red.opacity(0.12))
        }
    }

    private var levelTitle: String {
        switch model.latestLevel {
        case .normal: return "Stable"
        case .warning: return "Elevated"
        case .critical: return "Critical"
        }
    }

    private var levelColor: Color {
        switch model.latestLevel {
        case .normal: return .green
        case .warning: return .orange
        case .critical: return .red
        }
    }
}

private struct ProfileSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var phone = ""
    @State private var email = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $name)
                TextField("Phone", text: $phone)
                    .keyboardType(.phonePad)
                TextField("Email", text: $email)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
            }
            .navigationTitle("Profile")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        model.saveProfile(UserProfile(name: name, phone: phone, email: email))
                        dismiss()
                    }
                }
            }
            .onAppear {
                name = model.profile.name
                phone = model.profile.phone
                email = model.profile.email
            }
        }
    }
}
