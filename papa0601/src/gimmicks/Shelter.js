import * as Phaser from 'phaser';
import { speedToReach } from '../gravity.js';
import { KeyPrompt } from '../opening/KeyPrompt.js';
import { playTone } from '../penrose/sound.js';
import { PLATFORMS, findPlatform } from '../rings.js';
import { PRESS_TIME, SHELTER_ROOF, SHELTER_ROOM, SHELTER_TUBE, SNAP_REACH } from './tuning.js';

const { Linear } = Phaser.Math;
const ELBOW = 10; // 몸 가운데가 터널 끝에서 이만큼 나와야 빠져나온 것이다(px)
const SLACK = 0.5; // 벽에 닿아 있을 때의 계산 오차(px)
const GUIDE_RANGE = 420; // 입구가 이만큼 가까우면 들어가는 길을 화살표로 보여 준다(px)
const CREAK_EVERY = 0.22; // 눌리는 소리의 간격(초)

const OPEN_COLOR = 0x82f6f4; // 들어갈 수 있다
const SHUT_COLOR = 0xff7a66; // 키가 커서 못 들어간다
const PRESS_COLOR = 0xa98bff; // 모인 힘
const SINK_COLOR = 0xff3b2e; // 가라앉는 중
const TUNNEL = { width: 200, height: 62, slice: 20 }; // 터널 그림(px). 휘어진 바닥에 맞게 slice씩 잘라 세운다

// 맵에 있는 쉘터 전부
export class Shelters {
  constructor(scene) {
    this.prompt = new KeyPrompt(scene, 'S');
    this.all = PLATFORMS.filter((platform) => platform.shelter).map(
      (floor) => new Shelter(scene, floor, findPlatform(`${floor.name}Roof`)),
    );
  }

  reset() {
    for (const shelter of this.all) shelter.reset();
  }

  sink(dt, player) {
    for (const shelter of this.all) shelter.sink(dt, player);
  }

  // 주인공이 움직이기 전. S를 누르면 웅크리고, 천장 아래에서는 일어서지도 뛰지도 못한다.
  before(player) {
    for (const shelter of this.all) shelter.from = shelter.offset(player);
    if (player.locked) return;
    const inside = this.all.some((shelter) => shelter.inside);
    player.crouching = inside || (player.grounded && player.crouchKey.isDown);
    if (inside) player.jumpBuffer = 0;
  }

  // 주인공이 움직인 뒤. 튀어 올랐으면 { power, apex }를 돌려준다.
  after(dt, player, holeSize) {
    let snap = null;
    for (const shelter of this.all) snap = shelter.after(dt, player, holeSize) ?? snap;
    return snap;
  }

  draw(dt, player, zoom, project) {
    for (const shelter of this.all) shelter.draw(player, zoom, project);
    const asks = this.all.some((shelter) => shelter.standing(player) && !shelter.inside && shelter.offset(player) < SHELTER_TUBE[0]);
    this.prompt.draw(dt, asks && !player.crouching ? project(player.angleAround, player.radius + 92) : null, OPEN_COLOR);
  }
}

// 쉘터: 낮은 터널이 놓인 발판. 늘어난 키로는 막히고, 웅크리면 지나갈 수 있다.
// 안에 있는 동안 눌린 몸이 힘을 모으고(press), 빠져나오는 순간 튀어 오른다. 그 높이가 다음 펜로즈의 힘이 된다.
// 올라서 있는 동안 쉘터는 블랙홀로 가라앉는다(배우는 쉘터는 빼고). 그래서 더 모을지 나갈지 골라야 한다.
class Shelter {
  // floor: 바닥 발판, roof: 천장 발판(위에서 밟을 수 있다)
  constructor(scene, floor, roof) {
    this.scene = scene;
    this.floor = floor;
    this.roof = roof;
    this.glow = scene.add.graphics();
    const texture = scene.textures.get('shelter-tunnel');
    this.tunnel = Array.from({ length: TUNNEL.width / TUNNEL.slice }, (_, i) => {
      if (!texture.has(`slice${i}`)) texture.add(`slice${i}`, 0, i * TUNNEL.slice, 0, TUNNEL.slice, TUNNEL.height);
      return { image: scene.add.image(0, 0, 'shelter-tunnel', `slice${i}`).setOrigin(0.5, 1), x: (i + 0.5) * TUNNEL.slice - TUNNEL.width / 2 };
    });
    this.art = scene.add.graphics();
    this.reset();
  }

  reset() {
    this.press = 0; // 모인 힘(0~1)
    this.inside = false;
    this.creak = 0;
  }

