import AppKit
import SwiftUI
import VolumePadCore

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var status: AppStatus

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("VolumePad")
                    .font(.headline)
                Spacer()
                Toggle("Enable VolumePad", isOn: $settings.isEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }

            TrackpadDiagram(
                zoneWidth: CGFloat(settings.regionPercent / 100),
                aspect: CGFloat(status.padAspect),
                touches: status.touches,
                isEnabled: settings.isEnabled)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Edge region")
                    Spacer()
                    Text("\(Int(settings.regionPercent))%")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                // Rounded here rather than with `step:`, which would draw a tick mark for every percent.
                Slider(value: wholePercent, in: AppSettings.regionPercentRange)
                    .labelsHidden()
                    .accessibilityLabel("Edge region")
            }

            if !status.trackpadFound {
                Notice(text: "No built-in trackpad was found, so slides won't work on this Mac.")
            }
            if !status.cursorControlAllowed {
                Notice(text: "Allow VolumePad in Accessibility so the cursor stays put while you slide.") {
                    Button("Open Accessibility Settings", action: openAccessibilitySettings)
                        .buttonStyle(.link)
                }
            }

            Divider()

            SwitchRow(title: "Haptic feedback", isOn: $settings.hapticsEnabled)
            if settings.hapticsEnabled {
                HStack {
                    Text("Strength")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Picker("Haptic strength", selection: $settings.hapticStrength) {
                        ForEach(HapticStrength.allCases) { strength in
                            Text(strength.title).tag(strength)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .controlSize(.small)
                    .fixedSize()
                }
            }
            SwitchRow(title: "Show volume overlay", isOn: $settings.showsHUD)
            SwitchRow(title: "Launch at login", isOn: $settings.launchesAtLogin)

            Divider()

            Button("Quit VolumePad") {
                NSApp.terminate(nil)
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .frame(width: 280)
    }

    private var wholePercent: Binding<Double> {
        Binding(
            get: { settings.regionPercent },
            set: { settings.regionPercent = $0.rounded() })
    }

    private func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}

private struct SwitchRow: View {
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            Toggle(title, isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
        }
    }
}

private struct Notice<Action: View>: View {
    let text: String
    @ViewBuilder var action: () -> Action

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text(text)
                    .fixedSize(horizontal: false, vertical: true)
                action()
            }
        }
        .font(.callout)
    }
}

extension Notice where Action == EmptyView {
    init(text: String) {
        self.init(text: text, action: { EmptyView() })
    }
}

/// The trackpad with its slide zone marked and any fingers currently on it, so the setting can be
/// judged against where a finger actually lands.
private struct TrackpadDiagram: View {
    let zoneWidth: CGFloat
    let aspect: CGFloat
    let touches: [TouchSample]
    let isEnabled: Bool

    private let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let zone = size.width * zoneWidth
            ZStack(alignment: .topLeading) {
                Rectangle()
                    .fill(.quaternary)
                Rectangle()
                    .fill(Color.accentColor.opacity(isEnabled ? 0.4 : 0.12))
                    .frame(width: zone, height: size.height)
                    .offset(x: size.width - zone)
                if zone >= 16 {
                    Image(systemName: "arrow.up.and.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(isEnabled ? Color.accentColor : Color.secondary)
                        .position(x: size.width - zone / 2, y: size.height / 2)
                }
                ForEach(touches, id: \.id) { touch in
                    Circle()
                        .fill(CGFloat(touch.x) >= 1 - zoneWidth ? Color.accentColor : Color.secondary)
                        .frame(width: 14, height: 14)
                        .position(x: CGFloat(touch.x) * size.width, y: CGFloat(1 - touch.y) * size.height)
                }
            }
        }
        .aspectRatio(aspect, contentMode: .fit)
        .clipShape(shape)
        .overlay(shape.strokeBorder(.separator))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Trackpad, with the slide zone along the right edge")
    }
}
