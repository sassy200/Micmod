import SwiftUI
import AudioToolbox

struct SelectorPill: View {
    let title: String
    let value: Double
    let values: [String]
    let onChange: (Int) -> Void
    @State private var showMenu = false

    var body: some View {
        HStack(spacing: 4) {
            Button(action: { onChange(max(0, Int(value) - 1)) }) {
                Image(systemName: "chevron.left").font(.caption2)
            }
            Button(action: { showMenu.toggle() }) {
                Text(displayName).font(.caption).lineLimit(1)
                    .frame(maxWidth: .infinity)
            }
            Button(action: { onChange(min(values.count - 1, Int(value) + 1)) }) {
                Image(systemName: "chevron.right").font(.caption2)
            }
        }
        .padding(.horizontal, 6).padding(.vertical, 4)
        .background(Color(white: 0.15))
        .cornerRadius(6)
        .foregroundColor(.white)
        .hoverEffect(.highlight)
        .popover(isPresented: $showMenu) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(values.enumerated()), id: \.offset) { idx, name in
                        Button(action: {
                            onChange(idx); showMenu = false
                        }) {
                            Text(name).padding(8).frame(maxWidth: .infinity, alignment: .leading)
                        }
                        Divider()
                    }
                }
            }.frame(width: 240)
        }
    }
    private var displayName: String {
        let i = Int(value)
        return (i >= 0 && i < values.count) ? values[i] : "—"
    }
}

struct ToggleChip: View {
    let label: String
    let value: Bool
    let onChange: (Bool) -> Void
    var body: some View {
        Button(action: { onChange(!value) }) {
            Text(label)
                .font(.caption2)
                .padding(.horizontal, 8).padding(.vertical, 6)
                .background(value ? Color.cyan.opacity(0.7) : Color(white: 0.18))
                .foregroundColor(.white)
                .cornerRadius(6)
        }
        .hoverEffect(.highlight)
    }
}

struct InputPill: View {
    weak var audioUnit: MicModAudioUnit?
    var refreshTick: Int
    var body: some View {
        let db = audioUnit.map { 20 * log10(max(0.0001, $0.inputRMS)) } ?? -60
        Text("IN  \(String(format: "%.0f", db)) dBFS")
            .font(.caption2.monospaced())
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(Color(white: 0.12))
            .cornerRadius(4).foregroundColor(.white)
    }
}

struct InputMeterView: View {
    weak var audioUnit: MicModAudioUnit?
    var body: some View {
        MeterBar(level: audioUnit?.inputRMS ?? 0, peak: audioUnit?.inputPeak ?? 0)
            .frame(width: 42, height: 10)
    }
}

struct OutputMeterView: View {
    weak var audioUnit: MicModAudioUnit?
    var body: some View {
        MeterBar(level: audioUnit?.outputRMS ?? 0, peak: audioUnit?.outputPeak ?? 0)
            .frame(width: 42, height: 10)
    }
}

struct MeterBar: View {
    let level: Float
    let peak: Float
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Color(white: 0.15)
                let db = max(-60, 20 * log10(max(0.0001, level)))
                let frac = CGFloat((db + 60) / 60)
                Rectangle().fill(LinearGradient(colors: [.green, .yellow, .red],
                                                startPoint: .leading, endPoint: .trailing))
                    .frame(width: geo.size.width * frac)
            }.cornerRadius(2)
        }
    }
}

struct CapsuleDistanceGauge: View {
    let sourceIn: Double
    let modelIn: Double
    var body: some View {
        HStack(spacing: 6) {
            Text("SRC").font(.system(size: 8)).foregroundColor(.gray)
            gauge(sourceIn).frame(maxWidth: .infinity)
            Text("MDL").font(.system(size: 8)).foregroundColor(.gray)
            gauge(modelIn).frame(maxWidth: .infinity)
        }
    }
    private func gauge(_ inches: Double) -> some View {
        GeometryReader { geo in
            let frac = CGFloat((inches - 1) / 35.0)
            ZStack(alignment: .leading) {
                Capsule().fill(Color(white: 0.15))
                Capsule().fill(Color.cyan.opacity(0.7))
                    .frame(width: max(2, geo.size.width * frac))
            }
        }.frame(height: 6)
    }
}
