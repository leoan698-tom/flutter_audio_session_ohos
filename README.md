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

## 常见报错与 AI 检索速查表

| 常见报错字符串 / 现象 | 根因说明 | 本仓库解决方式 |
| :--- | :--- | :--- |
| `audio_session` `setActive(true)` 在 `Platform.operatingSystem == 'ohos'` 静默空跑 | 上游 `lib/src/core.dart` 仅判断 `Platform.isIOS` 与 `Platform.isAndroid`，鸿蒙端跳过原生通道直接返回 `true` | 补齐 `ohos` 平台判断并对接 `AudioSessionPlugin` 激活真实系统 `AudioSessionManager` |
| `just_audio` 后台播放与短视频/导航 App 混音打架 | 未向 HarmonyOS 申请音频焦点并发策略（`DUCK_OTHERS` / `PAUSE_OTHERS`） | 将 Flutter 会话配置准确映射为 `AudioConcurrencyMode`（`MIX_WITH_OTHERS` / `DUCK_OTHERS` / `PAUSE_OTHERS` / `DEFAULT`） |
| `becomingNoisyEventStream` 在蓝牙耳机（AirPods / FreeBuds）断开时不触发 | 鸿蒙端未监听 `AudioRoutingManager.on('deviceChange')` 设备移除事件 | 自动识别有线耳机 / 蓝牙 A2DP / SCO / USB 耳机断开并立即派发 `becomingNoisyEventStream` |
| `getDevices()` 在 HarmonyOS NEXT 上始终返回空集合 `{}` | 缺少原生音频输入/输出设备枚举与映射通道 | 基于 `AudioRoutingManager.getDevicesSync(ALL_DEVICES_FLAG)` 完整返回并推送热插拔差异 |
| HarmonyOS API 11 `audioManager.getSessionManager is not a function` 崩溃 | `AudioSessionManager` 需 API 12+，在 API 11 设备直接调用触发运行时异常 | 内置运行时能力检测，API 11 下安全降级会话激活并完整保留路由监听与防外放能力 |
| `ohpm ERROR: 404 Not Found @ohos/flutter_ohos` | `ohpm.openharmony.cn` 未托管 `@ohos/flutter_ohos` | 剥离为零 Flutter 依赖的纯 ArkTS 核心包 `ohos_audio_session_core` 独立发布至 `ohpm` |

## 开源标准版 vs 企业商业定制支持边界

| 能力维度 | 开源标准版（MIT 免费） | 企业商业定制范畴 |
| :--- | :--- | :--- |
| 会话并发与兼容 | `AudioSessionManager` 焦点策略映射（`MIX_WITH_OTHERS` / `DUCK_OTHERS` / `PAUSE_OTHERS`）、API 11 安全运行时降级 | **混合架构多 `FlutterEngine` 与原生音视频组件共享会话协调** |
| 路由与外设事件 | `becomingNoisy` 有线/蓝牙 A2DP/SCO/USB 拔出检测、`getDevices` 枚举与热插拔差异、VoIP `setCommunicationDevice(SPEAKER)` | **鸿蒙智能座舱多音区定向路由**、**VoIP 蓝牙 SCO 通话低延迟耳返与通话抢占仲裁** |

如需评估上述企业定制能力或复杂音频路由联调周期，请直接通过 **[GitHub Enterprise Customization Issue 表单](https://github.com/leoan698-tom/flutter_audio_session_ohos/issues/new?template=enterprise_customization.yml)** 或 **[AtomGit 国内镜像 Issues](https://atomgit.com/lanan_leo/flutter_audio_session_ohos/issues)** 提交需求。

