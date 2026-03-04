import SwiftUI

struct TasksView: View {
    @EnvironmentObject private var model: AppModel

    @State private var editingTask: TaskItem?
    @State private var showEditor = false

    var body: some View {
        NavigationStack {
            ZStack {
                AppScreenBackground()

                List {
                    ForEach(model.tasks) { task in
                        HStack(spacing: 10) {
                            Button {
                                model.toggleTask(task)
                            } label: {
                                Image(systemName: task.done ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(task.done ? .green : .secondary)
                                    .font(.title3)
                            }
                            .buttonStyle(.plain)

                            VStack(alignment: .leading, spacing: 4) {
                                Text(task.title)
                                    .font(.headline)
                                    .strikethrough(task.done)
                                Text(task.dueAt.formatted(date: .abbreviated, time: .shortened))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                if !task.notes.isEmpty {
                                    Text(task.notes)
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            editingTask = task
                            showEditor = true
                        }
                        .swipeActions {
                            Button(role: .destructive) {
                                model.deleteTask(task)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Tasks")
            .toolbar {
                Button {
                    editingTask = nil
                    showEditor = true
                } label: {
                    Image(systemName: "plus")
                }
            }
            .sheet(isPresented: $showEditor) {
                TaskEditorSheet(task: editingTask)
                    .environmentObject(model)
            }
        }
    }
}

private struct TaskEditorSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    private let existingTask: TaskItem?

    @State private var title: String
    @State private var dueAt: Date
    @State private var notes: String

    init(task: TaskItem?) {
        existingTask = task
        _title = State(initialValue: task?.title ?? "")
        _dueAt = State(initialValue: task?.dueAt ?? Date())
        _notes = State(initialValue: task?.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Task", text: $title)
                DatePicker("Time", selection: $dueAt)
                TextField("Notes", text: $notes)
            }
            .navigationTitle(existingTask == nil ? "Add Task" : "Edit Task")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        var draft = existingTask ?? TaskItem(title: "", dueAt: dueAt, notes: notes, done: false)
                        draft.title = title
                        draft.dueAt = dueAt
                        draft.notes = notes

                        if existingTask == nil {
                            model.addTask(draft)
                        } else {
                            model.updateTask(draft)
                        }
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
