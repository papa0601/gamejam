import * as Phaser from 'phaser';
import { findPlatform } from '../rings.js';
import { ENDINGS } from './endings.js';

const { Clamp } = Phaser.Math;
const MARGIN = { x: 70, y: 34 }; // 화면 밖의 출구를 가리키는 이름표가 가장자리에서 떨어진 거리(px)
const LABEL_HEIGHT = 70; // 출구 발판에서 이름표까지(px)
const ARROW = 26; // 이름표 가운데에서 화살표까지(px)
export const FONT = '"Malgun Gothic", "Apple SD Gothic Neo", sans-serif';

const cssColor = (color) => `#${color.toString(16).padStart(6, '0')}`;

// 세 출구의 빛기둥(임시 그림)과 이름표. 출구가 화면 밖이면 이름표가 가장자리에서 방향을 가리킨다.
export class Exits {
  // fork: 여기에 서면 이름표가 나타나는 발판
  constructor(scene, fork) {
    this.scene = scene;
    this.fork = fork;
    this.arrows = scene.add.graphics();
    this.signs = ENDINGS.map(({ exit, name, color }) => ({
      platform: findPlatform(exit),
      color,
      glows: [color, 0xffffff].map((tint) => scene.add.image(0, 0, 'glow').setTint(tint).setBlendMode(Phaser.BlendModes.ADD)),
      label: scene.add
        .text(0, 0, name, { fontFamily: FONT, fontSize: 17, fontStyle: 'bold', color: cssColor(color), stroke: '#05070f', strokeThickness: 4 })
        .setOrigin(0.5),
    }));
  }

  draw(time, zoom, checkpoint, project) {
    const { width, height } = this.scene.scale;
    this.arrows.clear();
    for (const { platform, color, glows, label } of this.signs) {
      const shown = platform.radius !== Infinity;
      const pulse = 1 + 0.06 * Math.sin(time * 3);
      const base = project(platform.angle, shown ? platform.radius + 120 : 0);
      glows.forEach((glow, i) => {
        glow.setVisible(shown).setPosition(base.x, base.y).setRotation(base.lean);
        glow.setDisplaySize([260, 90][i] * zoom * pulse, [620, 480][i] * zoom).setAlpha([0.7, 0.7][i]);
      });

      label.setVisible(shown && checkpoint === this.fork);
      if (!label.visible) continue;
      const spot = project(platform.angle, platform.radius + LABEL_HEIGHT / zoom);
      const x = Clamp(spot.x, MARGIN.x, width - MARGIN.x);
      const y = Clamp(spot.y, MARGIN.y, height - MARGIN.y);
      label.setPosition(x, y);
      const away = Math.hypot(spot.x - x, spot.y - y);
      if (away < 1) continue;
      const toward = Math.atan2(spot.y - y, spot.x - x);
      const tip = (turn, distance) => [x + Math.cos(toward) * ARROW * 1.6 + Math.cos(toward + turn) * distance, y + Math.sin(toward) * ARROW + Math.sin(toward + turn) * distance];
      this.arrows.fillStyle(color, 0.75 + 0.25 * Math.sin(time * 6)).fillTriangle(...tip(0, 9), ...tip(2.4, 8), ...tip(-2.4, 8));
    }
  }
}
