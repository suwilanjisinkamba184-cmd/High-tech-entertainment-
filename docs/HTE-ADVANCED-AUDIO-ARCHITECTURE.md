# HTE Universe advanced audio architecture

## Current verified implementation

HTE Universe already has an Android-native 10-band equalizer:

- Media3's `HtePlaybackService` owns the single ExoPlayer instance and its audio session.
- `HteAudioEffects` attaches Android's `Equalizer` audio effect to that active session.
- `AppSettingsStore` persists the ten-band curve and enabled state locally.
- `SettingsHub.kt` exposes sound profiles and custom ten-band controls.
- The saved HTE curve is interpolated logarithmically onto the number and centre frequencies of the bands exposed by each device.
- The effect is reapplied when Media3 reports a new audio session and released with the playback service.

This is real native audio processing, not a UI-only equalizer. Device support can vary: some OEM audio stacks expose fewer bands or disable system effects.

## C++ / NDK decision for this release

Do not add a C++ library or JNI layer just to introduce another language. The current equalizer is delegated to Android's audio-effect implementation and the ten-band interpolation runs only when settings are applied. Moving that low-frequency control calculation into C++ would not process more audio samples, improve fidelity, or reduce playback latency.

The Android app currently declares ABI filters, but its app module does not configure an external CMake/NDK build. Introducing native libraries now would add ABI packaging, JNI lifecycle, memory-safety, crash and battery risks without a measured user benefit. It would also be a second processing implementation alongside the existing device-native equalizer.

## When C++ becomes justified

A future C++ DSP module is appropriate only for a defined feature that cannot be delivered by the current Android audio effects, such as a custom multiband compressor/limiter, convolution processing, or a custom spatial effect. Before enabling it in production:

1. Define the PCM format and the Media3 `AudioProcessor` integration seam.
2. Keep the DSP optional and bypassable; Media3 remains the only playback engine.
3. Avoid heap allocation, blocking, locks and I/O in the real-time audio callback.
4. Add deterministic native tests for clipping, denormals, channel layouts, sample rates and buffer boundaries.
5. Benchmark latency, CPU and battery on low-memory Android devices.
6. Build and verify every shipped ABI, then test background playback and audio-session changes.
7. Keep the existing Android `Equalizer` path as a fallback until device acceptance is complete.

## Release gate

The current release candidate should retain the existing Kotlin + Media3 + Android Equalizer path. The ten-band interpolation has JVM unit tests. A C++ implementation should be a separate, evidence-backed change after a specific DSP requirement and performance baseline are approved.
