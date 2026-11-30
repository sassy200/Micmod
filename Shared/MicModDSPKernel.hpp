#pragma once
#include <array>
#include <atomic>
#include <cmath>
#include <cstring>
#include <algorithm>
#include <initializer_list>
#include <vector>
#include <AudioToolbox/AudioToolbox.h>

namespace MicMod {

constexpr int   kMaxChannels   = 2;
constexpr int   kMaxBands      = 6;
constexpr int   kMaxFrames     = 4096;
constexpr int   kNumParams     = 15;

enum ParamID : int {
    pInputGain = 0, pSourceMic, pSourceLowCut, pSourcePattern, pSourceProx,
    pModeledMic, pModeledLowCut, pModeledPattern, pModeledProx,
    pPreserveBass, pPreserveTreble, pTubeSat, pAutoGain, pOutputAtt, pBypass
};

enum MicId : int {
    MIC_BYPASS = 0,
    SRC_IPAD_BUILTIN = 1, SRC_EARPODS = 2, SRC_GENERIC_COND = 3, SRC_GENERIC_DYN = 4,
    SRC_GENERIC_RIBBON = 5, SRC_SM58 = 6, SRC_SM57 = 7, SRC_SM7B = 8,
    SRC_NT1A = 9, SRC_AT2020 = 10, SRC_TLM102 = 11, SRC_TLM103 = 12,
    SRC_E835 = 13, SRC_RE20 = 14,
    MDL_U47 = 20, MDL_U67 = 21, MDL_M49 = 22, MDL_C800G = 23, MDL_ELA251 = 24, MDL_C12 = 25,
    MDL_U87AI = 26, MDL_C414BULS = 27, MDL_TLM103 = 28, MDL_KM184 = 29,
    MDL_SM7B = 30, MDL_RE20 = 31, MDL_MD421 = 32, MDL_SM57 = 33,
    MDL_4038 = 34, MDL_R121 = 35, MDL_R44C = 36,
    MIC_ID_MAX = 40
};

// -------------------------------------------------------------------- biquad
struct BiquadCoeffs { float b0=1.f,b1=0,b2=0,a1=0,a2=0; bool active=false; };
struct BiquadState  { float x1=0,x2=0,y1=0,y2=0; };

inline float processBiquad(const BiquadCoeffs& c, BiquadState& s, float x) noexcept {
    if (!c.active) return x;
    float y = c.b0*x + c.b1*s.x1 + c.b2*s.x2 - c.a1*s.y1 - c.a2*s.y2;
    s.x2 = s.x1; s.x1 = x; s.y2 = s.y1; s.y1 = y;
    return y;
}

inline BiquadCoeffs makePeaking(float sr, float f, float q, float db) {
    BiquadCoeffs c; if (std::fabs(db) < 0.001f) return c;
    float A = std::pow(10.f, db/40.f);
    float w0 = 6.2831853f * f / sr, cw = std::cos(w0), sw = std::sin(w0);
    float alpha = sw / (2.f * q);
    float b0 = 1.f+alpha*A, b1 = -2.f*cw, b2 = 1.f-alpha*A;
    float a0 = 1.f+alpha/A, a1 = -2.f*cw, a2 = 1.f-alpha/A;
    c.b0=b0/a0; c.b1=b1/a0; c.b2=b2/a0; c.a1=a1/a0; c.a2=a2/a0; c.active=true; return c;
}

inline BiquadCoeffs makeLowShelf(float sr, float f, float db, float slope=1.f) {
    BiquadCoeffs c; if (std::fabs(db) < 0.001f) return c;
    float A = std::pow(10.f, db/40.f);
    float w0 = 6.2831853f * f / sr, cw = std::cos(w0), sw = std::sin(w0);
    float alpha = sw/2.f * std::sqrt((A + 1.f/A)*(1.f/slope - 1.f) + 2.f);
    float sqA = std::sqrt(A);
    float b0 =  A*((A+1.f)-(A-1.f)*cw + 2.f*sqA*alpha);
    float b1 =  2.f*A*((A-1.f)-(A+1.f)*cw);
    float b2 =  A*((A+1.f)-(A-1.f)*cw - 2.f*sqA*alpha);
    float a0 =    (A+1.f)+(A-1.f)*cw + 2.f*sqA*alpha;
    float a1 = -2.f*((A-1.f)+(A+1.f)*cw);
    float a2 =    (A+1.f)+(A-1.f)*cw - 2.f*sqA*alpha;
    c.b0=b0/a0; c.b1=b1/a0; c.b2=b2/a0; c.a1=a1/a0; c.a2=a2/a0; c.active=true; return c;
}

inline BiquadCoeffs makeHighShelf(float sr, float f, float db, float slope=1.f) {
    BiquadCoeffs c; if (std::fabs(db) < 0.001f) return c;
    float A = std::pow(10.f, db/40.f);
    float w0 = 6.2831853f * f / sr, cw = std::cos(w0), sw = std::sin(w0);
    float alpha = sw/2.f * std::sqrt((A + 1.f/A)*(1.f/slope - 1.f) + 2.f);
    float sqA = std::sqrt(A);
    float b0 =  A*((A+1.f)+(A-1.f)*cw + 2.f*sqA*alpha);
    float b1 = -2.f*A*((A-1.f)+(A+1.f)*cw);
    float b2 =  A*((A+1.f)+(A-1.f)*cw - 2.f*sqA*alpha);
    float a0 =    (A+1.f)-(A-1.f)*cw + 2.f*sqA*alpha;
    float a1 =  2.f*((A-1.f)-(A+1.f)*cw);
    float a2 =    (A+1.f)-(A-1.f)*cw - 2.f*sqA*alpha;
    c.b0=b0/a0; c.b1=b1/a0; c.b2=b2/a0; c.a1=a1/a0; c.a2=a2/a0; c.active=true; return c;
}

inline BiquadCoeffs makeHP(float sr, float f, float q=0.70710678f) {
    BiquadCoeffs c;
    float w0 = 6.2831853f * f / sr, cw = std::cos(w0), sw = std::sin(w0);
    float alpha = sw/(2.f*q);
    float b0 = (1.f+cw)/2.f, b1 = -(1.f+cw), b2 = (1.f+cw)/2.f;
    float a0 = 1.f+alpha, a1 = -2.f*cw, a2 = 1.f-alpha;
    c.b0=b0/a0; c.b1=b1/a0; c.b2=b2/a0; c.a1=a1/a0; c.a2=a2/a0; c.active=true; return c;
}

inline BiquadCoeffs makeLP(float sr, float f, float q=0.70710678f) {
    BiquadCoeffs c;
    float w0 = 6.2831853f * f / sr, cw = std::cos(w0), sw = std::sin(w0);
    float alpha = sw/(2.f*q);
    float b0 = (1.f-cw)/2.f, b1 = 1.f-cw, b2 = (1.f-cw)/2.f;
    float a0 = 1.f+alpha, a1 = -2.f*cw, a2 = 1.f-alpha;
    c.b0=b0/a0; c.b1=b1/a0; c.b2=b2/a0; c.a1=a1/a0; c.a2=a2/a0; c.active=true; return c;
}

inline BiquadCoeffs makeDCBlocker(float sr) {
    BiquadCoeffs c;
    float R = 1.f - (6.2831853f * 10.f / sr);
    c.b0 = (1.f+R)/2.f; c.b1 = -(1.f+R)/2.f; c.b2 = 0.f;
    c.a1 = -R; c.a2 = 0.f; c.active = true; return c;
}

inline float fastTanh(float x) noexcept {
    float x2 = x*x;
    return x * (27.f + x2) / (27.f + 9.f*x2);
}

// ------------------------------------------------------------------ profiles
struct EqBand { float freq, q, gainDb; bool isShelf; };

struct MicProfile {
    const char* name = "Bypass";
    int numBands = 0;
    EqBand bands[kMaxBands] = {};
    uint8_t lowCutMask = 0;   // bit0=Flat,bit1=75,bit2=80,bit3=100,bit4=150, bit5=40, bit6=160
    uint8_t patternMask = 0;  // bit0=Omni,bit1=Card,bit2=Super,bit3=Fig8
    int defaultPattern = 0;
    int proximityMode = 0;    // 0=Omni,1=Card,2=Super,3=Fig8
    float proxScale = 0.f;
};

static MicProfile mkP(const char* name, std::initializer_list<EqBand> bands,
                     uint8_t lc, uint8_t pat, int defPat, int proxMode, float proxScale) {
    MicProfile p; p.name=name; p.lowCutMask=lc; p.patternMask=pat;
    p.defaultPattern=defPat; p.proximityMode=proxMode; p.proxScale=proxScale;
    int i=0; for (auto& b : bands) if (i<kMaxBands) p.bands[i++]=b;
    p.numBands=i; return p;
}

inline const std::vector<MicProfile>& profilesDB() {
    static const std::vector<MicProfile> db = []() {
        std::vector<MicProfile> v(MIC_ID_MAX);
        // Source mics
        v[SRC_IPAD_BUILTIN] = mkP("iPad 9 Built-in Mic",
            {{3500,1.4f,-2.8f,false},{4800,1.4f,-2.2f,false},{140,0.8f,2.6f,false}},
            0b000001, 0b0001, 0, 0, 0.20f);
        v[SRC_EARPODS] = mkP("EarPods / Wired Headset Mic",
            {{2600,1.2f,-3.0f,false},{7000,1.6f,-2.2f,false},{180,0.9f,1.8f,false}},
            0b000001, 0b0001, 0, 0, 0.20f);
        v[SRC_GENERIC_COND] = mkP("Generic Condenser",
            {{10000,0.9f,2.0f,false},{200,0.7f,-1.2f,false}},
            0b111111, 0b1111, 1, 1, 0.55f);
        v[SRC_GENERIC_DYN]  = mkP("Generic Dynamic",
            {{5000,1.0f,2.2f,false},{120,0.8f,-1.5f,false}},
            0b111111, 0b0111, 1, 1, 0.35f);
        v[SRC_GENERIC_RIBBON] = mkP("Generic Ribbon",
            {{8000,0.7f,-3.5f,false},{250,0.6f,1.5f,false}},
            0b111111, 0b1011, 3, 3, 0.70f);
        v[SRC_SM58] = mkP("Shure SM58",
            {{4500,1.0f,3.0f,false},{180,1.0f,-2.0f,false}},
            0b111111, 0b0011, 1, 1, 0.55f);
        v[SRC_SM57] = mkP("Shure SM57",
            {{5000,1.0f,3.6f,false},{200,1.0f,-2.2f,false}},
            0b111111, 0b0011, 1, 1, 0.60f);
        v[SRC_SM7B] = mkP("Shure SM7B",
            {{6000,0.9f,2.4f,false},{150,0.9f,-1.6f,false}},
            0b111111, 0b0011, 1, 1, 0.30f);
        v[SRC_NT1A] = mkP("Rode NT1-A",
            {{11000,0.9f,2.8f,false},{250,0.8f,-1.0f,false}},
            0b111111, 0b0111, 1, 1, 0.55f);
        v[SRC_AT2020] = mkP("Audio-Technica AT2020",
            {{9000,1.0f,2.6f,false},{200,0.9f,-1.2f,false}},
            0b111111, 0b0111, 1, 1, 0.55f);
        v[SRC_TLM102] = mkP("Neumann TLM 102",
            {{7000,1.0f,-1.8f,false},{200,0.9f,0.8f,false}},
            0b111111, 0b0111, 1, 1, 0.55f);
        v[SRC_TLM103] = mkP("Neumann TLM 103",
            {{11000,0.9f,2.4f,false},{200,0.9f,-0.8f,false}},
            0b111111, 0b0111, 1, 1, 0.55f);
        v[SRC_E835] = mkP("Sennheiser e835",
            {{5500,1.0f,2.8f,false},{180,1.0f,-1.6f,false}},
            0b111111, 0b0011, 1, 1, 0.55f);
        v[SRC_RE20] = mkP("EV RE20",
            {{3000,0.9f,-1.5f,false},{150,0.9f,-1.0f,false}},
            0b111111, 0b0001, 0, 0, 0.15f);

        // Modeled tube condensers
        v[MDL_U47] = mkP("U-47 Vintage Tube",
            {{2500,0.9f,1.4f,false},{200,0.7f,1.6f,false},{10000,0.8f,-1.2f,false}},
            0b011100, 0b0111, 1, 1, 0.85f);
        v[MDL_U67] = mkP("U-67 Classic Tube",
            {{3000,0.9f,1.8f,false},{250,0.7f,1.2f,false},{8000,0.8f,-1.5f,false}},
            0b011100, 0b0111, 1, 1, 0.85f);
        v[MDL_M49] = mkP("M-49 Warm Tube",
            {{2000,0.8f,1.6f,false},{180,0.7f,2.0f,false},{9000,0.9f,-1.6f,false}},
            0b001100, 0b0111, 1, 1, 0.95f);
        v[MDL_C800G] = mkP("C-800G Modern Air",
            {{9000,1.0f,3.0f,false},{14000,0.9f,2.0f,false},{300,0.7f,0.8f,false}},
            0b011110, 0b0111, 1, 1, 0.60f);
        v[MDL_ELA251] = mkP("ELA M 251 Silky",
            {{4000,0.8f,1.5f,false},{10000,1.0f,1.8f,false},{200,0.7f,1.4f,false}},
            0b001110, 0b0111, 1, 1, 0.85f);
        v[MDL_C12] = mkP("C-12 VR Bright",
            {{6000,1.0f,2.4f,false},{12000,1.0f,2.0f,false},{250,0.7f,0.8f,false}},
            0b001110, 0b0111, 1, 1, 0.75f);

        // FET condensers
        v[MDL_U87AI] = mkP("U-87 Ai Studio",
            {{3500,0.9f,1.2f,false},{12000,1.0f,1.8f,false},{200,0.7f,-0.8f,false}},
            0b011100, 0b0111, 1, 1, 0.70f);
        v[MDL_C414BULS] = mkP("C-414 B-ULS",
            {{4000,0.9f,1.4f,false},{10000,1.0f,1.6f,false},{250,0.7f,-1.0f,false}},
            0b011100, 0b1111, 1, 1, 0.70f);
        v[MDL_TLM103] = mkP("TLM-103 Modern",
            {{9000,1.0f,2.8f,false},{250,0.8f,-1.2f,false}},
            0b001110, 0b0011, 1, 1, 0.65f);
        v[MDL_KM184] = mkP("KM-184 Small Diaphragm",
            {{10000,1.0f,2.4f,false},{150,0.9f,-2.5f,false}},
            0b000100, 0b0011, 1, 1, 0.35f);

        // Dynamics
        v[MDL_SM7B] = mkP("SM-7B Broadcast",
            {{5500,0.9f,3.0f,false},{180,1.0f,-2.0f,false}},
            0b010010, 0b0011, 1, 1, 0.35f);
        v[MDL_RE20] = mkP("RE-20 Variable-D",
            {{3000,0.9f,-1.4f,false},{150,0.9f,1.4f,false}},
            0b001010, 0b0001, 0, 0, 0.15f);
        v[MDL_MD421] = mkP("MD-421 Classic",
            {{5000,1.0f,2.2f,false},{200,1.0f,-1.4f,false}},
            0b001010, 0b0011, 1, 1, 0.55f);
        v[MDL_SM57] = mkP("SM-57 Punch",
            {{4800,1.0f,3.4f,false},{200,1.0f,-2.0f,false}},
            0b001010, 0b0011, 1, 1, 0.60f);

        // Ribbons
        v[MDL_4038] = mkP("4038 Studio Ribbon",
            {{8000,0.7f,-3.0f,false},{220,0.6f,2.0f,false}},
            0b001110, 0b1011, 3, 3, 0.90f);
        v[MDL_R121] = mkP("R-121 Modern Ribbon",
            {{7000,0.7f,-2.5f,false},{250,0.6f,1.8f,false}},
            0b011110, 0b1011, 3, 3, 0.95f);
        v[MDL_R44C] = mkP("R-44C Classic Ribbon",
            {{6000,0.7f,-3.5f,false},{280,0.6f,2.2f,false}},
            0b001110, 0b1011, 3, 3, 1.00f);

        return v;
    }();
    return db;
}

inline const MicProfile& getProfile(int id) noexcept {
    const auto& db = profilesDB();
    if (id >= 0 && id < (int)db.size()) return db[id];
    return db[MIC_BYPASS];
}

// --------------------------------------------------------------------- kernel
class Kernel {
public:
    std::atomic<float> params[kNumParams];
    std::atomic<float> inputPeak{0}, inputRMS{0}, outputPeak{0}, outputRMS{0};

