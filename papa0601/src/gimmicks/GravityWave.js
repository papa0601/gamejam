import * as Phaser from 'phaser';
import { playTone } from '../penrose/sound.js';
import { WAVE_EASE, WAVE_PERIOD, WAVE_SHIFT, WAVE_SPEED, WAVE_WARN } from './tuning.js';

const CLOSE_COLOR = 0x82f6f4; // 가까워지게 하는 물결
const FAR_COLOR = 0xa98bff; // 멀어지게 하는 물결
const { Clamp, Easing } = Phaser.Math;
const { Wrap } = Phaser.Math.Angle;
const HALF = WAVE_PERIOD / 2;
const SEEN = 1.5; // 주인공에게서 이 각도 안에 흔들리는 발판이 있으면 물결이 보인다(rad)
const REACH_UP = 700; // 주인공보다 이만큼 위까지 물결을 그린다(px)

// 중력파. 주기의 앞 절반은 발판이 가까이 와 있고, 뒤 절반은 멀리 밀려나 있다.
// 물결이 발판을 지나는 순간 움직이기 시작하고, 그 전에 발판이 깜빡이며 갈 곳을 보여 준다.
export class GravityWave {
  // platforms: 흔들리는 발판들
  constructor(scene, platforms) {
    this.scene = scene;
    this.platforms = platforms;
    this.base = platforms[0].home.radius; // 물결의 때를 재는 높이
    this.lines = scene.add.graphics();
    for (const platform of platforms) platform.path = (ahead) => this.angleAt(platform, this.spread(platform, ahead));
    this.reset();
  }

  reset() {
    this.time = WAVE_EASE; // 막 가까이 와서 멈춘 때. 첫 발판이 처음 자리(home)에 있다
    this.warned = false;
  }

  // ahead초 뒤, 그 발판에서 본 주기 안의 시간(초). 물결이 늦게 닿는 높은 발판일수록 늦게 움직인다.
  phase(platform, ahead = 0) {
    const late = (platform.home.radius - this.base) / WAVE_SPEED;
    return Phaser.Math.Wrap(this.time + ahead - late, 0, WAVE_PERIOD);
  }

  // 밀려난 정도 0(가까움) ~ 1(멂)
  spread(platform, ahead = 0) {
    const t = this.phase(platform, ahead);
    const moved = Easing.Sine.InOut(Clamp((t % HALF) / WAVE_EASE, 0, 1));
    return t < HALF ? 1 - moved : moved;
  }

  angleAt(platform, spread) {
    return platform.home.angle + (spread * WAVE_SHIFT) / platform.home.radius;
  }

  // 발판들이 움직이기 전에 물리 스텝마다 부른다.
  step(dt) {
    this.time += dt;
    for (const platform of this.platforms) platform.moveTo(this.angleAt(platform, this.spread(platform)));
  }

  draw(player, view, hole, project) {
    this.lines.clear();
    const near = this.platforms.filter(
      (platform) =>
        platform.radius !== Infinity && platform.collapsing === 0 && Math.abs(Wrap(platform.home.angle - player.angleAround)) < SEEN,
    );
    if (near.length === 0) return;
    this.drawRipples(view, hole, player.radius + REACH_UP);
    for (const platform of near) this.drawPlatform(platform, view.zoom, project);
    this.tick(near[0]);
  }

  drawRipples(view, hole, top) {
    const first = Math.ceil((this.time - (top - this.base) / WAVE_SPEED) / HALF);
    const last = Math.floor((this.time + (this.base - hole) / WAVE_SPEED) / HALF);
    for (let i = first; i <= last; i++) {
      const radius = this.base + (this.time - i * HALF) * WAVE_SPEED;
      const fade = Math.min(1, (radius - hole) / 200, (top - radius) / 300);
      const color = i % 2 === 0 ? CLOSE_COLOR : FAR_COLOR;
      this.lines.lineStyle(26 * view.zoom, color, 0.1 * fade).strokeCircle(view.x, view.y, radius * view.zoom);
      this.lines.lineStyle(3, color, 0.75 * fade).strokeCircle(view.x, view.y, radius * view.zoom);
    }
  }

  // 발판이 오가는 두 자리와, 곧 움직인다는 신호
  drawPlatform(platform, zoom, project) {
    const { lines } = this;
    const t = this.phase(platform);
    const leaving = t < HALF; // 다음에는 멀어질 차례인지
    const color = leaving ? FAR_COLOR : CLOSE_COLOR;
    const left = HALF - (t % HALF); // 움직이기까지 남은 시간(초)
    const warning = left < WAVE_WARN;
    const blink = warning ? 0.5 + 0.5 * Math.sin((WAVE_WARN - left) * 22) : 0;
    const half = platform.length / 2;
    const { radius } = platform;
    const arc = (angle, x, height) => project(angle + x / radius, radius + height);

    // 두 자리의 테두리. 다음에 갈 곳이 밝다
    for (const spread of [0, 1]) {
      const next = spread === (leaving ? 1 : 0);
      const angle = this.angleAt(platform, spread);
      lines.lineStyle(2, spread === 1 ? FAR_COLOR : CLOSE_COLOR, next ? 0.45 + 0.55 * blink : 0.25);
      const corners = [[-half, -22], [-half, 4], [half, 4], [half, -22]].map(([x, height]) => arc(angle, x, height));
      for (const [a, b] of [[0, 1], [2, 3]]) lines.lineBetween(corners[a].x, corners[a].y, corners[b].x, corners[b].y);
      for (let i = 0; i < 8; i++) {
        const [from, to] = [0.2, 0.8].map((share) => arc(angle, -half + (2 * half * (i + share)) / 8, 4));
        lines.lineBetween(from.x, from.y, to.x, to.y);
      }
    }

    // 윗면의 빛: 평소에는 지금 자리의 색, 곧 움직이면 다음 색으로 깜빡인다
    const [a, m, b] = [-half, 0, half].map((x) => arc(platform.angle, x, 1));
    lines.lineStyle((warning ? 8 : 4) * zoom, warning ? color : leaving ? CLOSE_COLOR : FAR_COLOR, warning ? 0.35 + 0.65 * blink : 0.7);
    lines.beginPath().moveTo(a.x, a.y).lineTo(m.x, m.y).lineTo(b.x, b.y).strokePath();
    if (!warning) return;

    // 움직일 쪽으로 흐르는 화살표
    const way = leaving ? 1 : -1;
    const run = ((WAVE_WARN - left) * 2.2) % 1;
    for (let i = 0; i < 3; i++) {
      const x = way * (-34 + 34 * (i + run));
      const tip = arc(platform.angle, x + way * 15, 46);
      lines.lineStyle(5 * zoom, color, i === 0 ? run : i === 2 ? 1 - run : 1);
      for (const height of [32, 60]) {
        const foot = arc(platform.angle, x, height);
        lines.lineBetween(foot.x, foot.y, tip.x, tip.y);
      }
    }
  }

  // 움직이기 직전의 '띠딕' 소리. 멀어질 때는 낮고 가까워질 때는 높다.
  tick(platform) {
    const t = this.phase(platform);
    const warning = HALF - (t % HALF) < WAVE_WARN;
    if (warning && !this.warned) {
      const pitch = t < HALF ? 330 : 620;
      playTone(this.scene, 'square', 0.09, pitch, pitch, 0.05);
      this.scene.time.delayedCall(160, () => playTone(this.scene, 'square', 0.09, pitch, pitch, 0.05));
    }
    this.warned = warning;
  }
}
