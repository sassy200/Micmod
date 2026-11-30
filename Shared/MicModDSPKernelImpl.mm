// Compiled only to host the .hpp's member function definitions
#import "MicModDSPKernel.hpp"

namespace MicMod {

static inline int lowCutToHz(int idx) {
    switch (idx) { case 1: return 75; case 2: return 80; case 3: return 100;
                   case 4: return 150; case 5: return 40; case 6: return 160; default: return 0; }
}

static inline float proxAmountDb(int mode, float scale, float distanceInches) {
    if (distanceInches >= 36.f) return 0.f;
    float amt = (36.f - distanceInches) / 35.f;
    float base;
    switch (mode) {
        case 0: return 0.f;
        case 1: base = 6.f;  break;
        case 2: base = 9.f;  break;
        case 3: base = 12.f; break;
        default: base = 6.f;
    }
    return amt * base * scale;
}

void Kernel::recomputeCoeffs() noexcept {
    int srcId = (int)params[pSourceMic].load();
    int mdlId = (int)params[pModeledMic].load();
    const auto& src = getProfile(srcId);
    const auto& mdl = getProfile(mdlId);

    // Source inverse band EQs
    srcNumBands = src.numBands;
    for (int i = 0; i < srcNumBands; i++) {
        const auto& b = src.bands[i];
        // inverse
        if (b.isShelf) srcBandCoefs[i] = makeHighShelf(sampleRate, b.freq, -b.gainDb);
        else           srcBandCoefs[i] = makePeaking(sampleRate, b.freq, b.q, -b.gainDb);
    }
    for (int i = srcNumBands; i < kMaxBands; i++) srcBandCoefs[i].active = false;

    // Modeled band EQs
    mdlNumBands = mdl.numBands;
    for (int i = 0; i < mdlNumBands; i++) {
        const auto& b = mdl.bands[i];
        if (b.isShelf) mdlBandCoefs[i] = makeHighShelf(sampleRate, b.freq, b.gainDb);
        else           mdlBandCoefs[i] = makePeaking(sampleRate, b.freq, b.q, b.gainDb);
    }
    for (int i = mdlNumBands; i < kMaxBands; i++) mdlBandCoefs[i].active = false;

    // Source low-cut (12 dB/oct => 2nd order) inverse => low shelf boost if applicable
    srcNLC = 0;
    int lcHz = lowCutToHz((int)params[pSourceLowCut].load());
    if (lcHz > 0) {
        // an "inverse" of the source's low-cut = bass boost
        srcLCCoefs[0] = makeLowShelf(sampleRate, (float)lcHz, 3.0f, 0.8f);
        srcNLC = 1;
    }

    mdlNLC = 0;
    int mlcHz = lowCutToHz((int)params[pModeledLowCut].load());
    if (mlcHz > 0) {
        mdlLCCoefs[0] = makeHP(sampleRate, (float)mlcHz);
        mdlNLC = 1;
    }

    // Source proximity - SUBTRACT
    {
        float dist = params[pSourceProx].load();
        float db = -proxAmountDb(src.proximityMode, src.proxScale, dist);
        srcProxCoefs = makeLowShelf(sampleRate, 160.f, db, 0.7f);
    }
    // Modeled proximity - ADD
    {
        float dist = params[pModeledProx].load();
        float db = proxAmountDb(mdl.proximityMode, mdl.proxScale, dist);
        mdlProxCoefs = makeLowShelf(sampleRate, 160.f, db, 0.7f);
    }

    // LR4 crossover 400 Hz (2x Butterworth)
    srcLowCoefs[0]  = makeLP(sampleRate, 400.f);
    srcLowCoefs[1]  = makeLP(sampleRate, 400.f);
    srcHighCoefs[0] = makeHP(sampleRate, 400.f);
    srcHighCoefs[1] = makeHP(sampleRate, 400.f);
    mdlLowCoefs[0]  = makeLP(sampleRate, 400.f);
    mdlLowCoefs[1]  = makeLP(sampleRate, 400.f);
    mdlHighCoefs[0] = makeHP(sampleRate, 400.f);
    mdlHighCoefs[1] = makeHP(sampleRate, 400.f);

    // DC blocker
    dcCoefs = makeDCBlocker(sampleRate);
}

inline float Kernel::processSample(float x, int ch) noexcept {
    // 1) Input gain (smoothed)
    float y = x * sInGain;

    // 2) Source inverse path
    float s = y;
    for (int i = 0; i < srcNumBands; i++) s = processBiquad(srcBandCoefs[i], srcBandState[ch][i], s);
    for (int i = 0; i < srcNLC; i++)      s = processBiquad(srcLCCoefs[i], srcLCState[ch][i], s);
    s = processBiquad(srcProxCoefs, srcProxState[ch], s);

    // 3) Modeled path: start from source-inverse output
    float m = s;
    for (int i = 0; i < mdlNumBands; i++) m = processBiquad(mdlBandCoefs[i], mdlBandState[ch][i], m);
    for (int i = 0; i < mdlNLC; i++)      m = processBiquad(mdlLCCoefs[i], mdlLCState[ch][i], m);
    m = processBiquad(mdlProxCoefs, mdlProxState[ch], m);

    // 4) LR4 band-split on both paths
    float sL1 = processBiquad(srcLowCoefs[0],  srcLowState[ch][0], s);
    float sL  = processBiquad(srcLowCoefs[1],  srcLowState[ch][1], sL1);
    float sH1 = processBiquad(srcHighCoefs[0], srcHighState[ch][0], s);
    float sH  = processBiquad(srcHighCoefs[1], srcHighState[ch][1], sH1);

    float mL1 = processBiquad(mdlLowCoefs[0],  mdlLowState[ch][0], m);
    float mL  = processBiquad(mdlLowCoefs[1],  mdlLowState[ch][1], mL1);
    float mH1 = processBiquad(mdlHighCoefs[0], mdlHighState[ch][0], m);
    float mH  = processBiquad(mdlHighCoefs[1], mdlHighState[ch][1], mH1);

    // 5) Preserve crossfade
    float outLow  = sL * sPb + mL * (1.f - sPb);
    float outHigh = sH * sPt + mH * (1.f - sPt);
    float modeled = outLow + outHigh;

    // 6) Tube saturation
    float sat;
    if (sTube < 0.001f) {
        sat = modeled;
    } else {
        float g = 1.f + sTube * 2.16f;              // 0..+10 dB
        float xd = modeled * g;
        // Asymmetric — 2nd order term for even harmonic
        float pos = fastTanh(xd);
        float neg = fastTanh(xd * 0.95f) * 0.97f;
        float a = (xd >= 0.f) ? pos : neg;
        a += 0.06f * sTube * xd * xd * (xd > 0.f ? 1.f : -1.f);
        sat = a / (1.f + sTube * 0.55f);
    }

    // 7) DC blocker after asymmetric
    sat = processBiquad(dcCoefs, dcState[ch], sat);

    // 8) Auto-gain match
    sat *= sAutoGain;

    // 9) Output attenuator
    float wet = sat * sOutGain;

    // 10) Clickless A/B bypass
    return y * sBypass + wet * (1.f - sBypass);
}

void Kernel::process(AudioBufferList* in, AudioBufferList* out,
                     int inCh, int outCh, int frames) noexcept {
    if (frames <= 0) return;
    if (coeffsDirty.exchange(false)) recomputeCoeffs();

    // Snapshot targets
    float tInGain  = std::pow(10.f, params[pInputGain].load() / 20.f);
    float tOutGain = std::pow(10.f, params[pOutputAtt].load() / 20.f);
    float tTube    = std::clamp(params[pTubeSat].load() / 100.f, 0.f, 1.f);
    float tBypass  = (params[pBypass].load() > 0.5f) ? 1.f : 0.f;
    float tPb      = (params[pPreserveBass].load() > 0.5f) ? 1.f : 0.f;
    float tPt      = (params[pPreserveTreble].load() > 0.5f) ? 1.f : 0.f;
    bool  autoGain = (params[pAutoGain].load() > 0.5f);

    // One-pole smoothing coefficient for ~5 ms
    float coef = 1.f - std::exp(-1.f / (0.005f * sampleRate));
    if (coef > 1.f) coef = 1.f;

    // Auto-gain tracking coefficient (~200 ms)
    float agCoef = 1.f - std::exp(-1.f / (0.200f * sampleRate));

    const float* srcPtrs[kMaxChannels] = {nullptr, nullptr};
    float* dstPtrs[kMaxChannels] = {nullptr, nullptr};
    for (int c = 0; c < inCh && c < kMaxChannels; c++)
        srcPtrs[c] = (const float*)in->mBuffers[c].mData;
    for (int c = 0; c < outCh && c < kMaxChannels; c++)
        dstPtrs[c] = (float*)out->mBuffers[c].mData;

    if (inCh == 1 && outCh >= 2) {
        // Mono → Stereo: process ch 0, duplicate
        const float* src = srcPtrs[0];
        float* d0 = dstPtrs[0];
        float* d1 = dstPtrs[1];
        for (int i = 0; i < frames; i++) {
            sInGain  += (tInGain  - sInGain)  * coef;
            sOutGain += (tOutGain - sOutGain) * coef;
            sTube    += (tTube    - sTube)    * coef;
            sBypass  += (tBypass  - sBypass)  * coef;
            sPb      += (tPb      - sPb)      * coef;
            sPt      += (tPt      - sPt)      * coef;

            float x = src ? src[i] : 0.f;
            if (!std::isfinite(x)) x = 0.f;

            // meters — input
            float ax = std::fabs(x);
            if (ax > peakIn) peakIn = ax;
            rmsIn += (x*x - rmsIn) * 0.0005f;
            if (ax > 0.999f) clipInHold = 1.f;

            float y = processSample(x, 0);
            if (!std::isfinite(y)) y = 0.f;

            // meters — output
            float ay = std::fabs(y);
            if (ay > peakOut) peakOut = ay;
            rmsOut += (y*y - rmsOut) * 0.0005f;
            if (ay > 0.999f) clipOutHold = 1.f;

            if (autoGain) {
                float ratio = (rmsOut > 1e-6f) ? std::sqrt(rmsIn / rmsOut) : 1.f;
                float target = std::clamp(ratio, 0.25f, 4.f);
                sAutoGain += (target - sAutoGain) * agCoef;
            } else {
                sAutoGain += (1.f - sAutoGain) * agCoef;
            }

            d0[i] = y;
            d1[i] = y;
        }
    } else {
        for (int i = 0; i < frames; i++) {
            sInGain  += (tInGain  - sInGain)  * coef;
            sOutGain += (tOutGain - sOutGain) * coef;
            sTube    += (tTube    - sTube)    * coef;
            sBypass  += (tBypass  - sBypass)  * coef;
            sPb      += (tPb      - sPb)      * coef;
            sPt      += (tPt      - sPt)      * coef;

            for (int c = 0; c < outCh; c++) {
                int srcC = (c < inCh) ? c : (inCh - 1);
                float x = (srcPtrs[srcC] ? srcPtrs[srcC][i] : 0.f);
                if (!std::isfinite(x)) x = 0.f;
                float ax = std::fabs(x);
                if (c == 0) {
                    if (ax > peakIn) peakIn = ax;
                    rmsIn += (x*x - rmsIn) * 0.0005f;
                    if (ax > 0.999f) clipInHold = 1.f;
                }
                float y = processSample(x, c);
                if (!std::isfinite(y)) y = 0.f;
                float ay = std::fabs(y);
                if (c == 0) {
                    if (ay > peakOut) peakOut = ay;
                    rmsOut += (y*y - rmsOut) * 0.0005f;
                    if (ay > 0.999f) clipOutHold = 1.f;
                }
                if (dstPtrs[c]) dstPtrs[c][i] = y;
            }
            if (autoGain) {
                float ratio = (rmsOut > 1e-6f) ? std::sqrt(rmsIn / rmsOut) : 1.f;
                float target = std::clamp(ratio, 0.25f, 4.f);
                sAutoGain += (target - sAutoGain) * agCoef;
            } else {
                sAutoGain += (1.f - sAutoGain) * agCoef;
            }
        }
    }

    // Publish meters (peak decays)
    inputPeak.store(peakIn);
    outputPeak.store(peakOut);
    inputRMS.store(std::sqrt(rmsIn));
    outputRMS.store(std::sqrt(rmsOut));
    peakIn *= 0.95f;
    peakOut *= 0.95f;
    if (clipInHold > 0.f)  clipInHold  -= 0.005f; else clipInHold = 0.f;
    if (clipOutHold > 0.f) clipOutHold -= 0.005f; else clipOutHold = 0.f;
}

} // namespace MicMod