    Kernel() {
        params[pInputGain].store(0.f);
        params[pSourceMic].store((float)SRC_IPAD_BUILTIN);
        params[pSourceLowCut].store(0.f);
        params[pSourcePattern].store(0.f);
        params[pSourceProx].store(6.f);
        params[pModeledMic].store(0.f);
        params[pModeledLowCut].store(0.f);
        params[pModeledPattern].store(1.f);
        params[pModeledProx].store(6.f);
        params[pPreserveBass].store(0.f);
        params[pPreserveTreble].store(0.f);
        params[pTubeSat].store(0.f);
        params[pAutoGain].store(0.f);
        params[pOutputAtt].store(0.f);
        params[pBypass].store(0.f);
        // prime profile lookup
        (void)getProfile(0);
    }

    void allocate(int frames) noexcept {
        maxRenderFrames = std::max(frames, kMaxFrames);
        (void)getProfile(0);
    }
    void setSampleRate(double sr) noexcept { sampleRate = (float)sr; coeffsDirty.store(true); }
    void reset() noexcept { resetStates(); }

    void parameterChanged(int idx, float v) noexcept {
        if (idx < 0 || idx >= kNumParams) return;
        params[idx].store(v);
        coeffsDirty.store(true);
    }

    void process(AudioBufferList* in, AudioBufferList* out,
                 int inCh, int outCh, int frames) noexcept;

private:
    float sampleRate = 44100.f;
    int   maxRenderFrames = kMaxFrames;
    std::atomic<bool> coeffsDirty{true};

