#import "MicModDSPKernelAdapter.h"
#import "MicModDSPKernel.hpp"
#import <memory>
#import <vector>

@implementation MicModDSPKernelAdapter {
    std::unique_ptr<MicMod::Kernel> _kernel;
    AUAudioFrameCount _maxFrames;
    AudioBufferList* _scratch;
    int _inChannels;
    int _outChannels;
}

- (instancetype)init {
    if (self = [super init]) {
        _kernel = std::make_unique<MicMod::Kernel>();
        _maxFrames = MicMod::kMaxFrames;
        _scratch = nullptr;
        _inChannels = 2;
        _outChannels = 2;
    }
    return self;
}

- (void)dealloc { [self deallocateRenderResources]; }

- (void)setParameter:(AUParameterAddress)address value:(AUValue)value {
    _kernel->parameterChanged((int)address, value);
}

- (AUValue)getParameter:(AUParameterAddress)address {
    if (address >= MicMod::kNumParams) return 0.f;
    return _kernel->params[address].load();
}

- (void)allocateRenderResourcesWithSampleRate:(double)sampleRate
                                   frameCount:(AUAudioFrameCount)frameCount
                                inputChannels:(int)inputChannels
                               outputChannels:(int)outputChannels {
    [self deallocateRenderResources];

    _maxFrames   = std::max<AUAudioFrameCount>(frameCount, MicMod::kMaxFrames);
    _inChannels  = std::max(1, std::min(inputChannels, MicMod::kMaxChannels));
    _outChannels = std::max(1, std::min(outputChannels, MicMod::kMaxChannels));

    _kernel->allocate((int)_maxFrames);
    _kernel->setSampleRate(sampleRate);
    _kernel->reset();

    // Allocate scratch AudioBufferList holding max(inChannels, outChannels) buffers
    int nCh = std::max(_inChannels, _outChannels);
    size_t size = sizeof(AudioBufferList) + (nCh - 1) * sizeof(AudioBuffer);
    _scratch = (AudioBufferList*)calloc(1, size);
    _scratch->mNumberBuffers = (UInt32)nCh;
    for (int i = 0; i < nCh; i++) {
        _scratch->mBuffers[i].mNumberChannels = 1;
        _scratch->mBuffers[i].mDataByteSize   = _maxFrames * sizeof(float);
        _scratch->mBuffers[i].mData           = calloc(_maxFrames, sizeof(float));
    }
}

- (void)deallocateRenderResources {
    if (_scratch) {
        for (UInt32 i = 0; i < _scratch->mNumberBuffers; i++) free(_scratch->mBuffers[i].mData);
        free(_scratch);
        _scratch = nullptr;
    }
}

- (void)reset { _kernel->reset(); }

- (AUInternalRenderBlock)internalRenderBlock {
    __block MicMod::Kernel* kernel = _kernel.get();
    __block AudioBufferList* scratch = _scratch;
    __block AUAudioFrameCount maxFrames = _maxFrames;
    __block int inChCached = _inChannels;
    __block int outChCached = _outChannels;

    return ^OSStatus(AudioUnitRenderActionFlags* actionFlags,
                     const AudioTimeStamp* timestamp,
                     AUAudioFrameCount frameCount,
                     NSInteger outputBusNumber,
                     AudioBufferList* outputData,
                     const AURenderEvent* realtimeEventListHead,
                     AURenderPullInputBlock pullInputBlock) {
        if (!pullInputBlock || !outputData) return kAudioUnitErr_NoConnection;
        if (frameCount > maxFrames) return kAudioUnitErr_TooManyFramesToProcess;

        // Update parameters from AUParameterEvents
        if (realtimeEventListHead) {
            const AURenderEvent* ev = realtimeEventListHead;
            while (ev) {
                if (ev->head.eventType == AURenderEventParameter && ev->parameter.parameterAddress < MicMod::kNumParams) {
                    kernel->params[ev->parameter.parameterAddress].store(ev->parameter.value);
                } else if (ev->head.eventType == AURenderEventParameterRamp) {
                    // End-of-ramp value; smoothing handles transitions
                    kernel->params[ev->parameter.parameterAddress].store(ev->parameterRamp.value);
                }
                ev = ev->head.next;
                if (!ev) break;
            }
        }

        // Prepare scratch AudioBufferList
        scratch->mNumberBuffers = (UInt32)inChCached;
        for (int i = 0; i < inChCached; i++) {
            scratch->mBuffers[i].mNumberChannels = 1;
            scratch->mBuffers[i].mDataByteSize = frameCount * sizeof(float);
        }

        // Pull input from upstream
        OSStatus err = pullInputBlock(actionFlags, timestamp, frameCount, 0, scratch);
        if (err != noErr) return err;

        // Ensure output buffers have memory
        for (int i = 0; i < outChCached; i++) {
            if (outputData->mBuffers[i].mData == nullptr) {
                int idx = (i < inChCached) ? i : (inChCached - 1);
                outputData->mBuffers[i].mData = scratch->mBuffers[idx].mData;
                outputData->mBuffers[i].mDataByteSize = frameCount * sizeof(float);
                outputData->mBuffers[i].mNumberChannels = 1;
            }
        }

        kernel->process(scratch, outputData, inChCached, outChCached, (int)frameCount);
        return noErr;
    };
}

- (float)inputPeak  { return _kernel->inputPeak.load(); }
- (float)inputRMS   { return _kernel->inputRMS.load(); }
- (float)outputPeak { return _kernel->outputPeak.load(); }
- (float)outputRMS  { return _kernel->outputRMS.load(); }

@end
