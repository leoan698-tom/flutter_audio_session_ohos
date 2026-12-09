# @leoan/ohos-audio-session-core

Pure ArkTS HarmonyOS NEXT audio session & routing core library (`AudioSessionManager` + `AudioRoutingManager`). Zero Flutter engine dependency so it can be published cleanly to `ohpm.openharmony.cn`.

## Features

- API 12+ `AudioSessionManager.activateAudioSession` / `deactivateAudioSession` (`MIX_WITH_OTHERS`, `DUCK_OTHERS`, `PAUSE_OTHERS`, `DEFAULT`).
- Safe runtime capability detection with graceful fallback on API 11 and below.
- `AudioRoutingManager` `deviceChange` listener with `detectBecomingNoisy` (immediately triggers when Bluetooth A2DP/SCO or wired headphones disconnect) and `diffAudioDevices` (`added` / `removed` descriptors).

## Installation

```bash
ohpm install @leoan/ohos-audio-session-core
```