    // filter state
    BiquadState srcBandState[kMaxChannels][kMaxBands];
    BiquadState mdlBandState[kMaxChannels][kMaxBands];
    BiquadState srcLCState[kMaxChannels][2];
    BiquadState mdlLCState[kMaxChannels][2];
    BiquadState srcProxState[kMaxChannels];
    BiquadState mdlProxState[kMaxChannels];
    BiquadState srcLowState[kMaxChannels][2];
    BiquadState srcHighState[kMaxChannels][2];
    BiquadState mdlLowState[kMaxChannels][2];
    BiquadState mdlHighState[kMaxChannels][2];
    BiquadState dcState[kMaxChannels];

    // coeffs
    BiquadCoeffs srcBandCoefs[kMaxBands]; int srcNumBands = 0;
    BiquadCoeffs mdlBandCoefs[kMaxBands]; int mdlNumBands = 0;
    BiquadCoeffs srcLCCoefs[2]; int srcNLC = 0;
    BiquadCoeffs mdlLCCoefs[2]; int mdlNLC = 0;
    BiquadCoeffs srcProxCoefs, mdlProxCoefs;
    BiquadCoeffs srcLowCoefs[2], srcHighCoefs[2];
    BiquadCoeffs mdlLowCoefs[2], mdlHighCoefs[2];
    BiquadCoeffs dcCoefs;

