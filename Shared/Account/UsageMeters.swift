import SwiftUI


struct UsageMeters: View {
    let usage: Usage

    var body: some View {
        VStack(spacing: 20) {
            ForEach(usage.meters, id: \.title) { meter in
                VStack(spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(meter.title)
                            .fontWeight(.medium)
                        Spacer()
                        Text(meter.summary)
                            .foregroundStyle(Color.faded)
                            .monospacedDigit()
                    }
                    Capsule()
                        .fill(Color.fill)
                        .overlay(alignment: .leading) {
                            GeometryReader { track in
                                Capsule()
                                    .fill(Color.brand)
                                    .frame(width: track.size.width * meter.share)
                            }
                        }
                        .frame(height: 6)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}


/// How much of today's limit is used, for whichever limit is closer.
struct UsageRing: View {
    let usage: Usage?

    var body: some View {
        let share = usage?.meters.map(\.share).max() ?? 0

        Circle()
            .stroke(Color.ink.opacity(0.18), lineWidth: 2.5)
            .overlay {
                Circle()
                    .trim(to: share)
                    .stroke(Color.brand, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .padding(1.25)
            .accessibilityHidden(true)
    }
}


nonisolated extension Usage {
    struct Meter {
        let title: String
        let used: Double
        let limit: Double
        let unit: String

        var share: Double {
            min(used / max(limit, 1), 1)
        }

        var summary: String {
            "\(format(used)) of \(format(limit)) \(unit)"
        }

        private func format(_ value: Double) -> String {
            value.formatted(.number.precision(.fractionLength(0)))
        }
    }

    var meters: [Meter] {
        [
            Meter(title: "Audio", used: audioMinutes, limit: audioMinutesLimit, unit: "minutes"),
            Meter(title: "Text", used: correctedCharacters, limit: correctedCharactersLimit, unit: "characters"),
        ]
    }

    /// The service counts each day in UTC.
    static func describeReset() -> String {
        "Resets at \(nextReset(after: .now).formatted(date: .omitted, time: .shortened))."
    }

    static func nextReset(after date: Date) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let today = calendar.startOfDay(for: date)
        return calendar.date(byAdding: .day, value: 1, to: today) ?? date
    }
}
