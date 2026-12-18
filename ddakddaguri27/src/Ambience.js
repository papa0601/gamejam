import * as Phaser from 'phaser';

const { Clamp } = Phaser.Math;
const HEAR_RANGE = 700; // 블랙홀 표면에서 이만큼 멀어지면 울림이 거의 안 들린다(px)
const DRONE_VOLUME = 0.085;
const FOLLOW = 0.15; // 소리 크기가 따라가는 시간(초)
const BEAT = { far: 0.95, near: 0.42 }; // 추격 중 맥박의 간격(초): 블랙홀이 멀 때, 가까울 때

// 임시 배경음. 블랙홀의 낮은 울림은 가까울수록 커지고, 추격 중에는 맥박이 뛴다.
export class Ambience {
  constructor(scene) {
    this.scene = scene;
    this.nextBeat = 0;
  }

  // 소리는 첫 입력 뒤에야 낼 수 있어서 그때 만든다.
  open(context) {
    this.volume = context.createGain();
    this.volume.gain.value = 0;
    this.filter = context.createBiquadFilter();
    this.filter.type = 'lowpass';
    this.filter.connect(this.volume).connect(context.destination);
    for (const [type, pitch] of [['sine', 41], ['triangle', 55.3], ['sawtooth', 82.1]]) {
      const oscillator = context.createOscillator();
      oscillator.type = type;
      oscillator.frequency.value = pitch;
      oscillator.connect(this.filter);
      oscillator.start();
    }
  }

  // gap: 블랙홀 표면까지의 거리(px), chasing: 추격 중인지, quiet: 끝 화면처럼 조용해야 하는지
  draw(gap, chasing, quiet) {
    const { context } = this.scene.sound;
    if (context?.state !== 'running') return;
    if (!this.volume) this.open(context);
    const now = context.currentTime;
    const near = Clamp(1 - gap / HEAR_RANGE, 0, 1);
    const loud = quiet || this.scene.sound.mute ? 0 : DRONE_VOLUME * (0.25 + 0.75 * near ** 2);
    this.volume.gain.setTargetAtTime(loud, now, FOLLOW);
    this.filter.frequency.setTargetAtTime(90 + 420 * near ** 3, now, FOLLOW);
    if (!chasing || loud === 0 || now < this.nextBeat) return;
    this.nextBeat = now + BEAT.far + (BEAT.near - BEAT.far) * near;
    for (const [delay, volume] of [[0, 0.22], [0.14, 0.13]]) this.thump(context, now + delay, volume);
  }

  thump(context, at, volume) {
    const oscillator = context.createOscillator();
    const gain = context.createGain();
    oscillator.frequency.setValueAtTime(78, at);
    oscillator.frequency.exponentialRampToValueAtTime(36, at + 0.12);
    gain.gain.setValueAtTime(volume, at);
    gain.gain.exponentialRampToValueAtTime(0.0001, at + 0.18);
    oscillator.connect(gain).connect(context.destination);
    oscillator.start(at);
    oscillator.stop(at + 0.2);
  }
}
