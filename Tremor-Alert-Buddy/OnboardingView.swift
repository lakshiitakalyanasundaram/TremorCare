import SwiftUI

struct OnboardingView: View {
    private enum Field: Hashable {
        case name
        case phone
        case email
    }

    @EnvironmentObject private var model: AppModel

    @State private var name = ""
    @State private var phone = ""
    @State private var email = ""
    @FocusState private var focusedField: Field?

    var body: some View {
        NavigationStack {
            ZStack {
                AppScreenBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Setup")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.blue)
                        Text("Welcome to Tremor Alert Buddy")
                            .font(.system(size: 36, weight: .bold, design: .rounded))
                        Text("Set up your profile and permissions so alerts and emergency communication work correctly. You can edit these later.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        AppCard {
                            Text("Profile")
                                .font(.headline)
                            TextField("Full name", text: $name)
                                .focused($focusedField, equals: .name)
                                .submitLabel(.next)
                                .onSubmit { focusedField = .phone }
                                .textFieldStyle(.roundedBorder)
                            TextField("Phone number", text: $phone)
                                .focused($focusedField, equals: .phone)
                                .keyboardType(.phonePad)
                                .submitLabel(.next)
                                .onSubmit { focusedField = .email }
                                .textFieldStyle(.roundedBorder)
                            TextField("Email", text: $email)
                                .focused($focusedField, equals: .email)
                                .keyboardType(.emailAddress)
                                .textInputAutocapitalization(.never)
                                .submitLabel(.done)
                                .onSubmit { focusedField = nil }
                                .textFieldStyle(.roundedBorder)
                        }

                        AppCard {
                            Text("Permissions")
                                .font(.headline)

                            Button("Allow Contacts") {
                                model.requestContactsPermission()
                            }
                            .buttonStyle(.borderedProminent)

                            Button("Allow Notifications") {
                                Task {
                                    await model.requestNotificationPermission()
                                }
                            }
                            .buttonStyle(.bordered)

                            Text("You can change these anytime in Settings.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }

                        Button("Finish Setup") {
                            focusedField = nil
                            model.saveProfile(UserProfile(name: name, phone: phone, email: email))
                            model.completeOnboarding()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .frame(maxWidth: .infinity)
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .padding(16)
                }
                .scrollDismissesKeyboard(.interactively)
                .onTapGesture {
                    focusedField = nil
                }
            }
            .onAppear {
                name = model.profile.name
                phone = model.profile.phone
                email = model.profile.email
            }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") {
                        focusedField = nil
                    }
                }
            }
            .navigationBarBackButtonHidden(true)
        }
    }
}
