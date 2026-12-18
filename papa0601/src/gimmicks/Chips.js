import * as Phaser from 'phaser';
import { playTone } from '../penrose/sound.js';
import { MERGE_GAP, MERGE_HINT, MERGE_RISE } from './tuning.js';

const COLOR = 0x8ff3c8;
const FLASH_TIME = 0.7; // 합쳐진 순간의 빛이 남는 시간(초)
const SEEN = 1.2; // 주인공에게서 이 각도 안에 있는 조각만 그린다(rad)
const { Wrap } = Phaser.Math.Angle;

// 떠다니는 가벼운 조각들. 중력건으로 밀거나 당겨 부딪치면 하나로 합쳐져 길고 무거워진다.
// 무거울수록 뛸 때 덜 꺼지고 더 높이 뛴다(Platform.js의 thrust).
export class Chips {
  constructor(scene, platforms) {
    this.scene = scene;
    this.lines = scene.add.graphics();
    this.chips = platforms.filter(({ weight }) => weight === 'light');
    this.reset();
  }

  reset() {
    this.flashes = []; // [{ platform, left }]
  }

  get afloat() {
    return this.chips.filter((chip) => chip.radius !== Infinity && chip.collapsing === 0);
  }

  // 두 조각 사이의 빈틈 { along(옆, px), up(높이 차이, px) }
  gap(a, b) {
    const along = Math.abs(Wrap(a.angle - b.angle)) * ((a.radius + b.radius) / 2) - (a.length + b.length) / 2;
    return { along, up: Math.abs(a.radius - b.radius) };
  }

  // 발판들이 움직인 뒤에 물리 스텝마다 부른다.
  step(dt, player, gun) {
    this.flashes = this.flashes.filter((flash) => (flash.left -= dt) > 0);
    const { afloat } = this;
    for (const a of afloat) {
      for (const b of afloat) {
        if (a === b || a.radius === Infinity || b.radius === Infinity || !a.touched) continue;
        const { along, up } = this.gap(a, b);
        if (along < MERGE_GAP && up < MERGE_RISE) this.merge(a, b, player, gun);
      }
    }
  }

  merge(a, b, player, gun) {
    const floor = player.grounded && player.standingOn;
    const kept = [a, b].find((chip) => chip === floor) ?? [a, b].find((chip) => chip === gun.target) ?? a;
    const gone = kept === a ? b : a;
    if (gun.target === gone) gun.release(player, true);
    const share = gone.length / (kept.length + gone.length);
    kept.angle += Wrap(gone.angle - kept.angle) * share;
    if (kept !== floor) kept.radius += (gone.radius - kept.radius) * share;
    kept.radiusBefore = kept.radius;
    kept.length += gone.length;
    kept.mass += gone.mass;
    kept.speedAround *= 1 - share;
    kept.speedOut *= 1 - share;
    gone.vanish();
    this.flashes.push({ platform: kept, left: FLASH_TIME });
    playTone(this.scene, 'square', 0.12, 180, 90, 0.07);
    playTone(this.scene, 'triangle', 0.35, 440, 880, 0.1);
  }

  // 떠 있는 조각의 테두리, 합칠 수 있는 짝을 잇는 점선, 합쳐진 순간의 빛
  draw(player, zoom, project, gun) {
    const { lines } = this;
    lines.clear();
    const near = this.afloat.filter((chip) => Math.abs(Wrap(chip.angle - player.angleAround)) < SEEN);
    if (!gun.owned) return;
    for (const chip of near) this.outline(chip, zoom, project, 0.55, 5);
    for (const { platform, left } of this.flashes) {
      const t = left / FLASH_TIME;
      this.outline(platform, zoom, project, t, 5 + 30 * (1 - t), 4);
    }
    const aimed = near.find((chip) => chip === (gun.target ?? gun.hovered));
    if (!aimed) return;
    for (const other of near) {
      if (other === aimed || this.gap(aimed, other).along > MERGE_HINT) continue;
      const side = Math.sign(Wrap(other.angle - aimed.angle));
      const from = project(aimed.angle + (side * aimed.length) / 2 / aimed.radius, aimed.radius - 5);
      const to = project(other.angle - (side * other.length) / 2 / other.radius, other.radius - 5);
      for (let i = 0; i <= 10; i++) {
        lines.fillStyle(COLOR, 0.8).fillCircle(Phaser.Math.Linear(from.x, to.x, i / 10), Phaser.Math.Linear(from.y, to.y, i / 10), 2.2);
      }
    }
  }

  // 조각 둘레의 점선. 아래의 점은 무게(합쳐진 개수)다.
  outline(chip, zoom, project, alpha, out, width = 2) {
    const { lines } = this;
    const { start, end, radius } = chip;
    const at = (t, up) => project(start - out / radius + (end - start + (2 * out) / radius) * t, radius + up);
    const dashes = Math.round(chip.length / 14);
    lines.lineStyle(width * zoom + 0.5, COLOR, alpha);
    for (const up of [out, -16 - out]) {
      for (let i = 0; i < dashes; i++) {
        const [a, b] = [at(i / dashes, up), at((i + 0.55) / dashes, up)];
        lines.lineBetween(a.x, a.y, b.x, b.y);
      }
    }
    for (let i = 0; i < chip.mass; i++) {
      const { x, y } = project(chip.angle + ((i - (chip.mass - 1) / 2) * 13) / radius, radius - 30);
      lines.fillStyle(COLOR, alpha + 0.3).fillCircle(x, y, 3.4 * zoom + 1);
    }
  }
}
