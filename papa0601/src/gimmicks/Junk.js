import * as Phaser from 'phaser';
import { playTone } from '../penrose/sound.js';
import { JUNK_BACK, JUNK_GATHER } from './tuning.js';

// 뭉치를 이루는 조각. 큰 것을 바닥에 겹쳐 깔고, 작은 것으로 사이를 메운다. [시트, 번호, 크기 배율]
const LARGE = [['background-debris', 6, 0.5], ['background-debris', 8, 0.52], ['background-debris', 0, 0.48], ['debris', 8, 0.95], ['background-debris', 9, 0.46], ['background-debris', 7, 0.46], ['debris', 11, 0.95]];
const SMALL = [['debris', 0, 0.9], ['debris', 2, 0.9], ['micro-debris', 8, 1], ['debris', 3, 0.85], ['micro-debris', 11, 1], ['debris', 1, 0.9], ['micro-debris', 0, 1]];
const SIZE = 1.12;
const SPACING = 19; // 큰 조각 사이(px)
const LOOSEN = 9; // 흩어지기 직전까지 벌어지는 거리(px)
const BURST = 105; // 흩어져 멀어지는 거리(px)
const EDGE = 0xe6ecfa;
const ALARM = 0xff7a66; // 곧 흩어진다
const { Linear, Easing } = Phaser.Math;

// 무너지는 발판: 우주 쓰레기가 뭉친 것. 밟으면 조각이 떨리며 벌어지다가 platform.junk초 뒤에 흩어지고,
// JUNK_BACK초 뒤에 다시 모여 JUNK_GATHER초에 걸쳐 뭉친다. 흩어져 있는 동안에는 밟히지도 잡히지도 않는다(platform.loose).
export class Junk {
  // world: 원점이 블랙홀 중심인 컨테이너
  constructor(scene, world, platforms) {
    this.scene = scene;
    this.random = new Phaser.Math.RandomDataGenerator(['junk']); // 늘 같은 모양
    this.clumps = platforms.map((platform, i) => this.build(platform, i, world));
    this.edge = scene.add.graphics();
    world.add(this.edge);
    this.reset();
  }

  build(platform, order, world) {
    const { random, scene } = this;
    const { length } = platform.home;
    const add = ([sheet, frame, scale], x, y) => {
      const image = scene.add.image(0, 0, sheet, frame).setScale(scale * SIZE);
      world.add(image);
      const away = Math.atan2(y - 4, x * 0.7) + random.realInRange(-0.5, 0.5); // 흩어지는 방향
      return { image, x, y, lean: random.realInRange(-0.3, 0.3), away, far: random.realInRange(0.55, 1.15), spin: random.realInRange(-2.4, 2.4), phase: random.realInRange(0, 6) };
    };
    const count = Math.max(3, Math.round(length / SPACING));
    const along = (i, n) => ((i + 0.5) / n - 0.5) * (length - 14);
    const large = Array.from({ length: count }, (_, i) => add(LARGE[(i + order * 3) % LARGE.length], along(i, count), -15 - (i % 2) * 4));
    const small = Array.from({ length: count + 1 }, (_, i) => add(SMALL[(i + order * 2) % SMALL.length], along(i, count + 1), i % 2 ? -12 : -28));
    return { platform, pieces: [...large, ...small] };
  }

  reset() {
    for (const clump of this.clumps) {
      clump.state = 'whole'; // 'whole' → 'cracking' → 'scattered' → 'gathering' → 'whole'
      clump.time = 0; // 그 상태가 된 뒤로 지난 시간(초)
      clump.platform.loose = false;
    }
  }

