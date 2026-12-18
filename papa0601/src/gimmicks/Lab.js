import * as Phaser from 'phaser';
import { playTone } from '../penrose/sound.js';
import { findPlatform } from '../rings.js';
import { CELL_REACH } from './tuning.js';

const COLOR = 0xffc46b; // 기록과 숨은 출구의 빛
const ROOM = 150; // 방의 높이(px)
const RECORD = { x: 70, up: 46 }; // 기록이 놓인 곳. 발판 가운데에서 잰 거리(px)
const NEEDED = 3; // 샛길을 여는 데 필요한 조각의 수
const OPENED = { name: '숨은 신호', line: '위쪽에 지도에 없는 길이 나타났습니다', color: '#ffc46b' };
const FOUND = { name: '관측 기록 원본', line: '갈림길에 네 번째 출구가 열립니다', color: '#ffc46b' };
const { Linear } = Phaser.Math;
const { Wrap } = Phaser.Math.Angle;

// 샛길과 그 끝의 버려진 관측실. 조각 셋을 다 합치면 샛길이 드러나고, 기록을 찾으면 갈림길에 숨은 출구가 열린다. 방 그림은 임시다.
export class Lab {
  // world: 원점이 블랙홀 중심인 컨테이너. 발판보다 먼저 만들어야 방이 발판 뒤에 그려진다
  constructor(scene, world) {
    this.scene = scene;
    this.floor = findPlatform('lab');
    this.door = findPlatform('sideA');
    this.hosts = ['blockM', 'blockN'].map(findPlatform);
    this.room = scene.add.graphics();
    this.glow = scene.add.image(0, 0, 'glow').setTint(COLOR).setBlendMode(Phaser.BlendModes.ADD);
    this.light = scene.add.graphics();
    world.add([this.room, this.glow, this.light]);
    // 샛길을 알아보게 하는 작은 등
    this.lamps = ['sideA', 'sideB'].map((name) => ({
      platform: findPlatform(name),
      image: scene.add.image(0, 0, 'glow').setTint(COLOR).setBlendMode(Phaser.BlendModes.ADD),
    }));
    world.add(this.lamps.map(({ image }) => image));
    this.drawRoom();
    this.begin();
  }

  // 처음부터 다시
  begin() {
    this.found = false; // 기록을 찾았는지
    this.opened = false; // 샛길이 드러났는지
  }

  // 발판 가운데에서 옆으로 x, 위로 up만큼 떨어진 곳(블랙홀 기준)
  at(x, up) {
    const { angle, radius } = this.floor.home;
    const turn = angle + x / radius;
    return { x: Math.sin(turn) * (radius + up), y: -Math.cos(turn) * (radius + up) };
  }

  get here() {
    return this.floor.radius !== Infinity && this.floor.collapsing === 0;
  }

  // 지금 가장 크게 합쳐진 조각의 수
  get joined() {
    return Math.max(0, ...this.scene.chips.afloat.map(({ mass }) => mass));
  }

  // 물리 스텝마다 주인공이 움직인 뒤에 부른다.
  step(player) {
    if (!this.opened && this.joined >= NEEDED) {
      this.opened = true;
      this.scene.opening.reveal();
      this.scene.captions.show(OPENED);
      playTone(this.scene, 'sine', 0.7, 330, 660, 0.1);
    }
    if (this.found || !this.here || !player.alive) return;
    const { angle, radius } = this.floor.home;
    const around = Wrap(angle + RECORD.x / radius - player.angleAround) * radius;
    if (Math.hypot(around, radius + RECORD.up - player.centerRadius) > CELL_REACH) return;
    this.found = true;
    this.scene.captions.show(FOUND);
    [392, 523, 784].forEach((pitch, i) => this.scene.time.delayedCall(i * 130, () => playTone(this.scene, 'triangle', 0.5, pitch, pitch, 0.09)));
  }

