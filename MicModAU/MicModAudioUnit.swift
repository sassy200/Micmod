import AVFoundation
import AudioToolbox

public class MicModAudioUnit: AUAudioUnit {

    private var _inputBus: AUAudioUnitBus!
    private var _outputBus: AUAudioUnitBus!
    private var _inputBusArray: AUAudioUnitBusArray!
    private var _outputBusArray: AUAudioUnitBusArray!
    private let kernelAdapter = MicModDSPKernelAdapter()

    private var _renderBlock: AUInternalRenderBlock!
    private var currentPreset_ = AUAudioUnitPreset(name: "Default", number: 0)

    public override init(componentDescription: AudioComponentDescription,
                         options: AudioComponentInstantiationOptions = []) throws {
        try super.init(componentDescription: componentDescription, options: options)

        let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!
        _inputBus  = try AUAudioUnitBus(format: format)
        _outputBus = try AUAudioUnitBus(format: format)
        _inputBus.maximumChannelCount  = 2
        _outputBus.maximumChannelCount = 2

        _inputBusArray  = AUAudioUnitBusArray(audioUnit: self, busType: .input,  busses: [_inputBus])
        _outputBusArray = AUAudioUnitBusArray(audioUnit: self, busType: .output, busses: [_outputBus])

        buildParameterTree()
        _renderBlock = makeRenderBlock()

        factoryPresets = Presets.all
        currentPreset_ = factoryPresets?.first ?? currentPreset_
    }

    public override var inputBusses:  AUAudioUnitBusArray { _inputBusArray  }
    public override var outputBusses: AUAudioUnitBusArray { _outputBusArray }
    public override var canProcessInPlace: Bool { true }
    public override var channelCapabilities: [NSNumber]? { [1, 1, 1, 2] }
    public override var currentPreset: AUAudioUnitPreset? {
        get { currentPreset_ }
        set {
            guard let preset = newValue, let num = preset.number as Int?,
                  let match = factoryPresets?.first(where: { $0.number == num }) else { return }
            currentPreset_ = match
            Presets.apply(number: num, to: parameterTree)
        }
    }

    public override var fullState: [String : Any]? {
        get {
            var dict: [String: Any] = [:]
            var params: [String: Float] = [:]
            for p in parameterTree?.allParameters ?? [] {
                params["\(p.address)"] = p.value
            }
            dict["parameters"] = params
            if let preset = currentPreset_ as AUAudioUnitPreset? {
                dict["preset"] = preset.number
            }
            return dict
        }
        set {
            guard let dict = newValue else { return }
            if let params = dict["parameters"] as? [String: Float] {
                for (key, val) in params {
                    if let addr = AUParameterAddress(key),
                       let p = parameterTree?.parameter(withAddress: addr) {
                        p.value = val
                    }
                }
            }
            if let num = dict["preset"] as? Int {
                currentPreset_ = factoryPresets?.first(where: { $0.number == num }) ?? currentPreset_
            }
        }
    }

