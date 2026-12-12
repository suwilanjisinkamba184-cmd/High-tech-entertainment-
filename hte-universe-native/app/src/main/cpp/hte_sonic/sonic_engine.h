#pragma once

#include <array>
#include <cstddef>
#include <cstdint>

namespace hte::sonic {

constexpr std::size_t kBandCount = 10;

struct Parameters {
    std::array<float, kBandCount> equalizerDb{};
    bool equalizerEnabled = true;
    float bassDb = 0.0F;
    float stereoWidth = 1.0F;
    float compressorAmount = 0.0F;
};

class Engine final {
public:
    Engine(int sampleRate, int channels, const Parameters& parameters) noexcept;
    bool processPcm16(const std::int16_t* input, std::int16_t* output,
                      std::size_t sampleCount) noexcept;

private:
    struct Biquad {
        float b0 = 1.0F;
        float b1 = 0.0F;
        float b2 = 0.0F;
        float a1 = 0.0F;
        float a2 = 0.0F;
        std::array<float, 2> z1{};
        std::array<float, 2> z2{};
        float process(float input, std::size_t channel) noexcept;
    };

    static Biquad peaking(float sampleRate, float frequency, float gainDb) noexcept;
    static Biquad lowShelf(float sampleRate, float frequency, float gainDb) noexcept;

    int sampleRate_;
    int channels_;
    Parameters parameters_;
    std::array<Biquad, kBandCount> bands_{};
    Biquad bassShelf_{};
    std::array<float, 2> envelope_{};
    float attackCoefficient_ = 0.0F;
    float releaseCoefficient_ = 0.0F;
};

}  // namespace hte::sonic