  // 물리 스텝마다 부른다. landing = 주인공이 서 있는 발판
  step(dt, landing) {
    for (const clump of this.clumps) {
      const { platform, state } = clump;
      if (platform.radius === Infinity || platform.collapsing > 0) continue;
      clump.time += dt;
      if (state === 'whole' && landing === platform) {
        this.turn(clump, 'cracking');
        playTone(this.scene, 'triangle', 0.14, 210, 130, 0.09);
      } else if (state === 'cracking' && clump.time >= platform.junk) {
        this.turn(clump, 'scattered');
        playTone(this.scene, 'sawtooth', 0.32, 150, 45, 0.07);
      } else if (state === 'scattered' && clump.time >= JUNK_BACK) this.turn(clump, 'gathering');
      else if (state === 'gathering' && clump.time >= JUNK_GATHER) this.turn(clump, 'whole');
    }
  }

  turn(clump, state) {
    clump.state = state;
    clump.time = 0;
    clump.platform.loose = state === 'scattered' || state === 'gathering';
  }

  // 조각이 제자리에서 벗어난 정도: gap(px), turned(0~1, 도는 정도), shake(px), alpha
  spread({ state, time, platform }) {
    if (state === 'cracking') {
      const t = Math.min(1, time / platform.junk);
      return { gap: LOOSEN * t * t, turned: 0.12 * t * t, shake: 0.6 + 2 * t, alpha: 1 };
    }
    if (state === 'scattered') {
      const t = 1 - Math.exp(-2.2 * time);
      return { gap: LOOSEN + BURST * t, turned: 0.12 + t, shake: 0, alpha: Linear(1, 0.4, t) };
    }
    if (state === 'gathering') {
      const t = Easing.Cubic.InOut(Math.min(1, time / JUNK_GATHER));
      return { gap: (LOOSEN + BURST) * (1 - t), turned: 1.12 * (1 - t), shake: 0, alpha: Linear(0.4, 1, t) };
    }
    return { gap: 0, turned: 0, shake: 0, alpha: 1 };
  }

  draw(clock, zoom) {
    this.edge.clear();
    for (const clump of this.clumps) {
      const { platform, pieces } = clump;
      const { angle, radius } = platform;
      const shown = radius !== Infinity;
      const { gap, turned, shake, alpha } = this.spread(clump);
      for (const { image, x, y, lean, away, far, spin, phase } of pieces) {
        image.setVisible(shown);
        if (!shown) continue;
        const out = gap * far;
        const side = x + Math.cos(away) * out + shake * Math.sin(clock * 47 + phase);
        const up = y + Math.sin(away) * out + shake * Math.cos(clock * 39 + phase * 2);
        const at = angle + side / radius;
        image.setPosition(Math.sin(at) * (radius + up), -Math.cos(at) * (radius + up)).setRotation(at + lean + spin * turned).setAlpha(alpha);
      }
      if (shown && platform.collapsing === 0 && !platform.loose) this.drawEdge(clump, clock, zoom);
    }
  }

  // 밟을 수 있는 윗면. 여러 토막으로 이어져 있다가, 밟고 있으면 토막이 짧아지며 빨개진다. 남은 길이가 남은 시간이다.
  drawEdge({ platform, state, time }, clock, zoom) {
    const left = state === 'cracking' ? 1 - time / platform.junk : 1;
    const alarm = state === 'cracking' && left < 0.55;
    const bits = Math.max(3, Math.round(platform.length / 22));
    const bit = platform.length / bits / platform.radius;
    const alpha = alarm ? 0.6 + 0.4 * Math.sin(clock * 26) : 0.95;
    const color = alarm ? ALARM : EDGE;
    const point = (at) => [Math.cos(at) * (platform.radius + 1), Math.sin(at) * (platform.radius + 1)];
    for (let i = 0; i < bits; i++) {
      const middle = platform.start + (i + 0.5) * bit - Math.PI / 2;
      const half = bit * 0.42 * Math.max(0.15, left);
      const ends = [...point(middle - half), ...point(middle + half)];
      this.edge.lineStyle(10, color, 0.2 * alpha).lineBetween(...ends);
      this.edge.lineStyle(Math.max(4, 2.5 / zoom), color, alpha).lineBetween(...ends);
    }
  }
}