  // 쉘터 오른쪽 끝에서 잰 위치(px). 쉘터 위에서는 음수다
  offset(player) {
    return Phaser.Math.Angle.Wrap(player.angleAround - this.floor.end) * this.floor.radius;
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
    const down = this.standing(player) ? floor.shelter.sink * dt : 0;
    for (const platform of [floor, roof]) {
      platform.radiusBefore = platform.radius;
      platform.radius -= down;
      platform.moved.radius = -down;
    }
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
    if (player.fallSpeed < 0 || height < -2 || height > SHELTER_ROOF - 4) return;
    const left = SHELTER_TUBE[0] - ELBOW;
    const right = SHELTER_TUBE[1] + ELBOW;
    const at = this.offset(player);
    if (at <= left || at >= right) return;
    const wall = this.from < left + SLACK ? left : this.from > right - SLACK ? right : null;
    if (wall === null) return; // 이미 안에 있다
    player.angleAround = this.floor.end + wall / this.floor.radius;
    player.speedAround = 0;
  }

  draw(player, zoom, project) {
    const { art, floor } = this;
    art.clear();
    this.glow.clear();
    const shown = floor.radius !== Infinity && floor.collapsing === 0;
    for (const { image } of this.tunnel) image.setVisible(shown);
    if (!shown) return;

    const now = this.scene.time.now / 1000;
    const point = (x, height) => project(floor.end + x / floor.radius, floor.radius + height);
    const [left, right] = SHELTER_TUBE;
    const line = (height, from = left, to = right) => Array.from({ length: 9 }, (_, i) => point(Linear(from, to, i / 8), height));
    const fits = player.crouching;
    const color = fits ? OPEN_COLOR : SHUT_COLOR;
    const pulse = 0.5 + 0.5 * Math.sin(now * 5);

    // 터널 둘레의 빛. 멀리서도 눈에 띄게 한다
    const frame = [...line(0), ...line(SHELTER_ROOM).reverse()];
    this.glow.lineStyle(22 * zoom, OPEN_COLOR, 0.08 + 0.12 * pulse).strokePoints(frame, true);
    for (const { image, x } of this.tunnel) {
      const spot = point((left + right) / 2 + x, 0);
      image.setPosition(spot.x, spot.y).setRotation(spot.lean).setScale(zoom * 1.03, zoom); // 조각 사이가 벌어지지 않게 조금 넓힌다
    }

    // 모인 힘: 천장에서 바닥으로 짓누르는 빛
    const glow = this.press * (0.75 + 0.25 * Math.sin(now * 20));
    for (let i = 0; i < 4 && glow > 0; i++) {
      const height = SHELTER_ROOM * (1 - (i + 1) * 0.2 * this.press);
      art.lineStyle(2 * zoom, PRESS_COLOR, glow * (1 - i * 0.2)).strokePoints(line(height));
    }

    // 입구 테두리: 지금 키로 들어갈 수 있으면 청록, 아니면 산호색
    for (const [x, way] of [[left, -1], [right, 1]]) {
      const [low, high] = [point(x, 0), point(x, SHELTER_ROOM)];
      art.lineStyle(5 * zoom, color, 0.9).lineBetween(low.x, low.y, high.x, high.y);
      const edge = point(x + way * 14, SHELTER_ROOM);
      art.lineBetween(high.x, high.y, edge.x, edge.y);
    }
    const at = this.offset(player);
    if (at > left - GUIDE_RANGE && at < left && !this.inside) this.drawGuide(art, point, now, color, zoom);
    if (this.standing(player) && floor.shelter.sink > 0) this.drawSinking(art, point, line, now, zoom);
  }

  // 천장 높이를 입구 앞까지 이어 그은 점선과, 안으로 들어가는 화살표
  drawGuide(art, point, now, color, zoom) {
    const [left] = SHELTER_TUBE;
    for (let i = 0; i < 5; i++) {
      const [from, to] = [point(left - 14 - i * 16, SHELTER_ROOM), point(left - 23 - i * 16, SHELTER_ROOM)];
      art.lineStyle(3 * zoom, color, 0.8 - i * 0.14).lineBetween(from.x, from.y, to.x, to.y);
    }
    const run = (now * 1.4) % 1;
    for (let i = 0; i < 3; i++) {
      const x = left + 18 + 26 * (i + run);
      const tip = point(x + 10, 20);
      art.lineStyle(4 * zoom, OPEN_COLOR, 0.9 * (i === 0 ? run : i === 2 ? 1 - run : 1));
      for (const height of [10, 30]) {
        const foot = point(x, height);
        art.lineBetween(foot.x, foot.y, tip.x, tip.y);
      }
    }
  }

  // 가라앉는 중: 바닥 밑이 붉게 깜빡이고 아래로 화살표가 흐른다
  drawSinking(art, point, line, now, zoom) {
    const width = this.floor.length;
    art.lineStyle(4 * zoom, SINK_COLOR, 0.35 + 0.5 * Math.sin(now * 9) ** 2).strokePoints(line(-14, -width, 0));
    const run = (now * 1.2) % 1;
    for (const share of [0.2, 0.5, 0.8]) {
      const x = -width * share;
      const tip = point(x, -44 - 26 * run);
      art.lineStyle(4 * zoom, SINK_COLOR, 1 - run);
      for (const side of [-12, 12]) {
        const foot = point(x + side, -32 - 26 * run);
        art.lineBetween(foot.x, foot.y, tip.x, tip.y);
      }
    }
  }
}
