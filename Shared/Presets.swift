import AudioToolbox

enum Presets {
    static let all: [AUAudioUnitPreset] = [
        AUAudioUnitPreset(name: "Modern Rap C-800G",   number: 0),
        AUAudioUnitPreset(name: "Warm R&B U-47",       number: 1),
        AUAudioUnitPreset(name: "Silky Pop 251",       number: 2),
        AUAudioUnitPreset(name: "Broadcast SM-7B",     number: 3),
        AUAudioUnitPreset(name: "Vintage Soul 4038",   number: 4),
        AUAudioUnitPreset(name: "iPad Mic Studio Polish", number: 5),
    ]

    static func apply(number: Int, to tree: AUParameterTree?) {
        guard let tree = tree else { return }
        func set(_ addr: AUParameterAddress, _ v: Float) {
            tree.parameter(withAddress: addr)?.value = v
        }
        switch number {
        case 0: // Modern Rap C-800G
            set(1, 1)  // source: iPad built-in
            set(3, 0); set(4, 6); set(2, 0)
            set(5, 23) // C-800G
            set(6, 2); set(7, 1); set(8, 6)
            set(9, 0); set(10, 1)
            set(11, 40); set(12, 1); set(13, -3); set(14, 0)
        case 1: // Warm R&B U-47
            set(1, 1)
            set(5, 20) // U-47
            set(6, 2); set(7, 1); set(8, 4)
            set(9, 1); set(10, 0)
            set(11, 65); set(12, 1); set(13, -2)
        case 2: // Silky Pop 251
            set(1, 1)
            set(5, 24) // ELA M 251
            set(6, 0); set(7, 1); set(8, 10)
            set(9, 0); set(10, 1)
            set(11, 30); set(12, 1); set(13, -2)
        case 3: // Broadcast SM-7B
            set(1, 1)
            set(5, 30) // SM-7B
            set(6, 2); set(7, 1); set(8, 3)
            set(9, 0); set(10, 0)
            set(11, 55); set(12, 1); set(13, -3)
        case 4: // Vintage Soul 4038
            set(1, 1)
            set(5, 34) // 4038
            set(6, 3); set(7, 3); set(8, 12)
            set(9, 1); set(10, 0)
            set(11, 80); set(12, 1); set(13, -4)
        case 5: // iPad Mic Studio Polish
            set(1, 1)
            set(5, 26) // U-87 Ai
            set(6, 2); set(7, 1); set(8, 8)
            set(9, 1); set(10, 1)
            set(11, 25); set(12, 1); set(13, -2)
        default: break
        }
    }
}
