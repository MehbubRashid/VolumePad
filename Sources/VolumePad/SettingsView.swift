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
                zones: settings.zones,
                aspect: CGFloat(status.padAspect),
                touches: status.touches,
                isEnabled: settings.isEnabled)

            EdgeRow(
                title: "Volume",
                detail: "Right edge",
                isOn: $settings.volumeEnabled,
                regionPercent: $settings.volumeRegionPercent)
            EdgeRow(
                title: "Brightness",
                detail: "Left edge, built-in display",
                isOn: $settings.brightnessEnabled,
                regionPercent: $settings.brightnessRegionPercent)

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
            SwitchRow(title: "Show on-screen overlay", isOn: $settings.showsHUD)
            SwitchRow(title: "Mute while lid is closed", isOn: $settings.mutesWhileLidClosed)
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

    private func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}

/// One edge of the pad: whether it responds to slides, and how far in from the edge.
private struct EdgeRow: View {
    let title: String
    let detail: String
    @Binding var isOn: Bool
    @Binding var regionPercent: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Toggle(title, isOn: $isOn)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }
            if isOn {
                HStack {
                    Text("Width")
                        .foregroundStyle(.secondary)
                    // Rounded here rather than with `step:`, which would draw a tick mark for every percent.
                    Slider(value: wholePercent, in: AppSettings.regionPercentRange)
                        .labelsHidden()
                        .accessibilityLabel("\(title) edge width")
                    // A fixed width, or the slider would change length under the pointer on reaching 10%.
                    Text("\(Int(regionPercent))%")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 30, alignment: .trailing)
                }
            }
        }
    }

    private var wholePercent: Binding<Double> {
        Binding(
            get: { regionPercent },
            set: { regionPercent = $0.rounded() })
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

/// The trackpad with its slide zones marked and any fingers currently on it, so the settings can be
/// judged against where a finger actually lands.
private struct TrackpadDiagram: View {
    let zones: EdgeZones
    let aspect: CGFloat
    let touches: [TouchSample]
    let isEnabled: Bool

    private let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            ZStack(alignment: .topLeading) {
                Rectangle()
                    .fill(.quaternary)
                if let left = zones.left {
                    zone(x: 0, width: size.width * CGFloat(left), height: size.height, symbol: "sun.max.fill")
                }
                if let right = zones.right {
                    let width = size.width * CGFloat(right)
                    zone(x: size.width - width, width: width, height: size.height, symbol: "speaker.fill")
                }
                ForEach(touches, id: \.id) { touch in
                    Circle()
                        .fill(zones.edge(containing: touch.x) != nil ? Color.accentColor : Color.secondary)
                        .frame(width: 14, height: 14)
                        .position(x: CGFloat(touch.x) * size.width, y: CGFloat(1 - touch.y) * size.height)
                }
            }
        }
        .aspectRatio(aspect, contentMode: .fit)
        .clipShape(shape)
        .overlay(shape.strokeBorder(.separator))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Trackpad, with the brightness zone along the left edge and the volume zone along the right")
    }

    /// The symbols are small enough to fit even the narrowest zone the slider allows.
    @ViewBuilder
    private func zone(x: CGFloat, width: CGFloat, height: CGFloat, symbol: String) -> some View {
        Rectangle()
            .fill(Color.accentColor.opacity(isEnabled ? 0.4 : 0.12))
            .frame(width: width, height: height)
            .offset(x: x)
        Image(systemName: symbol)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(isEnabled ? Color.accentColor : Color.secondary)
            .position(x: x + width / 2, y: height / 2)
    }
}
