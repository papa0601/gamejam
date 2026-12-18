import * as Phaser from 'phaser';
import { speedToReach } from '../gravity.js';
import { KeyPrompt } from '../opening/KeyPrompt.js';
import { playTone } from '../penrose/sound.js';
import { PRESS_TIME, SHELTER_ROOM, SHELTER_SINK, SHELTER_TUBE, SNAP_REACH } from './tuning.js';

const { Linear } = Phaser.Math;
const ELBOW = 10; // 몸 가운데가 터널 끝에서 이만큼 나와야 빠져나온 것이다(px)
const SLACK = 0.5; // 벽에 닿아 있을 때의 계산 오차(px)
const CREAK_EVERY = 0.22; // 눌리는 소리의 간격(초)

const OPEN_COLOR = 0x82f6f4; // 들어갈 수 있다
const SHUT_COLOR = 0xff7a66; // 키가 커서 못 들어간다
const PRESS_COLOR = 0xa98bff; // 모인 힘
const INSIDE_COLOR = 0x0a1020;

// 쉘터: 낮은 터널이 놓인 발판. 늘어난 키로는 막히고, 웅크리면 지나갈 수 있다.
// 안에 있는 동안 눌린 몸이 힘을 모으고(press), 빠져나오는 순간 튀어 오른다. 그 높이가 다음 펜로즈의 힘이 된다.
// 올라서 있는 동안 쉘터는 블랙홀로 가라앉는다. 그래서 더 모을지 나갈지 골라야 한다.
export class Shelter {
  // floor: 바닥 발판, roof: 천장 발판(위에서 밟을 수 있다)
  constructor(scene, floor, roof) {
    this.scene = scene;
    this.floor = floor;
    this.roof = roof;
    this.roofHeight = roof.home.radius - floor.home.radius;
    this.art = scene.add.graphics();
    this.prompt = new KeyPrompt(scene, 'S');
    this.reset();
  }

  reset() {
    this.press = 0; // 모인 힘(0~1)
    this.inside = false;
    this.creak = 0;
  }

  // 쉘터 가운데에서 오른쪽으로 떨어진 거리(px)
  offset(player) {
    return (player.angleAround - this.floor.angle) * this.floor.radius;
  }

  isInside(player) {
    const at = this.offset(player);
    return this.standing(player) && at > SHELTER_TUBE[0] - ELBOW + SLACK && at < SHELTER_TUBE[1] + ELBOW - SLACK;
  }

  standing(player) {
    return player.grounded && player.standingOn === this.floor;
  }

  // 발판이 움직일 때. 올라서 있는 동안 가라앉는다.
  sink(dt, player) {
    const { floor, roof } = this;
    if (floor.radius === Infinity || floor.collapsing > 0) return;
    const down = this.standing(player) ? SHELTER_SINK * dt : 0;
    for (const platform of [floor, roof]) {
      platform.radiusBefore = platform.radius;
      platform.radius -= down;
      platform.moved.radius = -down;
    }
  }

  // 주인공이 움직이기 전. S를 누르면 웅크리고, 천장 아래에서는 일어서지도 뛰지도 못한다.
  before(player) {
    this.from = this.offset(player);
    if (player.locked) return;
    player.crouching = this.inside || (player.grounded && player.crouchKey.isDown);
    if (this.inside) player.jumpBuffer = 0;
  }

  // 주인공이 움직인 뒤. 튀어 올랐으면 { power, apex }를 돌려준다.
  after(dt, player, holeSize) {
    if (this.floor.radius === Infinity) return null;
    this.block(player);
    const wasInside = this.inside;
    this.inside = this.isInside(player);
    if (this.inside) {
      this.press = Math.min(1, this.press + dt / PRESS_TIME);
      this.creak -= dt;
      if (this.creak <= 0) {
        this.creak = CREAK_EVERY;
        playTone(this.scene, 'sawtooth', 0.12, 70 + 160 * this.press, 50 + 120 * this.press, 0.05);
      }
      return null;
    }
    if (!wasInside) return null;
    const power = this.press;
    const apex = this.floor.radius + Linear(...SNAP_REACH, power);
    this.press = 0;
    player.crouching = false;
    player.launch(speedToReach(holeSize, player.radius, apex));
    return { power, apex };
  }

  // 서 있는 채로는 터널 입구에 막힌다. 아래에서 솟아오를 때는 다른 발판처럼 뚫고 지나간다.
  block(player) {
    if (player.crouching && player.grounded) return;
    const height = player.radius - this.floor.radius;
    if (player.fallSpeed < 0 || height < -2 || height > this.roofHeight - 4) return;
    const left = SHELTER_TUBE[0] - ELBOW;
    const right = SHELTER_TUBE[1] + ELBOW;
    const at = this.offset(player);
    if (at <= left || at >= right) return;
    const wall = this.from < left + SLACK ? left : this.from > right - SLACK ? right : null;
    if (wall === null) return; // 이미 안에 있다
    player.angleAround = this.floor.angle + wall / this.floor.radius;
    player.speedAround = 0;
  }

  draw(dt, player, zoom, project) {
    const { art, floor } = this;
    art.clear();
    const shown = floor.radius !== Infinity && floor.collapsing === 0;
    const fits = player.crouching;
    const near = shown && this.standing(player) && !this.inside;
    const beside = project(player.angleAround, player.radius + 92);
    this.prompt.draw(dt, near && !fits && this.offset(player) < 0 ? beside : null, OPEN_COLOR);
    if (!shown) return;

    const point = (x, height) => project(floor.angle + x / floor.radius, floor.radius + height);
    const [left, right] = SHELTER_TUBE;
    const line = (height) => Array.from({ length: 9 }, (_, i) => point(Linear(left, right, i / 8), height));
    art.fillStyle(INSIDE_COLOR, 0.85).fillPoints([...line(0), ...line(SHELTER_ROOM).reverse()], true);

    // 모인 힘: 천장에서 바닥으로 짓누르는 빛
    const glow = this.press * (0.75 + 0.25 * Math.sin(this.scene.time.now * 0.02));
    for (let i = 0; i < 4 && glow > 0; i++) {
      const height = SHELTER_ROOM * (1 - (i + 1) * 0.2 * this.press);
      art.lineStyle(2 * zoom, PRESS_COLOR, glow * (1 - i * 0.2)).strokePoints(line(height));
    }

    // 입구 테두리: 지금 키로 들어갈 수 있으면 청록, 아니면 산호색
    const color = fits ? OPEN_COLOR : SHUT_COLOR;
    for (const [x, way] of [[left, -1], [right, 1]]) {
      const [low, high] = [point(x, 0), point(x, SHELTER_ROOM)];
      art.lineStyle(4 * zoom, color, 0.9).lineBetween(low.x, low.y, high.x, high.y);
      const edge = point(x + way * 12, SHELTER_ROOM);
      art.lineBetween(high.x, high.y, edge.x, edge.y);
    }
  }
}
