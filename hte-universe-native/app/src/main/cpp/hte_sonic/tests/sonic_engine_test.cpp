#include "sonic_engine.h"

#include <array>
#include <cassert>
#include <cmath>
#include <cstdint>
#include <iostream>

using hte::sonic::Engine;
using hte::sonic::Parameters;

namespace {
float rms(const std::array<std::int16_t, 9600>& samples) {
    double sum = 0.0;
    for (std::size_t i = 1000; i < samples.size(); ++i) {
        const double value = static_cast<double>(samples[i]) / 32768.0;
        sum += value * value;
    }
    return static_cast<float>(std::sqrt(sum / static_cast<double>(samples.size() - 1000)));
}
}

int main() {
    constexpr int sampleRate = 48000;
    constexpr int channels = 2;
    std::array<std::int16_t, 9600> input{};
    std::array<std::int16_t, 9600> flatOutput{};
    std::array<std::int16_t, 9600> eqOutput{};
    std::array<std::int16_t, 9600> eqDisabledOutput{};
    std::array<std::int16_t, 9600> compressedOutput{};
    std::array<std::int16_t, 9600> uncompressed12Output{};
    std::array<std::int16_t, 9600> hotInput{};
    std::array<std::int16_t, 9600> limitedOutput{};

    for (std::size_t frame = 0; frame < input.size() / 2; ++frame) {
        const float sample = 0.12F * std::sin(2.0F * 3.14159265F * 1000.0F *
                                              static_cast<float>(frame) / sampleRate);
        const auto pcm = static_cast<std::int16_t>(std::lrint(sample * 32767.0F));
        input[frame * 2] = pcm;
        input[frame * 2 + 1] = pcm;
    }

    for (std::size_t frame = 0; frame < hotInput.size() / 2; ++frame) {
        const float sample = 0.95F * std::sin(2.0F * 3.14159265F * 1000.0F *
                                              static_cast<float>(frame) / sampleRate);
        const auto pcm = static_cast<std::int16_t>(std::lrint(sample * 32767.0F));
        hotInput[frame * 2] = pcm;
        hotInput[frame * 2 + 1] = pcm;
    }

    Parameters flat{};
    Engine flatEngine(sampleRate, channels, flat);
    assert(flatEngine.processPcm16(input.data(), flatOutput.data(), input.size()));
    assert(rms(flatOutput) > 0.07F);

    Parameters boosted{};
    boosted.equalizerDb[5] = 6.0F;
    Engine eqEngine(sampleRate, channels, boosted);
    assert(eqEngine.processPcm16(input.data(), eqOutput.data(), input.size()));
    assert(rms(eqOutput) > rms(flatOutput) * 1.15F);

    Parameters eqDisabled{};
    eqDisabled.equalizerEnabled = false;
    eqDisabled.equalizerDb[5] = 12.0F;
    Engine eqDisabledEngine(sampleRate, channels, eqDisabled);
    assert(eqDisabledEngine.processPcm16(input.data(), eqDisabledOutput.data(), input.size()));
    assert(std::abs(rms(eqDisabledOutput) - rms(flatOutput)) < 0.005F);

    Parameters uncompressed12{};
    uncompressed12.equalizerDb[5] = 12.0F;
    Engine uncompressed12Engine(sampleRate, channels, uncompressed12);
    assert(uncompressed12Engine.processPcm16(input.data(), uncompressed12Output.data(), input.size()));

    Parameters compressed{};
    compressed.equalizerDb[5] = 12.0F;
    compressed.compressorAmount = 1.0F;
    Engine compressorEngine(sampleRate, channels, compressed);
    assert(compressorEngine.processPcm16(input.data(), compressedOutput.data(), input.size()));
    assert(rms(compressedOutput) < rms(uncompressed12Output));
    for (const auto sample : compressedOutput) {
        assert(sample <= 31653 && sample >= -31653);
    }

    assert(flatEngine.processPcm16(hotInput.data(), limitedOutput.data(), hotInput.size()));
    for (const auto sample : limitedOutput) {
        assert(sample <= 31653 && sample >= -31653);
    }
    assert(!flatEngine.processPcm16(input.data(), flatOutput.data(), input.size() - 1));
    std::cout << "HTE Sonic DSP tests passed\n";
    return 0;
}
