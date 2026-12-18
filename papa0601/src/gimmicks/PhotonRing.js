import { playTone } from '../penrose/sound.js';
import { BODY_HEIGHT, stepBody } from '../physics.js';
import { AIM_GAP, RIDES, RIDE_SPEED, RING_DROP, RING_RADIUS } from './tuning.js';

const LIGHT = 0xffe9c4;
const AIM_COLOR = 0xd9ccff;
const LAND_COLOR = 0xffe08a; // 지금 뛰어내리면 발판에 닿는다
const PHOTONS = 26; // 고리를 도는 빛알 수
const DOT_EVERY = 5; // 궤적 점 사이의 스텝 수

// 광자 고리: 블랙홀을 도는 얇은 빛의 궤도. 위에서 떨어지다 닿으면 올라타 저절로 돈다.
// Space로 뛰어내리면 그 자리에서 다이빙한다. 떨어진 높이(peak)는 타고 있는 동안에도 남아서 펜로즈가 약해지지 않는다.
// 펜로즈로 솟을 때는 그냥 지나간다. 다시 떨어지면 또 받아 주지만 RIDES번까지만이고, 그 뒤에는 꺼진다.
export class PhotonRing {
  // booster: 펜로즈 부스터, goal: 노리는 발판(카메라가 그 높이까지 보여 준다)
  constructor(scene, booster, goal) {
    this.scene = scene;
    this.booster = booster;
    this.goal = goal;
    this.lines = scene.add.graphics();
    this.shown = 0;
    this.clock = 0;
    scene.player.jumpKey.on('down', () => (this.pressed = true));
    this.reset();
  }

  reset() {
    this.on = false; // 고리가 켜져 있는지
    this.riding = false;
    this.ridesLeft = RIDES;
    this.pressed = false;
    this.aim = null;
  }

  // 화면에 들어와야 하는 높이
  get viewReach() {
    return this.riding ? this.goal.home.radius + 60 : 0;
  }

  // 물리 스텝마다 주인공이 움직인 뒤에 부른다. before: 움직이기 전의 radius
  afterMove(player, before) {
    const falling = player.alive && !player.grounded && player.fallSpeed > 0;
    if (this.on && this.ridesLeft > 0 && falling && !this.riding && before > RING_RADIUS && player.radius <= RING_RADIUS) this.board(player);
  }

  board(player) {
    this.riding = true;
    this.ridesLeft -= 1;
    this.pressed = false;
    player.launched = false;
    player.flung = false;
    playTone(this.scene, 'sine', 0.35, 300, 900, 0.1);
  }

  // 타고 있는 동안 주인공을 직접 옮긴다. true면 물리를 건너뛴다.
  step(dt, player) {
    if (!this.riding) return false;
    if (!this.on || this.pressed) {
      this.leave(player);
      return false;
    }
    player.angleAround += (RIDE_SPEED * dt) / RING_RADIUS;
    player.radius = RING_RADIUS;
    player.speedAround = RIDE_SPEED;
    player.fallSpeed = 0;
    player.jumpBuffer = 0;
    player.grounded = false;
    player.setFlipX(false);
    this.aim = this.booster.held ? this.foresee(player) : null;
    return true;
  }

  leave(player) {
    this.riding = false;
    this.aim = null;
    player.fallSpeed = RING_DROP;
    player.jumpBuffer = 0;
    playTone(this.scene, 'triangle', 0.2, 700, 240, 0.08);
    if (this.ridesLeft === 0) playTone(this.scene, 'sawtooth', 0.5, 420, 60, 0.07);
  }

  // 지금 뛰어내려 AIM_GAP에서 펜로즈를 쓰면 날아갈 길
  foresee(player) {
    const { size } = this.booster.hole;
    const { controls } = player;
    const body = { angleAround: player.angleAround, radius: RING_RADIUS, peak: player.peak, speedAround: RIDE_SPEED, fallSpeed: RING_DROP, diving: true };
    for (let i = 0; i < 60 && body.radius + BODY_HEIGHT / 2 - size > AIM_GAP; i++) stepBody(body, 1 / 60, size, controls);
    const speed = this.booster.launchSpeed(player.peak - body.radius, body.radius + BODY_HEIGHT / 2);
    return player.predictLaunch(speed, () => 1 / 60, size, () => false, 220, body);
  }

  draw(dt, view, project) {
    this.clock += dt;
    const lit = this.on && (this.riding || this.ridesLeft > 0);
    // 마지막으로 탈 때는 꺼질 듯 깜빡인다.
    const flicker = this.ridesLeft + (this.riding ? 1 : 0) > 1 ? 1 : 0.5 + 0.3 * Math.sin(this.clock * 23) * Math.sin(this.clock * 7);
    this.shown += ((lit ? flicker : 0) - this.shown) * (1 - Math.exp(-12 * dt));
    this.lines.clear();
    if (this.shown < 0.02) return;
    const radius = RING_RADIUS * view.zoom;
    this.lines.lineStyle(9 * view.zoom, LIGHT, 0.16 * this.shown).strokeCircle(view.x, view.y, radius);
    this.lines.lineStyle(2, LIGHT, 0.85 * this.shown).strokeCircle(view.x, view.y, radius);
    for (let i = 0; i < PHOTONS; i++) {
      const angle = (i * Math.PI * 2) / PHOTONS + (this.clock * RIDE_SPEED) / RING_RADIUS;
      const { x, y } = project(angle, RING_RADIUS);
      this.lines.fillStyle(0xffffff, this.shown).fillCircle(x, y, (i % 3 === 0 ? 4 : 2.4) * view.zoom);
    }
    if (!this.aim) return;
    const { points, end } = this.aim;
    this.lines.fillStyle(end === 'land' ? LAND_COLOR : AIM_COLOR, end === 'land' ? 1 : 0.55);
    for (let i = 0; i < points.length; i += DOT_EVERY) {
      if (!points[i].rising && end !== 'land' && points[i].radius < RING_RADIUS) break;
      const { x, y } = project(points[i].angle, points[i].radius);
      this.lines.fillCircle(x, y, 3 * view.zoom);
    }
  }
}
