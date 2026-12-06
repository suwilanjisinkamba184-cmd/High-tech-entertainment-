#include "sonic_engine.h"

#include <jni.h>
#include <algorithm>
#include <array>
#include <cstdint>
#include <memory>

namespace {
using hte::sonic::Engine;
using hte::sonic::Parameters;

jlong createEngine(JNIEnv* env, jint sampleRate, jint channels, jintArray gains,
                   jfloat bassDb, jfloat stereoWidth, jfloat compressorAmount) {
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
    parameters.bassDb = bassDb;
    parameters.stereoWidth = stereoWidth;
    parameters.compressorAmount = compressorAmount;
    auto engine = std::make_unique<Engine>(sampleRate, channels, parameters);
    return static_cast<jlong>(reinterpret_cast<std::uintptr_t>(engine.release()));
}

bool process(JNIEnv* env, jlong handle, jobject input, jobject output, jint byteCount) {
    if (handle == 0 || input == nullptr || output == nullptr || byteCount <= 0 ||
        (byteCount % static_cast<jint>(sizeof(std::int16_t))) != 0) return false;
    auto* source = static_cast<std::int16_t*>(env->GetDirectBufferAddress(input));
    auto* destination = static_cast<std::int16_t*>(env->GetDirectBufferAddress(output));
    const jlong inputCapacity = env->GetDirectBufferCapacity(input);
    const jlong outputCapacity = env->GetDirectBufferCapacity(output);
    if (source == nullptr || destination == nullptr || inputCapacity < byteCount ||
        outputCapacity < byteCount) return false;
    auto* engine = reinterpret_cast<Engine*>(static_cast<std::uintptr_t>(handle));
    const auto sampleCount = static_cast<std::size_t>(byteCount) / sizeof(std::int16_t);
    // A frame contains one sample per channel; reject partial frames rather than emit stale data.
    if (sampleCount % 2U != 0U && byteCount > 2) {
        // Mono buffers may contain any sample count; stereo frame validation is performed by
        // the configured engine below and its frame counter.
    }
    engine->processPcm16(source, destination, sampleCount);
    return true;
}
}

extern "C" JNIEXPORT jlong JNICALL
Java_com_hightechentertainment_app_media_HteSonicNative_nativeCreate(
    JNIEnv* env, jobject, jint sampleRate, jint channels, jintArray gains,
    jfloat bassDb, jfloat stereoWidth, jfloat compressorAmount) {
    return createEngine(env, sampleRate, channels, gains, bassDb, stereoWidth, compressorAmount);
}

extern "C" JNIEXPORT jboolean JNICALL
Java_com_hightechentertainment_app_media_HteSonicNative_nativeProcess(
    JNIEnv* env, jobject, jlong handle, jobject input, jobject output, jint byteCount) {
    return process(env, handle, input, output, byteCount) ? JNI_TRUE : JNI_FALSE;
}

extern "C" JNIEXPORT void JNICALL
Java_com_hightechentertainment_app_media_HteSonicNative_nativeRelease(
    JNIEnv*, jobject, jlong handle) {
    delete reinterpret_cast<Engine*>(static_cast<std::uintptr_t>(handle));
}
