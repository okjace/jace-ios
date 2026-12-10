import SwiftUI

/// Jace Notes: a simple notes app built into Jace (and the example to copy for new built-in apps).
/// Notes stay on this iPhone (UserDefaults).
enum NotesApp {
    static let app = MiniApp(
        id: "notes",
        name: "Notes",
        symbol: "note.text",
        color: Color(red: 0.98, green: 0.78, blue: 0.25),
        description: "Quick notes, saved on this iPhone."
    ) {
        NotesListView()
    }
}

struct Note: Identifiable, Codable, Equatable {
    var id = UUID()
    var text = ""
    var updated = Date()
    var title: String { text.split(separator: "\n").first.map(String.init) ?? "New note" }
}

@MainActor
final class NotesStore: ObservableObject {
    static let shared = NotesStore()
    @Published var notes: [Note] = [] { didSet { save() } }
    private let key = "jace.notes"

    private init() {
        if let data = UserDefaults.standard.data(forKey: key), let saved = try? JSONDecoder().decode([Note].self, from: data) {
            notes = saved
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(notes) { UserDefaults.standard.set(data, forKey: key) }
    }
}

private struct NotesListView: View {
    @ObservedObject private var store = NotesStore.shared

    var body: some View {
        NavigationStack {
            List {
                ForEach($store.notes) { $note in
                    NavigationLink {
                        TextEditor(text: $note.text)
                            .padding(.horizontal)
                            .navigationTitle(note.title)
                            .navigationBarTitleDisplayMode(.inline)
                            .onChange(of: note.text) { _ in note.updated = Date() }
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(note.title).font(.headline).lineLimit(1)
                            Text(note.updated, style: .relative).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { store.notes.remove(atOffsets: $0) }
            }
            .overlay {
                if store.notes.isEmpty { Text("No notes yet").foregroundStyle(.secondary) }
            }
            .navigationTitle("Notes")
            .toolbar {
                Button { store.notes.insert(Note(), at: 0) } label: { Image(systemName: "square.and.pencil") }
            }
        }
    }
}
