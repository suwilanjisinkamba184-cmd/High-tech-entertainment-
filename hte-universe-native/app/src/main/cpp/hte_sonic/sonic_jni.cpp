#include "sonic_engine.h"

#include <jni.h>
#include <algorithm>
#include <array>
#include <cstdint>
#include <cmath>
#include <memory>

namespace {
using hte::sonic::Engine;
using hte::sonic::Parameters;

jlong createEngine(JNIEnv* env, jint sampleRate, jint channels, jintArray gains,
                   jboolean equalizerEnabled, jfloat bassDb, jfloat stereoWidth, jfloat compressorAmount) {
    if (sampleRate < 8000 || sampleRate > 192000 || channels < 1 || channels > 2 ||
        gains == nullptr || env->GetArrayLength(gains) != static_cast<jsize>(hte::sonic::kBandCount)) {
        return 0;
    }
    Parameters parameters{};
    std::array<jint, hte::sonic::kBandCount> values{};
    env->GetIntArrayRegion(gains, 0, static_cast<jsize>(values.size()), values.data());
    if (env->ExceptionCheck()) {
        env->ExceptionClear();
        return 0;
    }
    for (std::size_t i = 0; i < values.size(); ++i) {
        parameters.equalizerDb[i] = static_cast<float>(std::clamp(values[i], -12, 12));
    }
    parameters.equalizerEnabled = equalizerEnabled == JNI_TRUE;
    parameters.bassDb = std::isfinite(bassDb) ? std::clamp(bassDb, -6.0F, 9.0F) : 0.0F;
    parameters.stereoWidth = std::isfinite(stereoWidth) ? std::clamp(stereoWidth, 0.0F, 1.5F) : 1.0F;
    parameters.compressorAmount = std::isfinite(compressorAmount)
        ? std::clamp(compressorAmount, 0.0F, 1.0F) : 0.0F;
    auto engine = std::make_unique<Engine>(sampleRate, channels, parameters);
    return static_cast<jlong>(reinterpret_cast<std::uintptr_t>(engine.release()));
}

bool process(JNIEnv* env, jlong handle, jobject input, jint inputPosition,
             jobject output, jint byteCount) {
    if (handle == 0 || input == nullptr || output == nullptr || inputPosition < 0 ||
        (inputPosition % static_cast<jint>(sizeof(std::int16_t))) != 0 || byteCount <= 0 ||
        (byteCount % static_cast<jint>(sizeof(std::int16_t))) != 0) return false;
    auto* sourceBase = static_cast<std::uint8_t*>(env->GetDirectBufferAddress(input));
    auto* destination = static_cast<std::int16_t*>(env->GetDirectBufferAddress(output));
    const jlong inputCapacity = env->GetDirectBufferCapacity(input);
    const jlong outputCapacity = env->GetDirectBufferCapacity(output);
    if (sourceBase == nullptr || destination == nullptr || inputCapacity < static_cast<jlong>(inputPosition) + byteCount ||
        outputCapacity < byteCount) return false;
    auto* source = reinterpret_cast<std::int16_t*>(sourceBase + inputPosition);
    auto* engine = reinterpret_cast<Engine*>(static_cast<std::uintptr_t>(handle));
    const auto sampleCount = static_cast<std::size_t>(byteCount) / sizeof(std::int16_t);
    return engine->processPcm16(source, destination, sampleCount);
}
}

extern "C" JNIEXPORT jlong JNICALL
Java_com_hightechentertainment_app_media_HteSonicNative_nativeCreate(
    JNIEnv* env, jobject, jint sampleRate, jint channels, jintArray gains,
    jboolean equalizerEnabled, jfloat bassDb, jfloat stereoWidth, jfloat compressorAmount) {
    return createEngine(env, sampleRate, channels, gains, equalizerEnabled, bassDb, stereoWidth, compressorAmount);
}

extern "C" JNIEXPORT jboolean JNICALL
Java_com_hightechentertainment_app_media_HteSonicNative_nativeProcess(
    JNIEnv* env, jobject, jlong handle, jobject input, jint inputPosition, jobject output, jint byteCount) {
    return process(env, handle, input, inputPosition, output, byteCount) ? JNI_TRUE : JNI_FALSE;
}

extern "C" JNIEXPORT void JNICALL
Java_com_hightechentertainment_app_media_HteSonicNative_nativeRelease(
    JNIEnv*, jobject, jlong handle) {
    delete reinterpret_cast<Engine*>(static_cast<std::uintptr_t>(handle));
}
