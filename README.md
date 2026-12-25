# flutter_audio_session_ohos

> **企业级鸿蒙 NEXT 迁移与音频焦点路由定制支持**
>
> 遇到 `just_audio` / 播客 App 切后台与其他应用混音打架、蓝牙耳机拔出后扬声器外放社死、或 VoIP 会议免提/听筒切换异常？欢迎通过 **[GitHub Enterprise Customization Issue 表单](https://github.com/leoan698-tom/flutter_audio_session_ohos/issues/new?template=enterprise_customization.yml)** 或 **[AtomGit 国内镜像 Issues](https://atomgit.com/lanan_leo/flutter_audio_session_ohos/issues)** 提交您的业务场景与联调需求。

## 官方已上架地址与双仓镜像

- **OpenHarmony 三方库中心仓（已过审上线）**：[`ohos_audio_session_core`](https://ohpm.openharmony.cn/#/cn/detail/ohos_audio_session_core)（支持直接 `ohpm install ohos_audio_session_core`）
- **AtomGit 国内镜像仓（企业内网直连）**：https://atomgit.com/lanan_leo/flutter_audio_session_ohos
- **GitHub 主仓**：https://github.com/leoan698-tom/flutter_audio_session_ohos

补齐 `pub.dev` 月下载 196.8 万+ 的核心基建库 **`audio_session` (`v0.2.4+ohos.1`)** 在 HarmonyOS NEXT 上的原生实现，采用 **“纯原生 ArkTS 核心 HAR（零 Flutter 引擎依赖，可过审 ohpm 中心仓）+ Flutter 兼容桥接层”** 双层架构。

## 为什么原本的 `audio_session` 在鸿蒙上是静默失效的？

在原版 `audio_session` 的 `lib/src/core.dart` 中，`setActive()` 与 `getDevices()` 仅判断了 `Platform.isIOS` 与 `Platform.isAndroid`。在 HarmonyOS NEXT（`Platform.operatingSystem == 'ohos'`）上运行时：
- `setActive(true)` 直接跳过原生通道返回 `true`，导致无法申请系统音频焦点（混音/闪避/独占均失效）；
- `becomingNoisyEventStream` 永不触发，蓝牙或有线耳机断开时播放器不会自动暂停；
- `getDevices()` 永远返回空集合 `{}`。

## 补齐能力矩阵

| 能力 | OpenHarmony 原生实现 | 说明 |
| :--- | :--- | :--- |
| 会话并发焦点 | `AudioSessionManager.activateAudioSession` | 映射 `MIX_WITH_OTHERS` / `DUCK_OTHERS` / `PAUSE_OTHERS` / `DEFAULT` |
| API 11 向后兼容 | 运行时能力检测 | `getSessionManager()` 不存在时安全降级并保留路由监听，不崩溃 |
| 耳机断开防外放 | `AudioRoutingManager.on('deviceChange')` | 有线耳机 / 蓝牙 A2DP / SCO / USB 耳机断开立即触发 `becomingNoisyEventStream` |
| 设备热插拔与列表 | `getDevicesSync(ALL_DEVICES_FLAG)` | 完整映射为 Flutter `AudioDevice` 与 `devicesChangedEventStream` |
| 通话免提控制 | `setCommunicationDevice(SPEAKER)` | 支持 VoIP 会议场景扬声器切换 |

## 接入方式

### 1. Flutter 项目零改造成本覆盖（`dependency_overrides`）

```yaml
dependencies:
  audio_session: ^0.2.4
  just_audio: ^0.9.40

dependency_overrides:
  audio_session:
    git:
      url: https://github.com/leoan698-tom/flutter_audio_session_ohos.git
      # 国内网络 / 企业内网推荐使用 AtomGit 镜像：
      # url: https://atomgit.com/lanan_leo/flutter_audio_session_ohos.git
      ref: main
```

### 2. 纯 ArkTS 项目直接引用核心 HAR

```bash
ohpm install ohos_audio_session_core
```
