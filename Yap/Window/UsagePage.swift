import SwiftUI


struct UsagePage: View {
    let session: Session

    @State private var usage: Usage?
    @State private var errorMessage: String?

    var body: some View {
        Form {
            Section {
                if let usage {
                    UsageBar(
                        title: "Audio",
                        used: usage.audioMinutes,
                        limit: usage.audioMinutesLimit,
                        unit: "minutes"
                    )
                    UsageBar(
                        title: "Corrections",
                        used: usage.correctedCharacters,
                        limit: usage.correctedCharactersLimit,
                        unit: "characters"
                    )
                } else if errorMessage == nil {
                    ProgressView()
                }

                ErrorText(message: errorMessage)
            } header: {
                Text("Today")
                Text("Resets at \(UsageDay.nextReset(after: .now).formatted(date: .omitted, time: .shortened)).")
            }
        }
        .toolbar {
            Button("Refresh", systemImage: "arrow.clockwise") {
                Task { await load() }
            }
        }
        .task(id: session.token) {
            await load()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await load() }
        }
    }

    private func load() async {
        do {
            usage = try await session.request { try await $0.loadUsage() }
            errorMessage = nil
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}


nonisolated enum UsageDay {
    /// The service counts each day in UTC.
    static func nextReset(after date: Date) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let today = calendar.startOfDay(for: date)
        return calendar.date(byAdding: .day, value: 1, to: today) ?? date
    }
}


private struct UsageBar: View {
    let title: String
    let used: Double
    let limit: Double
    let unit: String

    var body: some View {
        ProgressView(value: min(used, limit), total: max(limit, 1)) {
            HStack {
                Text(title)
                Spacer()
                Text("\(format(used)) of \(format(limit)) \(unit)")
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
    }

    private func format(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...1)))
    }
}
