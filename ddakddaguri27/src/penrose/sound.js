// 임시 효과음. 파일 없이 Web Audio로 만든다.

// 펜로즈 부스트: 묵직한 쿵 + 위로 튀는 퐁 + 바람 소리. power(0~1)가 클수록 크고 길다.
export function playPop(scene, power) {
  const context = ready(scene);
  if (!context) return;
  const now = context.currentTime;
  const volume = 0.12 + 0.2 * power;
  tone(context, 'sine', now, 0.28 + 0.2 * power, 150, 42, volume * 1.3);
  tone(context, 'triangle', now, 0.22 + 0.22 * power, 190, 520 + 520 * power, volume * 0.8);

  wind(context, now, 0.25 + 0.45 * power, 400, 1200 + 2400 * power, volume * 0.5);
  if (power > 0.5) tone(context, 'sine', now, 0.9, 62, 30, volume * 1.2); // 세게 튀면 낮은 울림이 남는다
}

// 누르는 순간의 짧은 '턱'
export function playHit(scene) {
  const context = ready(scene);
  if (context) tone(context, 'square', context.currentTime, 0.05, 220, 70, 0.08);
}

// 음높이가 from에서 to로 미끄러지는 짧은 소리
export function playTone(scene, type, length, from, to, volume) {
  const context = ready(scene);
  if (context) tone(context, type, context.currentTime, length, from, to, volume);
}

// 땅에서 뛰는 소리
export function playJump(scene) {
  const context = ready(scene);
  if (context) tone(context, 'triangle', context.currentTime, 0.12, 210, 400, 0.05);
}

// 내려앉는 소리. force(0~1) = 떨어진 빠르기
export function playLand(scene, force) {
  const context = ready(scene);
  if (!context) return;
  tone(context, 'sine', context.currentTime, 0.14, 120, 46, 0.07 + 0.14 * force);
  wind(context, context.currentTime, 0.09, 900, 300, 0.03 + 0.06 * force);
}

// 블랙홀에 빨려 들어가는 소리
export function playSwallow(scene) {
  const context = ready(scene);
  if (!context) return;
  tone(context, 'sawtooth', context.currentTime, 0.5, 240, 28, 0.1);
  wind(context, context.currentTime, 0.5, 1600, 120, 0.16);
}

// 게임을 시작할 때
export function playStart(scene) {
  chord(ready(scene), [110, 164.8, 220], 0.12, 2.2, 0.06);
}

// 추격을 알리는 사이렌. length(초) 동안 세 번 오르내린다.
export function playAlarm(scene, length) {
  const context = ready(scene);
  if (!context) return;
  const each = length / 3;
  for (let i = 0; i < 3; i++) tone(context, 'sawtooth', context.currentTime + i * each, each * 0.9, 220, 440, 0.09);
}

// 탈출했을 때: 아래에서 위로 쌓이는 화음
export function playEscape(scene) {
  chord(ready(scene), [196, 293.7, 392, 493.9, 587.3], 0.16, 2.8, 0.07);
}

function chord(context, pitches, gap, length, volume) {
  if (!context) return;
  pitches.forEach((pitch, i) => tone(context, 'triangle', context.currentTime + i * gap, length, pitch, pitch, volume));
}

// 바람 소리. 음높이가 from에서 to로 쓸려 간다.
function wind(context, start, length, from, to, volume) {
  const buffer = context.createBuffer(1, Math.ceil(context.sampleRate * length), context.sampleRate);
  const samples = buffer.getChannelData(0);
  for (let i = 0; i < samples.length; i++) samples[i] = Math.random() * 2 - 1;
  const noise = context.createBufferSource();
  noise.buffer = buffer;
  const filter = context.createBiquadFilter();
  filter.type = 'bandpass';
  filter.frequency.setValueAtTime(from, start);
  filter.frequency.exponentialRampToValueAtTime(to, start + length);
  noise.connect(filter).connect(fade(context, start, length, volume));
  noise.start(start);
}

function ready(scene) {
  const { context } = scene.sound;
  if (!context || scene.sound.mute) return null;
  if (context.state === 'suspended') context.resume();
  return context;
}

function tone(context, type, start, length, from, to, volume) {
  const oscillator = context.createOscillator();
  oscillator.type = type;
  oscillator.frequency.setValueAtTime(from, start);
  oscillator.frequency.exponentialRampToValueAtTime(to, start + length * 0.7);
  oscillator.connect(fade(context, start, length, volume));
  oscillator.start(start);
  oscillator.stop(start + length);
}

function fade(context, start, length, volume) {
  const gain = context.createGain();
  gain.gain.setValueAtTime(volume, start);
  gain.gain.exponentialRampToValueAtTime(0.0001, start + length);
  gain.connect(context.destination);
  return gain;
}