    public override func allocateRenderResources() throws {
        let inFmt  = _inputBus.format
        let outFmt = _outputBus.format
        guard outFmt.commonFormat == .pcmFormatFloat32, !outFmt.isInterleaved else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(kAudioUnitErr_FormatNotSupported))
        }
        if inFmt.commonFormat != .pcmFormatFloat32 {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(kAudioUnitErr_FormatNotSupported))
        }
        kernelAdapter.allocateRenderResources(withSampleRate: outFmt.sampleRate,
                                              frameCount: maximumFramesToRender,
                                              inputChannels: Int32(inFmt.channelCount),
                                              outputChannels: Int32(outFmt.channelCount))
        try super.allocateRenderResources()
    }

    public override func deallocateRenderResources() {
        kernelAdapter.deallocateRenderResources()
        super.deallocateRenderResources()
    }

    public override var internalRenderBlock: AUInternalRenderBlock { _renderBlock }

    public override func reset() { kernelAdapter.reset() }

    // MARK: - Parameters
    private func buildParameterTree() {
        let inputGain = AUParameter(identifier: "inputGain", name: "Input Gain",
            address: 0, min: -18, max: 18, unit: .decibels, unitName: nil,
            flags: [.flag_IsReadable, .flag_IsWritable], valueStrings: nil, dependentParameters: nil)
        inputGain.value = 0

        let sourceMic = AUParameter(identifier: "sourceMic", name: "Source Mic",
            address: 1, min: 0, max: 14, unit: .indexed, unitName: nil,
            flags: [.flag_IsReadable, .flag_IsWritable],
            valueStrings: MicDatabase.sources.map { $0.name }, dependentParameters: nil)
        sourceMic.value = 1

        let srcLowCut = AUParameter(identifier: "sourceLowCut", name: "Source Low-Cut",
            address: 2, min: 0, max: 6, unit: .indexed, unitName: nil,
            flags: [.flag_IsReadable, .flag_IsWritable],
            valueStrings: ["Flat","75 Hz","80 Hz","100 Hz","150 Hz","40 Hz","160 Hz"], dependentParameters: nil)
        srcLowCut.value = 0

        let srcPattern = AUParameter(identifier: "sourcePattern", name: "Source Pattern",
            address: 3, min: 0, max: 3, unit: .indexed, unitName: nil,
            flags: [.flag_IsReadable, .flag_IsWritable],
            valueStrings: ["Omni","Cardioid","Supercardioid","Figure-8"], dependentParameters: nil)
        srcPattern.value = 0

        let srcProx = AUParameter(identifier: "sourceProx", name: "Source Distance",
            address: 4, min: 1, max: 37, unit: .inches, unitName: "in",
            flags: [.flag_IsReadable, .flag_IsWritable], valueStrings: nil, dependentParameters: nil)
        srcProx.value = 6

        let modeledMic = AUParameter(identifier: "modeledMic", name: "Modeled Mic",
            address: 5, min: 0, max: 36, unit: .indexed, unitName: nil,
            flags: [.flag_IsReadable, .flag_IsWritable],
            valueStrings: MicDatabase.modeled.map { $0.name }, dependentParameters: nil)
        modeledMic.value = 0

        let mdlLowCut = AUParameter(identifier: "modeledLowCut", name: "Modeled Low-Cut",
            address: 6, min: 0, max: 6, unit: .indexed, unitName: nil,
            flags: [.flag_IsReadable, .flag_IsWritable],
            valueStrings: ["Flat","75 Hz","80 Hz","100 Hz","150 Hz","40 Hz","160 Hz"], dependentParameters: nil)
        mdlLowCut.value = 0

        let mdlPattern = AUParameter(identifier: "modeledPattern", name: "Modeled Pattern",
            address: 7, min: 0, max: 3, unit: .indexed, unitName: nil,
            flags: [.flag_IsReadable, .flag_IsWritable],
            valueStrings: ["Omni","Cardioid","Supercardioid","Figure-8"], dependentParameters: nil)
        mdlPattern.value = 1

        let mdlProx = AUParameter(identifier: "modeledProx", name: "Modeled Distance",
            address: 8, min: 1, max: 37, unit: .inches, unitName: "in",
            flags: [.flag_IsReadable, .flag_IsWritable], valueStrings: nil, dependentParameters: nil)
        mdlProx.value = 6

        let pBass = AUParameter(identifier: "preserveBass", name: "Preserve Bass",
            address: 9, min: 0, max: 1, unit: .boolean, unitName: nil,
            flags: [.flag_IsReadable, .flag_IsWritable], valueStrings: nil, dependentParameters: nil)
        pBass.value = 0

        let pTreb = AUParameter(identifier: "preserveTreble", name: "Preserve Treble",
            address: 10, min: 0, max: 1, unit: .boolean, unitName: nil,
            flags: [.flag_IsReadable, .flag_IsWritable], valueStrings: nil, dependentParameters: nil)
        pTreb.value = 0

        let tube = AUParameter(identifier: "tubeSat", name: "Tube Saturation",
            address: 11, min: 0, max: 100, unit: .percent, unitName: nil,
            flags: [.flag_IsReadable, .flag_IsWritable], valueStrings: nil, dependentParameters: nil)
        tube.value = 0

        let ag = AUParameter(identifier: "autoGain", name: "Auto-Gain Match",
            address: 12, min: 0, max: 1, unit: .boolean, unitName: nil,
            flags: [.flag_IsReadable, .flag_IsWritable], valueStrings: nil, dependentParameters: nil)
        ag.value = 0

        let outAtt = AUParameter(identifier: "outputAtt", name: "Output Attenuator",
            address: 13, min: -24, max: 0, unit: .decibels, unitName: nil,
            flags: [.flag_IsReadable, .flag_IsWritable], valueStrings: nil, dependentParameters: nil)
        outAtt.value = 0

        let bypass = AUParameter(identifier: "bypass", name: "Bypass",
            address: 14, min: 0, max: 1, unit: .boolean, unitName: nil,
            flags: [.flag_IsReadable, .flag_IsWritable], valueStrings: nil, dependentParameters: nil)
        bypass.value = 0

        let tree = AUParameterTree.createTree(withChildren: [
            inputGain, sourceMic, srcLowCut, srcPattern, srcProx,
            modeledMic, mdlLowCut, mdlPattern, mdlProx,
            pBass, pTreb, tube, ag, outAtt, bypass
        ])

        tree.implementorValueObserver = { [weak self] param, value in
            self?.kernelAdapter.setParameter(param.address, value: value)
        }
        tree.implementorValueProvider = { [weak self] param in
            self?.kernelAdapter.getParameter(param.address) ?? 0
        }
        parameterTree = tree

        // Prime kernel with defaults
        for p in tree.allParameters {
            kernelAdapter.setParameter(p.address, value: p.value)
        }
    }

    // MARK: - Render block
    private func makeRenderBlock() -> AUInternalRenderBlock {
        let block = kernelAdapter.internalRenderBlock()
        return block
    }

    // MARK: - Metering accessors
    public var inputPeak:  Float { kernelAdapter.inputPeak()  }
    public var inputRMS:   Float { kernelAdapter.inputRMS()   }
    public var outputPeak: Float { kernelAdapter.outputPeak() }
    public var outputRMS:  Float { kernelAdapter.outputRMS()  }
}
