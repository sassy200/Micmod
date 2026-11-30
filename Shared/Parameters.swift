import Foundation
import AudioToolbox

enum ParamAddress: AUParameterAddress {
    case inputGain = 0, sourceMic, sourceLowCut, sourcePattern, sourceProx
    case modeledMic, modeledLowCut, modeledPattern, modeledProx
    case preserveBass, preserveTreble, tubeSat, autoGain, outputAtt, bypass
}

struct MicEntry: Identifiable {
    let id: Int
    let name: String
    let group: String
    let availableLowCuts: [(String, Int)]   // [(label, index)]
    let availablePatterns: [(String, Int)]
    let defaultPatternIndex: Int
    let fixedPattern: Bool
}

enum MicDatabase {
    // Low-cut index-> (label, hz)
    static let allLowCuts: [(String, Int)] = [
        ("Flat", 0), ("40 Hz", 5), ("75 Hz", 1), ("80 Hz", 2),
        ("100 Hz", 3), ("150 Hz", 4), ("160 Hz", 6)
    ]

    static let allPatterns: [(String, Int)] = [
        ("Omni", 0), ("Cardioid", 1), ("Supercardioid", 2), ("Figure-8", 3)
    ]

    static let sources: [MicEntry] = [
        MicEntry(id: 0, name: "Bypass", group: "Bypass",
                 availableLowCuts: allLowCuts, availablePatterns: allPatterns,
                 defaultPatternIndex: 0, fixedPattern: false),
        MicEntry(id: 1, name: "iPad 9 Built-in Mic", group: "Apple",
                 availableLowCuts: allLowCuts, availablePatterns: [("Omni", 0)],
                 defaultPatternIndex: 0, fixedPattern: true),
        MicEntry(id: 2, name: "EarPods / Wired Headset Mic", group: "Apple",
                 availableLowCuts: allLowCuts, availablePatterns: [("Omni", 0)],
                 defaultPatternIndex: 0, fixedPattern: true),
        MicEntry(id: 3, name: "Generic Condenser", group: "Generic",
                 availableLowCuts: allLowCuts, availablePatterns: allPatterns,
                 defaultPatternIndex: 1, fixedPattern: false),
        MicEntry(id: 4, name: "Generic Dynamic", group: "Generic",
                 availableLowCuts: allLowCuts, availablePatterns: allPatterns,
                 defaultPatternIndex: 1, fixedPattern: false),
        MicEntry(id: 5, name: "Generic Ribbon", group: "Generic",
                 availableLowCuts: allLowCuts, availablePatterns: allPatterns,
                 defaultPatternIndex: 3, fixedPattern: false),
        MicEntry(id: 6, name: "Shure SM58", group: "Dynamic",
                 availableLowCuts: allLowCuts, availablePatterns: allPatterns,
                 defaultPatternIndex: 1, fixedPattern: false),
        MicEntry(id: 7, name: "Shure SM57", group: "Dynamic",
                 availableLowCuts: allLowCuts, availablePatterns: allPatterns,
                 defaultPatternIndex: 1, fixedPattern: false),
        MicEntry(id: 8, name: "Shure SM7B", group: "Dynamic",
                 availableLowCuts: allLowCuts, availablePatterns: allPatterns,
                 defaultPatternIndex: 1, fixedPattern: false),
        MicEntry(id: 9, name: "Rode NT1-A", group: "Condenser",
                 availableLowCuts: allLowCuts, availablePatterns: allPatterns,
                 defaultPatternIndex: 1, fixedPattern: false),
        MicEntry(id: 10, name: "AT2020", group: "Condenser",
                 availableLowCuts: allLowCuts, availablePatterns: allPatterns,
                 defaultPatternIndex: 1, fixedPattern: false),
        MicEntry(id: 11, name: "Neumann TLM 102", group: "Condenser",
                 availableLowCuts: allLowCuts, availablePatterns: allPatterns,
                 defaultPatternIndex: 1, fixedPattern: false),
        MicEntry(id: 12, name: "Neumann TLM 103", group: "Condenser",
                 availableLowCuts: allLowCuts, availablePatterns: allPatterns,
                 defaultPatternIndex: 1, fixedPattern: false),
        MicEntry(id: 13, name: "Sennheiser e835", group: "Dynamic",
                 availableLowCuts: allLowCuts, availablePatterns: allPatterns,
                 defaultPatternIndex: 1, fixedPattern: false),
        MicEntry(id: 14, name: "EV RE20", group: "Dynamic",
                 availableLowCuts: allLowCuts, availablePatterns: allPatterns,
                 defaultPatternIndex: 0, fixedPattern: true),
    ]

