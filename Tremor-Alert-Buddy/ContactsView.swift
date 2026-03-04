import SwiftUI

struct ContactsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var editingContact: BuddyContact?
    @State private var showingEditor = false

    private var grouped: [(ContactRole, [BuddyContact])] {
        ContactRole.allCases.map { role in
            (role, model.contacts.filter { $0.role == role })
        }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(grouped, id: \.0) { role, rows in
                    Section(role.title) {
                        if rows.isEmpty {
                            Text("No contacts")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(rows) { contact in
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(contact.name)
                                        .font(.headline)
                                    Text(contact.phone)
                                        .font(.subheadline)
                                    if !contact.email.isEmpty {
                                        Text(contact.email)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                editingContact = contact
                                showingEditor = true
                            }
                            .swipeActions {
                                Button(role: .destructive) {
                                    model.deleteContact(contact)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Contacts")
            .toolbar {
                Button {
                    editingContact = nil
                    showingEditor = true
                } label: {
                    Image(systemName: "plus")
                }
            }
            .sheet(isPresented: $showingEditor) {
                ContactEditorSheet(contact: editingContact)
                    .environmentObject(model)
            }
        }
    }
}

private struct ContactEditorSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    private let existingContact: BuddyContact?

    @State private var name: String
    @State private var phone: String
    @State private var email: String
    @State private var role: ContactRole

    init(contact: BuddyContact?) {
        existingContact = contact
        _name = State(initialValue: contact?.name ?? "")
        _phone = State(initialValue: contact?.phone ?? "")
        _email = State(initialValue: contact?.email ?? "")
        _role = State(initialValue: contact?.role ?? .favorite)
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $name)
                TextField("Phone", text: $phone)
                    .keyboardType(.phonePad)
                TextField("Email", text: $email)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                Picker("Role", selection: $role) {
                    ForEach(ContactRole.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
            }
            .navigationTitle(existingContact == nil ? "Add Contact" : "Edit Contact")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        var draft = existingContact ?? BuddyContact(name: "", phone: "", email: "", role: role)
                        draft.name = name
                        draft.phone = phone
                        draft.email = email
                        draft.role = role

                        if existingContact == nil {
                            model.addContact(draft)
                        } else {
                            model.updateContact(draft)
                        }
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || phone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
