#include "sonic_engine.h"

#include <algorithm>
#include <cmath>

namespace hte::sonic {
namespace {
constexpr std::array<float, kBandCount> kFrequencies{
    31.0F, 62.0F, 125.0F, 250.0F, 500.0F,
    1000.0F, 2000.0F, 4000.0F, 8000.0F, 16000.0F
};
constexpr float kPi = 3.14159265358979323846F;
constexpr float kPcmScale = 1.0F / 32768.0F;
constexpr float kLimiterKneeStart = 0.90F;
constexpr float kLimiterCeiling = 0.966F;
}

float Engine::Biquad::process(float input, std::size_t channel) noexcept {
    const float output = b0 * input + z1[channel];
    z1[channel] = b1 * input - a1 * output + z2[channel];
    z2[channel] = b2 * input - a2 * output;
    return output;
}

Engine::Biquad Engine::peaking(float sampleRate, float frequency, float gainDb) noexcept {
    Biquad result{};
    if (std::abs(gainDb) < 0.001F) return result;
    const float a = std::pow(10.0F, gainDb / 40.0F);
    const float omega = 2.0F * kPi * std::min(frequency, sampleRate * 0.45F) / sampleRate;
    const float alpha = std::sin(omega) / (2.0F * 1.0F);
    const float cosine = std::cos(omega);
    const float a0 = 1.0F + alpha / a;
    result.b0 = (1.0F + alpha * a) / a0;
    result.b1 = (-2.0F * cosine) / a0;
    result.b2 = (1.0F - alpha * a) / a0;
    result.a1 = (-2.0F * cosine) / a0;
    result.a2 = (1.0F - alpha / a) / a0;
    return result;
}

Engine::Biquad Engine::lowShelf(float sampleRate, float frequency, float gainDb) noexcept {
    Biquad result{};
    if (std::abs(gainDb) < 0.001F) return result;
    const float a = std::pow(10.0F, gainDb / 40.0F);
    const float omega = 2.0F * kPi * std::min(frequency, sampleRate * 0.25F) / sampleRate;
    const float cosine = std::cos(omega);
    const float sine = std::sin(omega);
    const float alpha = sine * 0.5F * std::sqrt(2.0F);
    const float beta = 2.0F * std::sqrt(a) * alpha;
    const float a0 = (a + 1.0F) + (a - 1.0F) * cosine + beta;
    result.b0 = a * ((a + 1.0F) - (a - 1.0F) * cosine + beta) / a0;
    result.b1 = 2.0F * a * ((a - 1.0F) - (a + 1.0F) * cosine) / a0;
    result.b2 = a * ((a + 1.0F) - (a - 1.0F) * cosine - beta) / a0;
    result.a1 = -2.0F * ((a - 1.0F) + (a + 1.0F) * cosine) / a0;
    result.a2 = ((a + 1.0F) + (a - 1.0F) * cosine - beta) / a0;
    return result;
}

Engine::Engine(int sampleRate, int channels, const Parameters& parameters) noexcept
    : sampleRate_(sampleRate),
      channels_(channels),
      parameters_(parameters),
      bassShelf_(lowShelf(static_cast<float>(sampleRate), 110.0F,
                          std::clamp(parameters.bassDb, -6.0F, 9.0F))),
      attackCoefficient_(std::exp(-1.0F / (0.010F * static_cast<float>(sampleRate)))),
      releaseCoefficient_(std::exp(-1.0F / (0.120F * static_cast<float>(sampleRate)))) {
    for (std::size_t i = 0; i < kBandCount; ++i) {
        bands_[i] = peaking(static_cast<float>(sampleRate_), kFrequencies[i],
                            std::clamp(parameters_.equalizerDb[i], -12.0F, 12.0F));
    }
    parameters_.stereoWidth = std::clamp(parameters_.stereoWidth, 0.0F, 1.5F);
    parameters_.compressorAmount = std::clamp(parameters_.compressorAmount, 0.0F, 1.0F);
}

bool Engine::processPcm16(const std::int16_t* input, std::int16_t* output,
                          std::size_t sampleCount) noexcept {
    if (input == nullptr || output == nullptr || channels_ < 1 || channels_ > 2 ||
        sampleCount % static_cast<std::size_t>(channels_) != 0) return false;
    for (std::size_t frame = 0; frame < sampleCount / static_cast<std::size_t>(channels_); ++frame) {
        float frameSamples[2]{};
        for (int channel = 0; channel < channels_; ++channel) {
            const auto index = frame * static_cast<std::size_t>(channels_) + static_cast<std::size_t>(channel);
            float value = static_cast<float>(input[index]) * kPcmScale;
            value = bassShelf_.process(value, static_cast<std::size_t>(channel));
            if (parameters_.equalizerEnabled) {
                for (auto& band : bands_) value = band.process(value, static_cast<std::size_t>(channel));
            }

            const float magnitude = std::abs(value);
            const float coefficient = magnitude > envelope_[static_cast<std::size_t>(channel)] ? attackCoefficient_ : releaseCoefficient_;
            envelope_[static_cast<std::size_t>(channel)] =
                coefficient * envelope_[static_cast<std::size_t>(channel)] + (1.0F - coefficient) * magnitude;

            // Gentle program compressor above -12 dB; limiter remains active as a final safety ceiling.
            if (parameters_.compressorAmount > 0.0F && envelope_[static_cast<std::size_t>(channel)] > 0.251F) {
                const float over = envelope_[static_cast<std::size_t>(channel)] - 0.251F;
                const float reduction = 1.0F / (1.0F + over * parameters_.compressorAmount * 2.5F);
                value *= reduction;
            }
            frameSamples[channel] = value;
        }

        if (channels_ == 2 && std::abs(parameters_.stereoWidth - 1.0F) > 0.001F) {
            const float mid = (frameSamples[0] + frameSamples[1]) * 0.5F;
            const float side = (frameSamples[0] - frameSamples[1]) * 0.5F * parameters_.stereoWidth;
            frameSamples[0] = mid + side;
            frameSamples[1] = mid - side;
        }

        for (int channel = 0; channel < channels_; ++channel) {
            float value = frameSamples[channel];
            // Begin gain reduction below the final ceiling. The rational soft-knee
            // curve has unity slope at its start and asymptotically approaches the
            // ceiling; the clamp below remains only a final numeric safety guard.
            const float magnitude = std::abs(value);
            if (magnitude > kLimiterKneeStart) {
                const float excess = magnitude - kLimiterKneeStart;
                const float kneeWidth = kLimiterCeiling - kLimiterKneeStart;
                const float limitedMagnitude =
                    kLimiterKneeStart + excess / (1.0F + excess / kneeWidth);
                value = std::copysign(std::min(limitedMagnitude, kLimiterCeiling), value);
            }
            value = std::clamp(value, -kLimiterCeiling, kLimiterCeiling);
            const auto index = frame * static_cast<std::size_t>(channels_) + static_cast<std::size_t>(channel);
            output[index] = static_cast<std::int16_t>(std::lrint(value * 32767.0F));
        }
    }
    return true;
}

}  // namespace hte::sonic
