import SwiftUI


struct Sidebar: View {
    let model: AppModel
    @Binding var page: Page

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Orb()
                    .frame(width: 20)
                Text("Yap")
                    .font(.title3.weight(.semibold))
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 12)

            SidebarButton(title: "Home", isOpen: page == .home) {
                Image(systemName: "house")
            } action: {
                page = .home
            }
            SidebarButton(title: "Instructions", isOpen: page == .instructions) {
                Image(systemName: "pencil.line")
            } action: {
                page = .instructions
            }

            Spacer()

            SidebarButton(title: "Usage", isOpen: page == .usage) {
                UsageRing(usage: model.accountStatus.usage)
                    .frame(width: 15, height: 15)
            } action: {
                page = .usage
            }
            .help(usageSummary)
            AccountMenu(model: model, page: $page)
        }
        // The window's buttons are above the logo.
        .padding(.top, 44)
        .padding([.horizontal, .bottom], 10)
        .frame(width: 216)
    }

    private var usageSummary: String {
        guard let usage = model.accountStatus.usage else {
            return "Usage"
        }

        return usage.meters.map(\.summary).joined(separator: "\n")
    }
}


private struct SidebarButton<Icon: View>: View {
    let title: String
    let isOpen: Bool
    @ViewBuilder let icon: Icon
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            SidebarLabel(title: title, isHighlighted: isOpen || isHovered) {
                icon
            }
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isOpen ? .isSelected : [])
    }
}


private struct SidebarLabel<Icon: View>: View {
    let title: String
    let isHighlighted: Bool
    @ViewBuilder let icon: Icon

    var body: some View {
        HStack(spacing: 10) {
            icon
                .frame(width: 20)
            Text(title)
                .fontWeight(.medium)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .frame(height: 34)
        .background(isHighlighted ? Color.fill : .clear, in: .capsule)
        .contentShape(.capsule)
    }
}


private struct AccountMenu: View {
    let model: AppModel
    @Binding var page: Page

    @State private var isHovered = false

    var body: some View {
        Menu {
            Button("Settings", systemImage: "gearshape") {
                page = .settings
            }
            Button("Log out", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                Task { await model.logOut() }
            }
        } label: {
            SidebarLabel(title: email, isHighlighted: page == .settings || isHovered) {
                Text(email.prefix(1).uppercased())
                    .font(.caption.weight(.semibold))
                    .frame(width: 24, height: 24)
                    .background(Color.ink.opacity(0.12), in: .circle)
            }
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .onHover { isHovered = $0 }
        .accessibilityLabel("Account")
    }

    private var email: String {
        model.accountStatus.account?.email ?? "Account"
    }
}


/// Shows whichever limit is closer.
private struct UsageRing: View {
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
