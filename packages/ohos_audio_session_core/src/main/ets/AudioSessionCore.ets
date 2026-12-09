import { audio } from '@kit.AudioKit';
import {
  AudioSessionStrategyInput,
  DeviceDiffResult,
  OhosConcurrencyModeCode,
  OhosDeviceSnapshot,
  detectBecomingNoisy,
  diffAudioDevices,
  mapConfigurationToConcurrencyMode
} from './strategy/ConcurrencyMapper';

export interface OhosInterruptionPayload {
  begin: boolean;
  type: 'pause' | 'duck' | 'unknown';
}

export interface AudioSessionCoreCallbacks {
  onInterruption?: (event: OhosInterruptionPayload) => void;
  onBecomingNoisy?: () => void;
  onDevicesChanged?: (diff: DeviceDiffResult) => void;
  onFallbackWarning?: (reason: string) => void;
}

export class AudioSessionCore {
  private audioManager: audio.AudioManager;
  private routingManager: audio.AudioRoutingManager;
  private sessionManager: audio.AudioSessionManager | null = null;
  private callbacks: AudioSessionCoreCallbacks;
  private currentStrategyInput: AudioSessionStrategyInput = {};
  private cachedDevices: OhosDeviceSnapshot[] = [];
  private listenersAttached: boolean = false;
  private sessionListenerAttached: boolean = false;
  private deviceChangeHandler: ((action: audio.DeviceChangeAction) => void) | null = null;
  private deactivatedHandler: ((event: audio.AudioSessionDeactivatedEvent) => void) | null = null;

  constructor(callbacks: AudioSessionCoreCallbacks = {}) {
    this.callbacks = callbacks;
    this.audioManager = audio.getAudioManager();
    this.routingManager = this.audioManager.getRoutingManager();
    this.sessionManager = this.resolveSessionManager();
    this.cachedDevices = this.readAllDevices();
    this.attachListeners();
  }

  private resolveSessionManager(): audio.AudioSessionManager | null {
    try {
      return this.audioManager.getSessionManager();
    } catch (_err) {
      this.callbacks.onFallbackWarning?.(
        'AudioSessionManager requires OpenHarmony API 12+; degrading gracefully on API 11 or lower.'
      );
      return null;
    }
  }

  public isSessionManagerSupported(): boolean {
    return this.sessionManager !== null;
  }

  public configure(input: AudioSessionStrategyInput): OhosConcurrencyModeCode {
    this.currentStrategyInput = input;
    return mapConfigurationToConcurrencyMode(input);
  }

  public async setActive(active: boolean, overrideInput?: AudioSessionStrategyInput): Promise<boolean> {
    if (overrideInput !== undefined) {
      this.currentStrategyInput = overrideInput;
    }
    if (this.sessionManager === null) {
      this.callbacks.onFallbackWarning?.(
        'setActive skipped native AudioSessionManager on API < 12; routing & noisy listeners remain active.'
      );
      return true;
    }
    try {
      if (active) {
        const mode = mapConfigurationToConcurrencyMode(this.currentStrategyInput);
        const strategy: audio.AudioSessionStrategy = {
          concurrencyMode: this.toAudioConcurrencyMode(mode)
        };
        await this.sessionManager.activateAudioSession(strategy);
      } else {
        await this.sessionManager.deactivateAudioSession();
      }
      return true;
    } catch (_err) {
      return false;
    }
  }

  public getDevices(includeInputs: boolean = true, includeOutputs: boolean = true): OhosDeviceSnapshot[] {
    const all = this.readAllDevices();
    return all.filter((d) => {
      if (d.deviceRole === 1) return includeInputs;
      if (d.deviceRole === 2) return includeOutputs;
      return false;
    });
  }

  public async setSpeakerphoneOn(enabled: boolean): Promise<void> {
    await this.routingManager.setCommunicationDevice(
      audio.CommunicationDeviceType.SPEAKER,
      enabled
    );
  }

