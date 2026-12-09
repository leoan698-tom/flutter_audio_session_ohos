export type OhosConcurrencyModeCode = 0 | 1 | 2 | 3;

export interface AudioSessionStrategyInput {
  mixWithOthers?: boolean;
  duckOthers?: boolean;
  focusGain?: string;
  pauseWhenDucked?: boolean;
}

export interface OhosDeviceSnapshot {
  id: number;
  name: string;
  deviceRole: number; // 1 = INPUT_DEVICE, 2 = OUTPUT_DEVICE
  deviceType: number;
}

export interface DeviceDiffResult {
  added: OhosDeviceSnapshot[];
  removed: OhosDeviceSnapshot[];
}

// OpenHarmony @ohos.multimedia.audio DeviceType constants for private personal outputs
const DEVICE_TYPE_SPEAKER = 2;
const DEVICE_TYPE_WIRED_HEADSET = 3;
const DEVICE_TYPE_WIRED_HEADPHONES = 4;
const DEVICE_TYPE_BLUETOOTH_SCO = 7;
const DEVICE_TYPE_BLUETOOTH_A2DP = 8;
const DEVICE_TYPE_USB_HEADSET = 22;
const DEVICE_TYPE_USB_DEVICE = 25;
const DEVICE_TYPE_HEARING_AID = 30;
const DEVICE_TYPE_NEARLINK = 31;

const OUTPUT_ROLE = 2;

export function mapConfigurationToConcurrencyMode(
  input: AudioSessionStrategyInput
): OhosConcurrencyModeCode {
  if (input.mixWithOthers === true && input.duckOthers !== true) {
    return 1; // CONCURRENCY_MIX_WITH_OTHERS
  }
  if (
    input.duckOthers === true ||
    input.focusGain === 'gainTransientMayDuck'
  ) {
    return 2; // CONCURRENCY_DUCK_OTHERS
  }
  if (
    input.focusGain === 'gain' ||
    input.focusGain === 'gainTransient' ||
    input.focusGain === 'gainTransientExclusive'
  ) {
    return 3; // CONCURRENCY_PAUSE_OTHERS
  }
  return 0; // CONCURRENCY_DEFAULT
}

export function isPrivateOutputDeviceType(deviceType: number): boolean {
  return (
    deviceType === DEVICE_TYPE_WIRED_HEADSET ||
    deviceType === DEVICE_TYPE_WIRED_HEADPHONES ||
    deviceType === DEVICE_TYPE_BLUETOOTH_SCO ||
    deviceType === DEVICE_TYPE_BLUETOOTH_A2DP ||
    deviceType === DEVICE_TYPE_USB_HEADSET ||
    deviceType === DEVICE_TYPE_USB_DEVICE ||
    deviceType === DEVICE_TYPE_HEARING_AID ||
    deviceType === DEVICE_TYPE_NEARLINK
  );
}

export function diffAudioDevices(
  prev: OhosDeviceSnapshot[],
  next: OhosDeviceSnapshot[]
): DeviceDiffResult {
  const prevIds = new Set<number>(prev.map((d) => d.id));
  const nextIds = new Set<number>(next.map((d) => d.id));
  const added = next.filter((d) => !prevIds.has(d.id));
  const removed = prev.filter((d) => !nextIds.has(d.id));
  return { added, removed };
}

export function detectBecomingNoisy(
  prevOutputs: OhosDeviceSnapshot[],
  nextOutputs: OhosDeviceSnapshot[],
  eventType?: 'CONNECT' | 'DISCONNECT',
  changedDevices?: OhosDeviceSnapshot[]
): boolean {
  if (eventType === 'DISCONNECT' && changedDevices !== undefined) {
    for (let i = 0; i < changedDevices.length; i++) {
      const dev = changedDevices[i];
      if (dev.deviceRole === OUTPUT_ROLE && isPrivateOutputDeviceType(dev.deviceType)) {
        return true;
      }
    }
  }

  const diff = diffAudioDevices(
    prevOutputs.filter((d) => d.deviceRole === OUTPUT_ROLE),
    nextOutputs.filter((d) => d.deviceRole === OUTPUT_ROLE)
  );
  const removedPrivate = diff.removed.some((d) => isPrivateOutputDeviceType(d.deviceType));
  if (removedPrivate) {
    return true;
  }

  const hadPrivate = prevOutputs.some(
    (d) => d.deviceRole === OUTPUT_ROLE && isPrivateOutputDeviceType(d.deviceType)
  );
  const hasPrivateNow = nextOutputs.some(
    (d) => d.deviceRole === OUTPUT_ROLE && isPrivateOutputDeviceType(d.deviceType)
  );
  const hasSpeakerNow = nextOutputs.some(
    (d) => d.deviceRole === OUTPUT_ROLE && d.deviceType === DEVICE_TYPE_SPEAKER
  );

  return hadPrivate && !hasPrivateNow && hasSpeakerNow;
}