  // 방은 움직이지 않으므로 한 번만 그린다.
  drawRoom() {
    const { room } = this;
    const half = this.floor.length / 2 - 18;
    const line = (up, from = -half, to = half) => Array.from({ length: 13 }, (_, i) => this.at(Linear(from, to, i / 12), up));
    const panel = (x, up, width, height) => [...line(up, x, x + width), ...line(up + height, x, x + width).reverse()];
    room.fillStyle(0x0d1424, 0.94).fillPoints(panel(-half, 0, half * 2, ROOM), true);
    room.fillStyle(0x18233a).fillPoints(panel(-half, 0, half * 2, 26), true);
    for (let i = 0; i < 4; i++) {
      const x = -half + 20 + (i * (half * 2 - 20)) / 4;
      const width = (half * 2 - 100) / 4;
      room.fillStyle(0x060a14).fillPoints(panel(x, 62, width, 62), true); // 창
      room.lineStyle(3, 0x4a5a78).strokePoints(panel(x, 62, width, 62), true);
      room.lineStyle(2, 0x2c3a56).strokePoints([this.at(x + width * 0.3, 62), this.at(x + width * 0.55, 98), this.at(x + width * 0.4, 124)]); // 금
    }
    room.lineStyle(7, 0xb9a79a).strokePoints(line(ROOM, -half - 8, half + 8));
    room.lineStyle(3, 0x5d6a85).strokePoints(line(ROOM + 7, -half + 30, half - 60));
    for (const x of [-half, half]) {
      const foot = this.at(x, 78); // 양쪽 벽의 아래는 드나드는 문
      const top = this.at(x, ROOM);
      room.lineStyle(7, 0xb9a79a).lineBetween(foot.x, foot.y, top.x, top.y);
    }
    room.fillStyle(0x33415e).fillPoints(panel(RECORD.x - 15, 0, 30, 24), true); // 기록을 받친 대
    room.fillStyle(0x8a94ab).fillPoints(panel(RECORD.x - 19, 22, 38, 5), true);
  }

  drawLamps(time) {
    for (const { platform, image } of this.lamps) {
      const { radius, angle } = platform;
      image.setVisible(radius !== Infinity && platform.collapsing === 0);
      if (!image.visible) continue;
      const size = 90 + 25 * Math.sin(time * 3);
      const x = Math.sin(angle) * (radius + 10);
      const y = -Math.cos(angle) * (radius + 10);
      image.setPosition(x, y).setDisplaySize(size, size).setAlpha(0.75);
      this.light.fillStyle(COLOR).fillCircle(x, y, 4);
    }
  }

  // 아직 숨은 샛길의 흔적: 희미한 점선과, 합친 조각만큼 켜지는 등 세 개
  drawGhost(time, zoom) {
    if (this.opened || !this.hosts.includes(this.scene.opening.checkpoint)) return;
    const { light, joined } = this;
    const { angle, radius, length } = this.door.home;
    const at = (x, up) => [Math.sin(angle + x / radius) * (radius + up), -Math.cos(angle + x / radius) * (radius + up)];
    const alpha = 0.3 + 0.2 * Math.sin(time * 2.5);
    light.lineStyle(2 / zoom, COLOR, alpha);
    for (let x = -length / 2; x < length / 2; x += 14) light.lineBetween(...at(x, 0), ...at(x + 8, 0));
    for (let i = 0; i < NEEDED; i++) {
      const [x, y] = at((i - 1) * 20, 18);
      light.lineStyle(2 / zoom, COLOR, 0.8).strokeCircle(x, y, 6);
      if (i < joined) light.fillStyle(COLOR).fillCircle(x, y, 4);
    }
  }

  draw(time, zoom) {
    const { light, here } = this;
    this.room.setVisible(here);
    light.clear();
    this.drawLamps(time);
    this.drawGhost(time, zoom);
    this.glow.setVisible(here);
    if (!here) return;
    const beat = 0.5 + 0.5 * Math.sin(time * 2.6);
    const spot = this.at(RECORD.x, RECORD.up + 4 * beat);
    const size = this.found ? 120 : 190 + 40 * beat;
    this.glow.setPosition(spot.x, spot.y).setDisplaySize(size, size).setAlpha(this.found ? 0.2 : 0.75);
    if (this.found) return;
    const angle = this.floor.home.angle + RECORD.x / this.floor.home.radius;
    const corner = (w, h) => ({
      x: spot.x + Math.cos(angle) * w + Math.sin(angle) * h,
      y: spot.y + Math.sin(angle) * w - Math.cos(angle) * h,
    });
    const box = (w, h) => [corner(-w, -h), corner(w, -h), corner(w, h), corner(-w, h)];
    light.fillStyle(0x1a1208).fillPoints(box(15, 12), true);
    light.fillStyle(COLOR).fillPoints(box(12, 9), true);
    light.fillStyle(0xfff3d8).fillPoints(box(8, 2), true);
    light.lineStyle(2 / zoom, COLOR, 0.8 * (1 - beat)).strokeCircle(spot.x, spot.y, 22 + 26 * beat);
  }
}
