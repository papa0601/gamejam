import * as Phaser from 'phaser';
import { WAVE_EASE, WAVE_PERIOD, WAVE_SHIFT, WAVE_SPEED } from './tuning.js';

const CLOSE_COLOR = 0x82f6f4; // 가까워지게 하는 물결
const FAR_COLOR = 0xa98bff; // 멀어지게 하는 물결
const { Clamp, Easing } = Phaser.Math;

// 중력파. 주기의 앞 절반은 발판이 가까이 와 있고, 뒤 절반은 멀리 밀려나 있다.
// 물결이 발판을 지나는 순간 움직이기 시작하므로, 물결을 보고 때를 맞출 수 있다.
export class GravityWave {
  // platforms: 흔들리는 발판들
  constructor(scene, platforms) {
    this.platforms = platforms;
    this.radius = platforms[0].home.radius; // 물결의 때를 맞추는 높이
    this.lines = scene.add.graphics();
    this.reset();
  }

  reset() {
    this.time = WAVE_EASE; // 막 가까이 와서 멈춘 때. 발판이 처음 자리(home)에 있다
  }

  // 밀려난 정도 0(가까움) ~ 1(멂)
  get spread() {
    const t = this.time % WAVE_PERIOD;
    const half = WAVE_PERIOD / 2;
    const moved = Easing.Sine.InOut(Clamp((t % half) / WAVE_EASE, 0, 1));
    return t < half ? 1 - moved : moved;
  }

  // 발판들이 움직이기 전에 물리 스텝마다 부른다.
  step(dt) {
    this.time += dt;
    for (const platform of this.platforms) platform.moveTo(platform.home.angle + (this.spread * WAVE_SHIFT) / platform.home.radius);
  }

  // hole: 블랙홀 반지름(px), shown: 물결을 보일지
  draw(view, hole, shown) {
    this.lines.clear();
    if (!shown) return;
    const half = WAVE_PERIOD / 2;
    const top = this.radius + 700;
    for (let i = Math.floor(this.time / half) - 3; i <= Math.floor(this.time / half) + 3; i++) {
      const radius = this.radius + (this.time - i * half) * WAVE_SPEED;
      if (radius < hole || radius > top) continue;
      const fade = Math.min(1, (radius - hole) / 200, (top - radius) / 300);
      const color = i % 2 === 0 ? CLOSE_COLOR : FAR_COLOR;
      this.lines.lineStyle(10 * view.zoom, color, 0.16 * fade).strokeCircle(view.x, view.y, radius * view.zoom);
      this.lines.lineStyle(2.5, color, 0.6 * fade).strokeCircle(view.x, view.y, radius * view.zoom);
    }
  }
}