  public async isSpeakerphoneOn(): Promise<boolean> {
    return this.routingManager.isCommunicationDeviceActive(
      audio.CommunicationDeviceType.SPEAKER
    );
  }

  public dispose(): void {
    if (this.listenersAttached && this.deviceChangeHandler !== null) {
      try {
        this.routingManager.off('deviceChange', this.deviceChangeHandler);
      } catch (_err) {
        // ignore
      }
      this.listenersAttached = false;
      this.deviceChangeHandler = null;
    }
    if (this.sessionManager !== null && this.sessionListenerAttached && this.deactivatedHandler !== null) {
      try {
        this.sessionManager.off('audioSessionDeactivated', this.deactivatedHandler);
      } catch (_err) {
        // ignore
      }
      this.sessionListenerAttached = false;
      this.deactivatedHandler = null;
    }
  }

  private attachListeners(): void {
    if (!this.listenersAttached) {
      this.deviceChangeHandler = (action: audio.DeviceChangeAction) => {
        const prev = this.cachedDevices;
        const next = this.readAllDevices();
        this.cachedDevices = next;

        const changed = (action.deviceDescriptors ?? []).map((d) => this.toSnapshot(d));
        const eventType: 'CONNECT' | 'DISCONNECT' =
          action.type === audio.DeviceChangeType.DISCONNECT ? 'DISCONNECT' : 'CONNECT';

        if (detectBecomingNoisy(prev, next, eventType, changed)) {
          this.callbacks.onBecomingNoisy?.();
        }
        const diff = diffAudioDevices(prev, next);
        if (diff.added.length > 0 || diff.removed.length > 0) {
          this.callbacks.onDevicesChanged?.(diff);
        }
      };
      try {
        this.routingManager.on('deviceChange', audio.DeviceFlag.ALL_DEVICES_FLAG, this.deviceChangeHandler);
        this.listenersAttached = true;
      } catch (_err) {
        this.listenersAttached = false;
      }
    }

    if (this.sessionManager !== null && !this.sessionListenerAttached) {
      this.deactivatedHandler = (event: audio.AudioSessionDeactivatedEvent) => {
        if (event.reason === audio.AudioSessionDeactivatedReason.DEACTIVATED_TIMEOUT) {
          this.callbacks.onInterruption?.({ begin: false, type: 'pause' });
        } else {
          this.callbacks.onInterruption?.({ begin: true, type: 'unknown' });
        }
      };
      try {
        this.sessionManager.on('audioSessionDeactivated', this.deactivatedHandler);
        this.sessionListenerAttached = true;
      } catch (_err) {
        this.sessionListenerAttached = false;
      }
    }
  }

  private readAllDevices(): OhosDeviceSnapshot[] {
    try {
      const list = this.routingManager.getDevicesSync(audio.DeviceFlag.ALL_DEVICES_FLAG);
      return list.map((d) => this.toSnapshot(d));
    } catch (_err) {
      return [];
    }
  }

  private toSnapshot(d: audio.AudioDeviceDescriptor): OhosDeviceSnapshot {
    return {
      id: d.id,
      name: d.name && d.name.length > 0 ? d.name : `Device ${d.id}`,
      deviceRole: d.deviceRole,
      deviceType: d.deviceType
    };
  }

  private toAudioConcurrencyMode(code: OhosConcurrencyModeCode): audio.AudioConcurrencyMode {
    switch (code) {
      case 1: return audio.AudioConcurrencyMode.CONCURRENCY_MIX_WITH_OTHERS;
      case 2: return audio.AudioConcurrencyMode.CONCURRENCY_DUCK_OTHERS;
      case 3: return audio.AudioConcurrencyMode.CONCURRENCY_PAUSE_OTHERS;
      default: return audio.AudioConcurrencyMode.CONCURRENCY_DEFAULT;
    }
  }
}
