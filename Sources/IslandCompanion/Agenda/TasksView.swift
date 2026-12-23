import SwiftUI

struct TasksView: View {
    let agenda: AgendaStore
    let pins: PinStore
    @Binding var draft: String

    var body: some View {
        if agenda.tasksAccess == .granted {
            TimelineView(.everyMinute) { timeline in
                VStack(spacing: 10) {
                    EntryField(prompt: "Add a task, such as Call Ali tomorrow 3pm", text: $draft, submit: add)
                    if agenda.hasFailed { FailureNote(text: "Reminders could not save that change") }
                    list(now: timeline.date)
                }
            }
        } else {
            AccessPrompt(message: "Show your Reminders here", access: agenda.tasksAccess, settingsPane: "Privacy_Reminders", connect: agenda.requestTasks)
        }
    }

    @ViewBuilder private func list(now: Date) -> some View {
        let tasks = agenda.openTasks(at: now) + agenda.tasks.filter(\.isDone)
        if tasks.isEmpty {
            EmptyMessage(text: "Nothing to do")
        } else {
            ScrollView {
                LazyVStack(spacing: 2) { ForEach(tasks) { TaskRow(task: $0, now: now, agenda: agenda, pins: pins) } }
            }
            .scrollIndicators(.never)
        }
    }

    private func add() {
        guard !draft.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        if agenda.add(TaskDraft(draft, now: .now)) { draft = "" }
    }
}

struct TaskCheck: View {
    let task: TaskItem
    let agenda: AgendaStore
    @Environment(\.accent) private var accent

    var body: some View {
        Button { agenda.setDone(!task.isDone, task) } label: {
            Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 15))
                .foregroundStyle(task.isDone || task.isImportant ? accent : Theme.secondaryText)
                .frame(width: 22, height: 22)
        }
        .buttonStyle(PressableStyle(pressedScale: 0.85))
        .accessibilityLabel(task.isDone ? Text("Mark \(task.title) as not done") : Text("Mark \(task.title) as done"))
    }
}

private struct TaskRow: View {
    let task: TaskItem
    let now: Date
    let agenda: AgendaStore
    let pins: PinStore
    @State private var isHovering = false
    @State private var isConfirming = false

    var body: some View {
        HStack(spacing: 8) {
            TaskCheck(task: task, agenda: agenda)
            Text(task.title).font(.system(size: 13, weight: .medium)).lineLimit(1)
                .strikethrough(task.isDone).opacity(task.isDone ? 0.5 : 1)
            Spacer(minLength: 8)
            if let due = task.due, !task.isDone, !isHovering {
                Text(DayTime.label(due, isAllDay: task.isAllDay)).font(.system(size: 11, weight: .medium)).monospacedDigit()
                    .foregroundStyle(task.isOverdue(at: now) ? .orange : Theme.secondaryText)
            }
            HStack(spacing: 0) {
                IconButton(title: "Important", symbol: task.isImportant ? "flag.fill" : "flag", isSelected: task.isImportant) {
                    agenda.setImportant(!task.isImportant, task)
                }
                if isConfirming {
                    Button("Delete?") { agenda.delete(task) }
                        .buttonStyle(.action(.danger, isCompact: true))
                } else {
                    IconButton(title: "Delete task", symbol: "trash") { isConfirming = true }
                }
            }
            .opacity(isHovering ? 1 : 0)
            .frame(width: isHovering ? nil : 0)
            if !task.isDone { PinButton(pin: Pin(task), pins: pins) }
        }
        .padding(.horizontal, 8)
        .frame(height: 30)
        .background(isHovering ? .white.opacity(0.06) : .clear, in: .rect(cornerRadius: 9, style: .continuous))
        .onHover { hovering in
            isHovering = hovering
            if !hovering { isConfirming = false }
        }
    }
}
