import Contacts
import ContactsUI
import SwiftUI


struct KnowledgePage: View {
    let preferences: Preferences

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ContactsCard(preferences: preferences)
            KnowledgeCard(preferences: preferences)
        }
        .settingPage("Custom knowledge")
    }
}


private struct ContactsCard: View {
    let preferences: Preferences

    @Environment(\.openURL) private var openURL
    @State private var access = CNContactStore.authorizationStatus(for: .contacts)
    @State private var isImporting = false
    @State private var isOpen = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if preferences.contactNames.isEmpty {
                row {
                    if access == .denied {
                        Button("Open Settings") {
                            openURL(URL(string: UIApplication.openSettingsURLString)!)
                        }
                    } else {
                        Button("Import") {
                            Task { await importNames() }
                        }
                        .disabled(isImporting)
                    }
                }
                .buttonStyle(.pill())
            } else {
                Button {
                    isOpen = true
                } label: {
                    row {
                        Text("\(preferences.contactNames.count) imported")
                            .foregroundStyle(Color.faded)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Color.faded)
                    }
                }
            }

            ErrorText(message: errorMessage)
        }
        .navigationDestination(isPresented: $isOpen) {
            ContactsPage(preferences: preferences)
        }
    }

    private func row(@ViewBuilder trailing: () -> some View) -> some View {
        HStack(spacing: 8) {
            Text("Contacts")
            Spacer()
            trailing()
        }
        .frame(minHeight: 44)
        .padding(.vertical, 8)
        .padding(.horizontal, 16)
        .card(padding: 0)
    }

    private func importNames() async {
        isImporting = true
        errorMessage = nil

        defer {
            isImporting = false
            access = CNContactStore.authorizationStatus(for: .contacts)
        }

        do {
            guard try await CNContactStore().requestAccess(for: .contacts) else {
                return
            }

            let names = try await AddressBook.readNames()
            preferences.contactNames = Array(names.prefix(Preferences.mostContacts))

            if names.isEmpty {
                errorMessage = "No contacts found."
            }
        } catch CNError.authorizationDenied {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}


/// All the contacts, with a checkmark next to the imported ones.
private struct ContactsPage: View {
    let preferences: Preferences

    @State private var names: [String]
    @State private var imported: Set<String>
    @State private var search = ""
    @State private var isChoosingMore = false

    private var isFull: Bool {
        imported.count >= Preferences.mostContacts
    }

    private var shownNames: [String] {
        search.isEmpty ? names : names.filter { $0.localizedStandardContains(search) }
    }

    init(preferences: Preferences) {
        self.preferences = preferences
        _names = State(initialValue: preferences.contactNames)
        _imported = State(initialValue: Set(preferences.contactNames))
    }

    var body: some View {
        List {
            Section {
                ForEach(shownNames, id: \.self) { name in
                    let isImported = imported.contains(name)

                    Button {
                        imported.formSymmetricDifference([name])
                    } label: {
                        HStack {
                            Text(name)
                            Spacer()

                            if isImported {
                                Image(systemName: "checkmark")
                                    .fontWeight(.semibold)
                            }
                        }
                    }
                    .disabled(isFull && !isImported)
                    .accessibilityAddTraits(isImported ? .isSelected : [])
                }
            } header: {
                Text(isFull ? "\(imported.count) imported, the most possible" : "\(imported.count) imported")
                    .foregroundStyle(Color.faded)
            }
            .listRowBackground(Color.card)
        }
        .scrollContentBackground(.hidden)
        .background(Color.page)
        .foregroundStyle(Color.ink)
        .searchable(text: $search)
        .navigationTitle("Contacts")
        .toolbarTitleDisplayMode(.inline)
        .toolbar {
            Menu("More", systemImage: "ellipsis") {
                Button("Select all") {
                    imported = Set(names.prefix(Preferences.mostContacts))
                }
                Button("Select none") {
                    imported = []
                }

                if CNContactStore.authorizationStatus(for: .contacts) == .limited {
                    Button("Allow more contacts…") {
                        isChoosingMore = true
                    }
                }
            }
        }
        .contactAccessPicker(isPresented: $isChoosingMore) { _ in
            Task { await loadNames() }
        }
        .task {
            await loadNames()
        }
        .onChange(of: imported) {
            preferences.contactNames = AddressBook.sort(imported)
        }
    }

    // Names stay in the list after their contact is gone, so that they can be removed.
    private func loadNames() async {
        if let savedNames = try? await AddressBook.readNames() {
            names = AddressBook.sort(imported.union(savedNames))
        }
    }
}