    // per-sample smoothers
    float sInGain = 1.f, sOutGain = 1.f;
    float sTube = 0.f, sBypass = 0.f;
    float sPb = 0.f, sPt = 0.f;
    float sSrcProx = 0.f, sMdlProx = 0.f;
    float sAutoGain = 1.f;

    // RMS followers for auto-gain
    float rmsIn = 0.f, rmsOut = 0.f;

    // meters
    float peakIn = 0.f, peakOut = 0.f;
    float clipInHold = 0.f, clipOutHold = 0.f;

    void resetStates() noexcept {
        for (int c = 0; c < kMaxChannels; c++) {
            for (auto& b : srcBandState[c]) b = {};
            for (auto& b : mdlBandState[c]) b = {};
            for (auto& b : srcLCState[c]) b = {};
            for (auto& b : mdlLCState[c]) b = {};
            for (auto& b : srcLowState[c]) b = {};
            for (auto& b : srcHighState[c]) b = {};
            for (auto& b : mdlLowState[c]) b = {};
            for (auto& b : mdlHighState[c]) b = {};
            srcProxState[c] = {}; mdlProxState[c] = {};
            dcState[c] = {};
        }
        rmsIn = rmsOut = peakIn = peakOut = 0.f;
        clipInHold = clipOutHold = 0.f;
    }

    void recomputeCoeffs() noexcept;

    inline float processSample(float x, int ch) noexcept;
};

} // namespace MicMod
