import {
  FlutterPlugin,
  FlutterPluginBinding,
  MethodCall,
  MethodCallHandler,
  MethodChannel,
  MethodResult
} from '@ohos/flutter_ohos';
import {
  AudioSessionCore,
  AudioSessionStrategyInput,
  DeviceDiffResult,
  OhosInterruptionPayload
} from '@leoan/ohos-audio-session-core';

const SESSION_CHANNEL = 'com.ryanheise.audio_session';
const MANAGER_CHANNEL = 'com.ryanheise.ohos_audio_manager';

export default class AudioSessionPlugin implements FlutterPlugin {
  private static sharedConfiguration: Object | null = null;
  private static activeInstances: Set<AudioSessionPlugin> = new Set();

  private sessionChannel: MethodChannel | null = null;
  private managerChannel: MethodChannel | null = null;
  private core: AudioSessionCore | null = null;

  getUniqueClassName(): string {
    return 'AudioSessionPlugin';
  }

  onAttachedToEngine(binding: FlutterPluginBinding): void {
    AudioSessionPlugin.activeInstances.add(this);

    this.sessionChannel = new MethodChannel(binding.getBinaryMessenger(), SESSION_CHANNEL);
    const sessionHandler: MethodCallHandler = {
      onMethodCall: (call: MethodCall, result: MethodResult) => {
        if (call.method === 'getConfiguration') {
          result.success(AudioSessionPlugin.sharedConfiguration);
        } else if (call.method === 'setConfiguration') {
          const args = call.arguments as Array<Object>;
          AudioSessionPlugin.sharedConfiguration = args && args.length > 0 ? args[0] : null;
          AudioSessionPlugin.activeInstances.forEach((inst) => {
            if (inst !== this) {
              inst.sessionChannel?.invokeMethod('onConfigurationChanged', [
                AudioSessionPlugin.sharedConfiguration
              ]);
            }
          });
          result.success(null);
        } else {
          result.notImplemented();
        }
      }
    };
    this.sessionChannel.setMethodCallHandler(sessionHandler);

    this.managerChannel = new MethodChannel(binding.getBinaryMessenger(), MANAGER_CHANNEL);
    this.core = new AudioSessionCore({
      onInterruption: (event: OhosInterruptionPayload) => {
        this.managerChannel?.invokeMethod('onAudioInterruption', event);
      },
      onBecomingNoisy: () => {
        this.managerChannel?.invokeMethod('onBecomingNoisy', null);
      },
      onDevicesChanged: (diff: DeviceDiffResult) => {
        this.managerChannel?.invokeMethod('onDevicesChanged', diff);
      }
    });

    const managerHandler: MethodCallHandler = {
      onMethodCall: (call: MethodCall, result: MethodResult) => {
        this.handleManagerCall(call, result);
      }
    };
    this.managerChannel.setMethodCallHandler(managerHandler);
  }

  onDetachedFromEngine(_binding: FlutterPluginBinding): void {
    AudioSessionPlugin.activeInstances.delete(this);
    this.core?.dispose();
    this.core = null;
    this.sessionChannel?.setMethodCallHandler(null);
    this.sessionChannel = null;
    this.managerChannel?.setMethodCallHandler(null);
    this.managerChannel = null;
  }

  private handleManagerCall(call: MethodCall, result: MethodResult): void {
    if (this.core === null) {
      result.error('NOT_INITIALIZED', 'AudioSessionCore not initialized', null);
      return;
    }
    switch (call.method) {
      case 'configureSession': {
        const input: AudioSessionStrategyInput = {
          mixWithOthers: call.argument('mixWithOthers') as boolean | undefined,
          duckOthers: call.argument('duckOthers') as boolean | undefined,
          focusGain: call.argument('focusGain') as string | undefined,
          pauseWhenDucked: call.argument('pauseWhenDucked') as boolean | undefined
        };
        result.success(this.core.configure(input));
        break;
      }
      case 'setActive': {
        const active = (call.argument('active') as boolean) ?? true;
        const overrideInput: AudioSessionStrategyInput | undefined =
          call.argument('focusGain') !== undefined
            ? {
                focusGain: call.argument('focusGain') as string | undefined,
                pauseWhenDucked: call.argument('pauseWhenDucked') as boolean | undefined
              }
            : undefined;
        this.core.setActive(active, overrideInput)
          .then((ok) => result.success(ok))
          .catch((err: Error) => result.error('SET_ACTIVE_FAILED', err.message, null));
        break;
      }
      case 'getDevices': {
        const includeInputs = (call.argument('includeInputs') as boolean) ?? true;
        const includeOutputs = (call.argument('includeOutputs') as boolean) ?? true;
        result.success(this.core.getDevices(includeInputs, includeOutputs));
        break;
      }
      case 'setSpeakerphoneOn': {
        const enabled = (call.argument('enabled') as boolean) ?? false;
        this.core.setSpeakerphoneOn(enabled)
          .then(() => result.success(null))
          .catch((err: Error) => result.error('SPEAKERPHONE_FAILED', err.message, null));
        break;
      }
      case 'isSpeakerphoneOn': {
        this.core.isSpeakerphoneOn()
          .then((on) => result.success(on))
          .catch((err: Error) => result.error('SPEAKERPHONE_FAILED', err.message, null));
        break;
      }
      default:
        result.notImplemented();
    }
  }
}
