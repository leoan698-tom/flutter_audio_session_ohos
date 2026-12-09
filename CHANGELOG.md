# Changelog

## 0.2.4+ohos.1

- Added OpenHarmony (`ohos`) native support to `audio_session 0.2.4` via `@leoan/ohos-audio-session-core` and `AudioSessionPlugin`.
- Wired `OhosAudioManager` (`com.ryanheise.ohos_audio_manager`) into `AudioSession.configure`, `setActive`, `getDevices`, `interruptionEventStream`, `becomingNoisyEventStream`, `devicesChangedEventStream`, and `devicesStream`.
- Implemented API 12+ `AudioSessionManager` concurrency mapping with safe API 11 fallback.
