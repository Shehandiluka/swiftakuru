import SwiftUI

/// The keyboard's clipboard history, in the app: search, copy, pin, delete.
/// iOS only lets the keyboard read what was copied while it was open with Full Access, so this is not a
/// history of everything ever copied on the phone — the screen says so.
struct ClipboardManagerView: View {
    @State private var items = ClipboardFile.load()
    @State private var query = ""
    @State private var copied: String?
    @State private var confirmClear = false

    var body: some View {
        List {
            if items.isEmpty {
                Section {
                    Text("තවම මුකුත් නැහැ.").font(.headline)
                    Text("Swift Akuru keyboard එක open කරලා තියෙද්දී copy කරන text මෙතනට එනවා (keyboard එකට \"Allow Full Access\" ඕන). Password, OTP code, card numbers කවදාවත් save වෙන්නේ නැහැ.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            } else {
                let shown = ClipboardFile.sorted(items, matching: query)
                if shown.isEmpty { Text("\"\(query)\" හම්බුණේ නැහැ.").foregroundStyle(.secondary) }
                ForEach(shown) { it in
                    Button { UIPasteboard.general.string = it.text; copied = it.text } label: {
                        HStack(alignment: .top) {
                            if it.pinned { Image(systemName: "pin.fill").foregroundStyle(.orange).font(.caption) }
                            VStack(alignment: .leading, spacing: 3) {
                                Text(it.text).lineLimit(4).foregroundStyle(.primary)
                                Text(copied == it.text ? "✓ Copied" : it.date.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption2).foregroundStyle(copied == it.text ? Color.green : Color.secondary)
                            }
                        }
                    }
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) { change { $0.removeAll { $0.text == it.text } } } label: { Label("මකන්න", systemImage: "trash") }
                    }
                    .swipeActions(edge: .leading) {
                        Button { change { a in if let i = a.firstIndex(where: { $0.text == it.text }) { a[i].pinned.toggle() } } } label: {
                            Label(it.pinned ? "Unpin" : "Pin", systemImage: it.pinned ? "pin.slash" : "pin")
                        }.tint(.orange)
                    }
                }
                Section {
                    Button("Pin නොකරපු ඒවා මකන්න", role: .destructive) { confirmClear = true }
                } footer: { Text("Tap = copy · වමට swipe = pin · දකුණට swipe = මකන්න. Pin කරපු ඒවා auto-delete වෙන්නේ නැහැ.") }
            }
        }
        .searchable(text: $query, prompt: "Clipboard එකේ හොයන්න")
        .navigationTitle("Clipboard")
        .refreshable { items = ClipboardFile.load() }
        .onAppear { items = ClipboardFile.load() }
        .confirmationDialog("Pin නොකරපු clipboard items මකන්නද?", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("මකන්න", role: .destructive) { change { $0.removeAll { !$0.pinned } } }
        }
    }

    /// edit the current file (the keyboard reloads it next time it looks)
    private func change(_ f: (inout [ClipboardFile.Item]) -> Void) {
        var a = ClipboardFile.load()
        f(&a)
        ClipboardFile.save(a)
        items = a
    }
}
