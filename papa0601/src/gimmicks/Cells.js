import * as Phaser from 'phaser';
import { playTone } from '../penrose/sound.js';
import { CELL_BACK, CELL_GAIN, CELL_REACH } from './tuning.js';

const COLOR = 0x34e9ed; // 중력건 에너지와 같은 색
const { Wrap } = Phaser.Math.Angle;

// 에너지 셀: 떠 있는 곳을 지나가면 중력건 에너지가 찬다. 잠시 뒤 같은 자리에 다시 나타난다.
export class Cells {
  // world: 원점이 블랙홀 중심인 컨테이너, spots: [{ angle, radius, floor }]. floor 발판이 있는 동안만 나타난다
  constructor(scene, world, spots) {
    this.scene = scene;
    this.art = scene.add.graphics();
    this.cells = spots.map((spot) => {
      const glow = scene.add.image(0, 0, 'glow').setTint(COLOR).setBlendMode(Phaser.BlendModes.ADD);
      world.add(glow);
      return { ...spot, glow, back: 0, flash: 0 };
    });
    world.add(this.art);
    this.reset();
  }

  reset() {
    this.owned = false;
    for (const cell of this.cells) cell.back = cell.flash = 0; // back = 다시 나타날 때까지 남은 시간(초)
  }

  here({ floor }) {
    return this.owned && floor.radius !== Infinity && floor.collapsing === 0;
  }

  // 물리 스텝마다 주인공이 움직인 뒤에 부른다.
  step(dt, player, gun) {
    this.owned = gun.owned;
    for (const cell of this.cells) {
      cell.back = Math.max(0, cell.back - dt);
      cell.flash = Math.max(0, cell.flash - dt * 2.5);
      if (cell.back > 0 || !this.here(cell) || !player.alive) continue;
      const around = Wrap(cell.angle - player.angleAround) * cell.radius;
      if (Math.hypot(around, cell.radius - player.centerRadius) > CELL_REACH) continue;
      cell.back = CELL_BACK;
      cell.flash = 1;
      gun.charge(CELL_GAIN);
      playTone(this.scene, 'triangle', 0.22, 660, 1320, 0.09);
    }
  }

  draw(time, zoom) {
    const { art } = this;
    art.clear();
    this.cells.forEach((cell, i) => {
      const shown = this.here(cell);
      cell.glow.setVisible(shown);
      if (!shown) return;
      const full = cell.back === 0;
      const radius = cell.radius + (full ? 5 * Math.sin(time * 2.4 + i) : 0);
      const x = Math.sin(cell.angle) * radius;
      const y = -Math.cos(cell.angle) * radius;
      const size = full ? 110 + 14 * Math.sin(time * 4 + i) : 40;
      cell.glow.setPosition(x, y).setDisplaySize(size, size).setAlpha(full ? 0.7 : 0.18);

      // 벡터 (옆, 위)를 셀이 선 방향에 맞춘 다이아몬드
      const at = (side, up) => ({
        x: x + Math.cos(cell.angle) * side + Math.sin(cell.angle) * up,
        y: y + Math.sin(cell.angle) * side - Math.cos(cell.angle) * up,
      });
      const diamond = (w, h) => [at(0, h), at(w, 0), at(0, -h), at(-w, 0)];
      if (full) {
        art.fillStyle(0x0e1f3e, 0.9).fillPoints(diamond(15, 20), true);
        art.fillStyle(COLOR).fillPoints(diamond(11, 15), true);
        art.fillStyle(0xe9ffff).fillPoints(diamond(4, 8), true);
        const turn = time * 1.8 + i;
        art.lineStyle(2 / zoom, COLOR, 0.8);
        for (const from of [0, Math.PI]) art.beginPath().arc(x, y, 26, turn + from, turn + from + 1.6).strokePath();
      } else {
        // 다시 차오르는 만큼 고리가 돈다
        art.lineStyle(2 / zoom, COLOR, 0.25).strokePoints(diamond(11, 15), true);
        art.lineStyle(2 / zoom, COLOR, 0.5).beginPath().arc(x, y, 26, 0, Math.PI * 2 * (1 - cell.back / CELL_BACK)).strokePath();
      }
      if (cell.flash > 0) art.lineStyle(4 * cell.flash, COLOR, cell.flash).strokeCircle(x, y, 26 + 50 * (1 - cell.flash));
    });
  }
}
