import SwiftUI
import AudioToolbox

struct ConsoleView: View {
    weak var audioUnit: MicModAudioUnit?
    @State private var refreshTick = 0
    @State private var timer: Timer?

    var body: some View {
        GeometryReader { geo in
            let compact = geo.size.height < 280
            ZStack {
                Color(white: 0.05)
                if compact {
                    CompactStrip(audioUnit: audioUnit)
                } else {
                    FullConsole(audioUnit: audioUnit)
                }
            }
            .onAppear(perform: startTimer)
            .onDisappear(perform: stopTimer)
        }
    }

    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0/30.0, repeats: true) { _ in
            refreshTick &+= 1
        }
    }
    private func stopTimer() { timer?.invalidate(); timer = nil }
}

// MARK: - Compact tile view
struct CompactStrip: View {
    weak var audioUnit: MicModAudioUnit?
    var body: some View {
        HStack(spacing: 12) {
            SelectorPill(title: "Model",
                         value: get(.modeledMic),
                         values: MicDatabase.modeled.map { $0.name },
                         onChange: { set(.modeledMic, Float($0)) })
            KnobView(label: "Prox",
                     min: 1, max: 36, default: 6, value: get(.modeledProx),
                     suffix: "\"", onChange: { set(.modeledProx, Float($0)) })
            KnobView(label: "Tube",
                     min: 0, max: 100, default: 0, value: get(.tubeSat),
                     suffix: "%", onChange: { set(.tubeSat, Float($0)) })
            OutputMeterView(audioUnit: audioUnit)
        }.padding(10)
    }
    func get(_ a: ParamAddress) -> Double { Double(audioUnit?.parameterTree?.parameter(withAddress: a.rawValue)?.value ?? 0) }
    func set(_ a: ParamAddress, _ v: Float) { audioUnit?.parameterTree?.parameter(withAddress: a.rawValue)?.value = v }
}

// MARK: - Full details view
struct FullConsole: View {
    weak var audioUnit: MicModAudioUnit?
    @State private var refreshTick = 0

    var body: some View {
        VStack(spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                // LEFT — Source
                VStack(spacing: 6) {
                    Text("SOURCE MIC").font(.caption2).foregroundColor(.gray)
                    SelectorPill(title: "Source",
                                 value: get(.sourceMic),
                                 values: MicDatabase.sources.map { $0.name },
                                 onChange: { set(.sourceMic, Float($0)) })
                    SelectorPill(title: "Low-Cut",
                                 value: get(.sourceLowCut),
                                 values: MicDatabase.allLowCuts.map { $0.0 },
                                 onChange: { set(.sourceLowCut, Float($0)) })
                    SelectorPill(title: "Pattern",
                                 value: get(.sourcePattern),
                                 values: MicDatabase.allPatterns.map { $0.0 },
                                 onChange: { set(.sourcePattern, Float($0)) })
                    KnobView(label: "Prox", min: 1, max: 36, default: 6,
                             value: get(.sourceProx), suffix: "\"",
                             onChange: { set(.sourceProx, Float($0)) })
                }.frame(maxWidth: .infinity)

                // CENTER — EQ graph + capsule gauge + input pill
                VStack(spacing: 6) {
                    EQGraphView(audioUnit: audioUnit)
                        .frame(height: 90)
                    CapsuleDistanceGauge(sourceIn: get(.sourceProx), modelIn: get(.modeledProx))
                        .frame(height: 40)
                    InputPill(audioUnit: audioUnit, refreshTick: refreshTick)
                }.frame(maxWidth: .infinity)

                // RIGHT — Modeled
                VStack(spacing: 6) {
                    Text("MODELED MIC").font(.caption2).foregroundColor(.gray)
                    SelectorPill(title: "Model",
                                 value: get(.modeledMic),
                                 values: MicDatabase.modeled.map { $0.name },
                                 onChange: { set(.modeledMic, Float($0)) })
                    MicSilhouetteView()
                        .frame(height: 44)
                    SelectorPill(title: "Low-Cut",
                                 value: get(.modeledLowCut),
                                 values: MicDatabase.allLowCuts.map { $0.0 },
                                 onChange: { set(.modeledLowCut, Float($0)) })
                    SelectorPill(title: "Pattern",
                                 value: get(.modeledPattern),
                                 values: MicDatabase.allPatterns.map { $0.0 },
                                 onChange: { set(.modeledPattern, Float($0)) })
                    KnobView(label: "Prox", min: 1, max: 36, default: 6,
                             value: get(.modeledProx), suffix: "\"",
                             onChange: { set(.modeledProx, Float($0)) })
                }.frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 8)

            // BOTTOM bar
            HStack(spacing: 8) {
                KnobView(label: "In", min: -18, max: 18, default: 0,
                         value: get(.inputGain), suffix: "dB",
                         onChange: { set(.inputGain, Float($0)) })
                InputMeterView(audioUnit: audioUnit)

                ToggleChip(label: "Bass", value: get(.preserveBass) > 0.5) { set(.preserveBass, $0 ? 1 : 0) }
                ToggleChip(label: "Treble", value: get(.preserveTreble) > 0.5) { set(.preserveTreble, $0 ? 1 : 0) }

                KnobView(label: "Tube", min: 0, max: 100, default: 0,
                         value: get(.tubeSat), suffix: "%",
                         onChange: { set(.tubeSat, Float($0)) })
                ToggleChip(label: "Auto", value: get(.autoGain) > 0.5) { set(.autoGain, $0 ? 1 : 0) }
                KnobView(label: "Out", min: -24, max: 0, default: 0,
                         value: get(.outputAtt), suffix: "dB",
                         onChange: { set(.outputAtt, Float($0)) })
                OutputMeterView(audioUnit: audioUnit)
                ToggleChip(label: "Byp", value: get(.bypass) > 0.5) { set(.bypass, $0 ? 1 : 0) }
            }
            .padding(8)
            .background(Color(white: 0.1))
        }
    }

    func get(_ a: ParamAddress) -> Double {
        Double(audioUnit?.parameterTree?.parameter(withAddress: a.rawValue)?.value ?? 0)
    }
    func set(_ a: ParamAddress, _ v: Float) {
        audioUnit?.parameterTree?.parameter(withAddress: a.rawValue)?.value = v
    }
}
