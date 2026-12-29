# HTE Universe advanced audio architecture

## Existing playback foundation

- Media3's `HtePlaybackService` owns the single ExoPlayer instance and MediaSession.
- `HteAudioEffects` applies Android's native Equalizer to the active audio session.
- `AppSettingsStore` persists the existing ten-band curve.
- The Flutter bridge controls the same Media3 session; it does not create another player.

## HTE Sonic Engine hybrid implementation

The optional native engine is implemented under `app/src/main/cpp/hte_sonic`:

- C++17 DSP core: ten peaking EQ bands, low-shelf bass enhancement, gentle program compression, stereo width and a final soft-knee peak limiter.
- JNI boundary: direct PCM16 buffers with explicit input offsets; no per-buffer native heap allocation or Java buffer slicing.
- Kotlin adapter: a Media3 `BaseAudioProcessor` implementation.
- Renderer factory: injects the processor into Media3's existing `DefaultAudioSink`.
- Settings: opt-in engine flag, independent EQ enable state, and bounded bass, stereo and compressor parameters. The existing ten-band curve is reused by the native engine.

The C++ processor operates on PCM16 mono/stereo. Media3's `ToInt16PcmAudioProcessor` normalizes supported decoded PCM formats before the HTE processor; unsupported or encoded passthrough formats remain on Media3's ordinary compatible path. The engine is opt-in and defaults to disabled. When the engine is selected, the Android Equalizer is not applied as well, preventing duplicate equalisation. The EQ switch controls the C++ EQ stage independently from bass, compressor, stereo and limiter processing. If the native library is unavailable at service startup, the existing Android Equalizer path remains available.

## Real-time constraints

- The C++ processing loop uses fixed-size filter state, precomputed envelope coefficients and no per-buffer heap allocation.
- JNI only receives direct buffers supplied by Media3.
- Native processing preserves input byte count and PCM16 format.
- The processor has a pass-through path if native processing reports a failure.
- The engine is not enabled by default until CI, device, latency, CPU and audio-quality gates pass.

## Build configuration

The Android app configures CMake for the NDK module without changing the production package ID, target SDK, version, signing configuration or ABI selection. The Media3 session service, Supabase project/configuration and Flutter/Compose UI architecture are preserved.

## Validation still required

1. Run Gradle Kotlin compilation and native CMake builds for every configured ABI.
2. Verify Media3 1.11.1 integration on actual Android devices.
3. Add deterministic native DSP tests covering gain response, clipping, buffer alignment, mono/stereo and sample rates.
4. Verify processor failure is audible-safe and does not interrupt playback.
5. Benchmark CPU, memory, latency and battery on low-end devices.
6. Add the Sonic controls to Compose and Flutter only after the runtime path is verified.
7. Keep the engine disabled by default until acceptance is complete.
