# HTE Universe — Offline Voice Assistant

The Android app's voice assistant uses the local Sherpa-ONNX runtime and the quantized Kokoro English v0.19 voice model. Voice capture, wake-phrase detection and speech synthesis run locally on the device; no third-party voice-session token is required.

## Voice pipeline

- **Wake phrase and speech input:** the local English streaming Zipformer recognizer listens for “Hey HTE” only while the user has explicitly started the assistant panel.
- **Assistant knowledge:** spoken factual questions are sent to the authenticated `hte-assistant` Supabase Edge Function. That service is restricted to approved HTE knowledge files and fails closed when the approved sources do not contain an answer.
- **Spoken output:** Kokoro int8 runs locally through Sherpa-ONNX with George, Lewis and Michael voices. Low-RAM Android Go devices default to a smaller 21 MB Piper British male voice to reduce memory pressure; users can select Kokoro when their device can handle it.
- **App controls:** playback, catalogue search, navigation and permitted download requests are handled locally by HTE Universe.

## Model installation

The user starts model installation from the assistant panel. Model archives are downloaded from the official sherpa-onnx GitHub release assets and extracted to app-private storage. The Kokoro int8 archive is approximately 103 MB; the lightweight Piper int8 male archive is approximately 21 MB. Models are not bundled into the production APK. A network connection is needed for the first installation; recognition and speech output are local after installation.

## Privacy and lifecycle

- Microphone capture starts only after the user taps **Start listening** and grants microphone permission.
- The microphone is stopped when the user ends listening or closes the assistant panel.
- Audio is not streamed to a third-party voice provider.
- Only the transcribed question is sent to the authenticated HTE knowledge gateway when the assistant needs an HTE factual answer.
- The assistant does not start calls or operate as SIMON AI.

## Voice availability

The selected local models offer English voices. A native Zambian-accented voice model is not currently included; the app offers selectable English male voices as the available fallback.
