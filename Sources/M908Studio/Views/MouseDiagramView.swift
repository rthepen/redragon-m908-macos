import M908Core
import SwiftUI

struct MouseDiagramView: View {
    @Bindable var appState: AppState

    private var profile: M908Profile {
        appState.selectedProfile
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Button Mapping — Profile \(profile.index + 1)")
                            .font(.title2.bold())
                        Text("Click any button on the top or side diagram to customize its onboard binding.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                HStack(alignment: .top, spacing: 24) {
                    topViewCard
                    sideGridCard
                }
            }
            .padding(24)
        }
    }

    private var topViewCard: some View {
        VStack(spacing: 14) {
            Text("Top & Wheel Controls")
                .font(.headline)

            ZStack {
                RoundedRectangle(cornerRadius: 90, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
                    .overlay(
                        RoundedRectangle(cornerRadius: 90, style: .continuous)
                            .strokeBorder(Color.secondary.opacity(0.35), lineWidth: 2)
                    )
                    .frame(width: 240, height: 340)

                VStack(spacing: 12) {
                    // Left, Middle, Right row
                    HStack(spacing: 8) {
                        slotButton(.left, width: 72, height: 78)
                        VStack(spacing: 4) {
                            slotButton(.scrollUp, width: 54, height: 28, compact: true)
                            slotButton(.middle, width: 54, height: 32, compact: true)
                            slotButton(.scrollDown, width: 54, height: 28, compact: true)
                        }
                        slotButton(.right, width: 72, height: 78)
                    }

                    // Fire button (next to left click)
                    HStack {
                        slotButton(.fire, width: 96, height: 36, compact: true)
                        Spacer()
                    }
                    .padding(.horizontal, 18)

                    // DPI+ and DPI-
                    VStack(spacing: 8) {
                        slotButton(.dpiUp, width: 100, height: 36, compact: true)
                        slotButton(.dpiDown, width: 100, height: 36, compact: true)
                    }
                    .padding(.top, 6)

                    Spacer()
                }
                .padding(.top, 26)
                .frame(width: 240, height: 340)
            }
        }
        .padding(18)
        .background(Color(nsColor: .windowBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(Color.secondary.opacity(0.18), lineWidth: 1)
        )
    }

    private var sideGridCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("12-Button Thumb Grid (Side View)")
                .font(.headline)
            Text("4 rows × 3 columns matching the physical M908 side layout, showing each button's function and macro payload.")
                .font(.caption)
                .foregroundStyle(.secondary)

            let rows: [[ButtonSlot]] = [
                [.side1, .side2, .side3],
                [.side4, .side5, .side6],
                [.side7, .side8, .side9],
                [.side10, .side11, .side12],
            ]

            VStack(spacing: 10) {
                ForEach(0..<rows.count, id: \.self) { r in
                    HStack(spacing: 10) {
                        ForEach(rows[r]) { slot in
                            slotButton(slot, width: 128, height: 74)
                        }
                    }
                }
            }
            .padding(16)
            .background(Color(nsColor: .controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(Color.secondary.opacity(0.3), lineWidth: 1.5)
            )
        }
        .padding(18)
        .background(Color(nsColor: .windowBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(Color.secondary.opacity(0.18), lineWidth: 1)
        )
    }

    private func slotButton(_ slot: ButtonSlot, width: CGFloat, height: CGFloat, compact: Bool = false) -> some View {
        let isSelected = appState.selectedSlot == slot
        let action = profile.action(for: slot)
        let macroDetail: String? = {
            if case .macro(let idx, _, _) = action, idx >= 0, idx < appState.config.macros.count {
                return appState.config.macros[idx].summary
            }
            return nil
        }()

        return Button {
            appState.selectedSlot = slot
        } label: {
            VStack(spacing: compact ? 1 : 3) {
                Text(slot.displayName)
                    .font(compact ? .caption2.bold() : .caption.bold())
                    .foregroundStyle(isSelected ? Color.white : Color.secondary)
                    .lineLimit(1)
                Text(action.shortLabel)
                    .font(compact ? .caption2 : .caption.weight(.semibold))
                    .foregroundStyle(isSelected ? Color.white : Color.primary)
                    .lineLimit(1)
                if let macroDetail, !compact {
                    Text(macroDetail)
                        .font(.caption2)
                        .foregroundStyle(isSelected ? Color.white.opacity(0.85) : Color.accentColor)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(5)
            .frame(width: width, height: height)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? Color.accentColor : Color(nsColor: .textBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(isSelected ? Color.accentColor : Color.secondary.opacity(0.3), lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("slot.\(slot.jsonKey)")
        .accessibilityLabel("\(slot.displayName): \(action.shortLabel)")
    }
}
