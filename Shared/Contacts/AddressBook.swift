import Contacts


/// The names in this device's contacts.
nonisolated enum AddressBook {
    @concurrent
    static func readNames() async throws -> [String] {
        let request = CNContactFetchRequest(
            keysToFetch: [CNContactFormatter.descriptorForRequiredKeys(for: .fullName)]
        )
        var names: Set<String> = []

        try CNContactStore().enumerateContacts(with: request) { contact, _ in
            if let name = CNContactFormatter.string(from: contact, style: .fullName) {
                names.insert(name)
            }
        }

        return sort(names.filter { $0.unicodeScalars.count <= Preferences.longestTerm })
    }

    static func sort(_ names: Set<String>) -> [String] {
        names.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }
}
