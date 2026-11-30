import SwiftUI
import AVFoundation
import AudioToolbox

@main
struct MicModHostApp: App {
    var body: some Scene {
        WindowGroup {
            HostRootView()
                .preferredColorScheme(.dark)
        }
    }
}

struct HostRootView: View {
    @State private var auVC: UIViewController?
    @State private var errorMessage: String?
    @State private var micOn = false
    @State private var engine = AVAudioEngine()

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Color.black
                if let vc = auVC {
                    AUViewControllerWrapper(controller: vc)
                } else {
                    ProgressView("Loading AUv3…")
                }
            }
            HStack {
                Toggle("Live Mic Monitor (headphones recommended)", isOn: $micOn)
                    .onChange(of: micOn) { _, on in toggle(on) }
            }
            .padding(10)
            .background(Color(white: 0.1))
            if let err = errorMessage {
                Text(err).foregroundColor(.red).font(.caption).padding(4)
            }
        }
        .onAppear(perform: loadAU)
    }

    private func loadAU() {
        let desc = AudioComponentDescription(
            componentType: kAudioUnitType_Effect,
            componentSubType: 0x6d636d6d,       // 'mcmm'
            componentManufacturer: 0x416e7472,  // 'Antr'
            componentFlags: 0, componentFlagsMask: 0)
        AVAudioUnit.instantiate(with: desc, options: []) { avUnit, err in
            guard let avUnit else {
                DispatchQueue.main.async {
                    self.errorMessage = "AU not registered yet. Force-quit and relaunch once."
                }
                return
            }
            avUnit.auAudioUnit.requestViewController { vc in
                DispatchQueue.main.async { self.auVC = vc }
            }
        }
    }

    private func toggle(_ on: Bool) {
        if on { startMonitor() } else { stopMonitor() }
    }

    private func startMonitor() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default,
                                    options: [.allowBluetooth, .defaultToSpeaker])
            try session.setActive(true)
            let outputs = session.currentRoute.outputs
            let hasHP = outputs.contains {
                [.headphones, .bluetoothA2DP, .bluetoothHFP, .usbAudio].contains($0.portType)
            }
            if !hasHP {
                errorMessage = "⚠️ Connect headphones first (feedback protection)."
                try session.overrideOutputAudioPort(.none)
                micOn = false
                return
            }
            let eng = AVAudioEngine()
            let input = eng.inputNode
            let fmt = input.inputFormat(forBus: 0)
            input.installTap(onBus: 0, bufferSize: 1024, format: fmt) { _, _ in }
            try eng.start()
            engine = eng
            errorMessage = nil
        } catch {
            errorMessage = "Mic: \(error.localizedDescription)"
            micOn = false
        }
    }

    private func stopMonitor() {
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
    }
}

struct AUViewControllerWrapper: UIViewControllerRepresentable {
    let controller: UIViewController
    func makeUIViewController(context: Context) -> UIViewController { controller }
    func updateUIViewController(_ vc: UIViewController, context: Context) {}
}
