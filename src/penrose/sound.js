// 임시 효과음. 파일 없이 Web Audio로 만든다.

// 펜로즈 부스트: 묵직한 쿵 + 위로 튀는 퐁 + 바람 소리. power(0~1)가 클수록 크고 길다.
export function playPop(scene, power) {
  const context = ready(scene);
  if (!context) return;
  const now = context.currentTime;
  const volume = 0.12 + 0.2 * power;
  tone(context, 'sine', now, 0.28 + 0.2 * power, 150, 42, volume * 1.3);
  tone(context, 'triangle', now, 0.22 + 0.22 * power, 190, 520 + 520 * power, volume * 0.8);

  const length = 0.25 + 0.45 * power;
  const buffer = context.createBuffer(1, Math.ceil(context.sampleRate * length), context.sampleRate);
  const samples = buffer.getChannelData(0);
  for (let i = 0; i < samples.length; i++) samples[i] = Math.random() * 2 - 1;
  const wind = context.createBufferSource();
  wind.buffer = buffer;
  const filter = context.createBiquadFilter();
  filter.type = 'bandpass';
  filter.frequency.setValueAtTime(400, now);
  filter.frequency.exponentialRampToValueAtTime(1200 + 2400 * power, now + length);
  wind.connect(filter).connect(fade(context, now, length, volume * 0.5));
  wind.start(now);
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