    static let modeled: [MicEntry] = [
        MicEntry(id: 0, name: "Bypass", group: "Bypass",
                 availableLowCuts: [("Flat", 0)], availablePatterns: allPatterns,
                 defaultPatternIndex: 1, fixedPattern: false),
        // Tube condensers
        MicEntry(id: 20, name: "U-47 Vintage Tube", group: "Tube Condenser",
                 availableLowCuts: [("Flat", 0), ("80 Hz", 2), ("100 Hz", 3)], availablePatterns: allPatterns,
                 defaultPatternIndex: 1, fixedPattern: false),
        MicEntry(id: 21, name: "U-67 Classic Tube", group: "Tube Condenser",
                 availableLowCuts: [("Flat", 0), ("80 Hz", 2), ("100 Hz", 3)], availablePatterns: allPatterns,
                 defaultPatternIndex: 1, fixedPattern: false),
        MicEntry(id: 22, name: "M-49 Warm Tube", group: "Tube Condenser",
                 availableLowCuts: [("Flat", 0), ("100 Hz", 3)], availablePatterns: allPatterns,
                 defaultPatternIndex: 1, fixedPattern: false),
        MicEntry(id: 23, name: "C-800G Modern Air", group: "Tube Condenser",
                 availableLowCuts: [("Flat", 0), ("80 Hz", 2), ("100 Hz", 3), ("160 Hz", 6)], availablePatterns: allPatterns,
                 defaultPatternIndex: 1, fixedPattern: false),
        MicEntry(id: 24, name: "ELA M 251 Silky", group: "Tube Condenser",
                 availableLowCuts: [("Flat", 0), ("80 Hz", 2), ("100 Hz", 3)], availablePatterns: allPatterns,
                 defaultPatternIndex: 1, fixedPattern: false),
        MicEntry(id: 25, name: "C-12 VR Bright", group: "Tube Condenser",
                 availableLowCuts: [("Flat", 0), ("80 Hz", 2), ("100 Hz", 3)], availablePatterns: allPatterns,
                 defaultPatternIndex: 1, fixedPattern: false),
        // FET
        MicEntry(id: 26, name: "U-87 Ai Studio", group: "FET Condenser",
                 availableLowCuts: [("Flat", 0), ("80 Hz", 2), ("100 Hz", 3)], availablePatterns: allPatterns,
                 defaultPatternIndex: 1, fixedPattern: false),
        MicEntry(id: 27, name: "C-414 B-ULS", group: "FET Condenser",
                 availableLowCuts: [("Flat", 0), ("75 Hz", 1), ("150 Hz", 4)], availablePatterns: allPatterns,
                 defaultPatternIndex: 1, fixedPattern: false),
        MicEntry(id: 28, name: "TLM-103 Modern", group: "FET Condenser",
                 availableLowCuts: [("Flat", 0), ("40 Hz", 5), ("100 Hz", 3)], availablePatterns: [("Cardioid", 1)],
                 defaultPatternIndex: 1, fixedPattern: true),
        MicEntry(id: 29, name: "KM-184 Small Diaphragm", group: "FET Condenser",
                 availableLowCuts: [("Flat", 0), ("80 Hz", 2)], availablePatterns: [("Cardioid", 1)],
                 defaultPatternIndex: 1, fixedPattern: true),
        // Dynamics
        MicEntry(id: 30, name: "SM-7B Broadcast", group: "Dynamic",
                 availableLowCuts: [("Flat", 0), ("80 Hz", 2), ("100 Hz", 3)], availablePatterns: [("Cardioid", 1)],
                 defaultPatternIndex: 1, fixedPattern: true),
        MicEntry(id: 31, name: "RE-20 Variable-D", group: "Dynamic",
                 availableLowCuts: [("Flat", 0), ("80 Hz", 2), ("160 Hz", 6)], availablePatterns: [("Omni", 0)],
                 defaultPatternIndex: 0, fixedPattern: true),
        MicEntry(id: 32, name: "MD-421 Classic", group: "Dynamic",
                 availableLowCuts: [("Flat", 0), ("100 Hz", 3)], availablePatterns: [("Cardioid", 1)],
                 defaultPatternIndex: 1, fixedPattern: true),
        MicEntry(id: 33, name: "SM-57 Punch", group: "Dynamic",
                 availableLowCuts: [("Flat", 0), ("100 Hz", 3)], availablePatterns: [("Cardioid", 1)],
                 defaultPatternIndex: 1, fixedPattern: true),
        // Ribbons
        MicEntry(id: 34, name: "4038 Studio Ribbon", group: "Ribbon",
                 availableLowCuts: [("Flat", 0), ("100 Hz", 3), ("160 Hz", 6)], availablePatterns: [("Figure-8", 3)],
                 defaultPatternIndex: 3, fixedPattern: true),
        MicEntry(id: 35, name: "R-121 Modern Ribbon", group: "Ribbon",
                 availableLowCuts: [("Flat", 0), ("100 Hz", 3)], availablePatterns: [("Figure-8", 3)],
                 defaultPatternIndex: 3, fixedPattern: true),
        MicEntry(id: 36, name: "R-44C Classic Ribbon", group: "Ribbon",
                 availableLowCuts: [("Flat", 0), ("100 Hz", 3), ("160 Hz", 6)], availablePatterns: [("Figure-8", 3)],
                 defaultPatternIndex: 3, fixedPattern: true),
    ]
}
