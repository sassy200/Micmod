#import <Foundation/Foundation.h>
#import <AVFoundation/AVFoundation.h>
#import <AudioToolbox/AudioToolbox.h>

NS_ASSUME_NONNULL_BEGIN

@interface MicModDSPKernelAdapter : NSObject

- (void)setParameter:(AUParameterAddress)address value:(AUValue)value;
- (AUValue)getParameter:(AUParameterAddress)address;

- (void)allocateRenderResourcesWithSampleRate:(double)sampleRate
                                   frameCount:(AUAudioFrameCount)frameCount
                                inputChannels:(int)inputChannels
                               outputChannels:(int)outputChannels;

- (void)deallocateRenderResources;
- (void)reset;
- (AUInternalRenderBlock)internalRenderBlock;

- (float)inputPeak;
- (float)inputRMS;
- (float)outputPeak;
- (float)outputRMS;

@end

NS_ASSUME_NONNULL_END
