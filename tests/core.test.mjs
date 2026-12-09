import test from 'node:test';
import assert from 'node:assert/strict';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { auditOhpmHarPackage, loadPureEtsModule } from '../../scripts/verify_all.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, '..');

test('OHPM HAR audit gate passes with zero @ohos/flutter_ohos dependency', () => {
  const pkg = auditOhpmHarPackage(repoRoot, 'ohos_audio_session_core', 'AudioSessionPlugin');
  assert.equal(pkg.name, '@leoan/ohos-audio-session-core');
});

test('ConcurrencyMapper maps Flutter AudioSession strategies to AudioConcurrencyMode', () => {
  const mapper = loadPureEtsModule(
    path.join(repoRoot, 'packages/ohos_audio_session_core/src/main/ets/strategy/ConcurrencyMapper.ets')
  );
  assert.equal(mapper.mapConfigurationToConcurrencyMode({ mixWithOthers: true, duckOthers: false }), 1);
  assert.equal(mapper.mapConfigurationToConcurrencyMode({ duckOthers: true }), 2);
  assert.equal(mapper.mapConfigurationToConcurrencyMode({ focusGain: 'gainTransientMayDuck' }), 2);
  assert.equal(mapper.mapConfigurationToConcurrencyMode({ focusGain: 'gain' }), 3);
  assert.equal(mapper.mapConfigurationToConcurrencyMode({ focusGain: 'gainTransient' }), 3);
  assert.equal(mapper.mapConfigurationToConcurrencyMode({}), 0);
});

test('ConcurrencyMapper detects becomingNoisy on Bluetooth/wired headset disconnect and computes device diff', () => {
  const mapper = loadPureEtsModule(
    path.join(repoRoot, 'packages/ohos_audio_session_core/src/main/ets/strategy/ConcurrencyMapper.ets')
  );
  const speaker = { id: 1, name: 'Speaker', deviceRole: 2, deviceType: 2 };
  const btA2dp = { id: 2, name: 'FreeBuds Pro', deviceRole: 2, deviceType: 8 };
  const wiredHeadset = { id: 3, name: 'Wired Headset', deviceRole: 2, deviceType: 3 };

  assert.equal(mapper.detectBecomingNoisy([speaker, btA2dp], [speaker]), true);
  assert.equal(mapper.detectBecomingNoisy([speaker], [speaker, btA2dp]), false);
  assert.equal(
    mapper.detectBecomingNoisy([speaker, wiredHeadset], [speaker], 'DISCONNECT', [wiredHeadset]),
    true
  );

  const diff = mapper.diffAudioDevices([speaker, btA2dp], [speaker, wiredHeadset]);
  assert.deepEqual(diff.added.map((d) => d.id), [3]);
  assert.deepEqual(diff.removed.map((d) => d.id), [2]);
});
