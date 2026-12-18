import * as Phaser from 'phaser';
import { STEP } from '../physics.js';
import { GUN_SPOT, PLATFORMS, findPlatform } from '../rings.js';
import { CursorDemo } from './CursorDemo.js';
import { GunMoment } from './GunMoment.js';
import { KeyPrompt } from './KeyPrompt.js';
import { LIE_TIME, RISE_TIME, SINK_RAMP, SINK_SPEED, WAKE_ZOOM } from './tuning.js';

const { Clamp, Linear, Easing } = Phaser.Math;
const PROMPT_CLOSENESS = 0.6; // 첫 다이빙에서 이만큼 블랙홀에 가까워야 Space 키를 보여 준다(0~1). 너무 일찍 누르지 않게
const PENROSE_COLOR = 0xd9ccff;
const AHEAD = (255 * Math.PI) / 180; // 다시 시작할 곳에서 이 각도보다 앞의 발판은 아직 나타나지 않는다(rad)
const GUN_COLOR = 0x34e9ed;

// 게임 첫 장면: 가라앉는 시설 조각에서 눈뜨기 → 첫 펜로즈 → 몇 번의 다이빙 → 중력건
// 죽으면 가장 멀리 간 발판에서 바로 다시 시작한다.
export class Opening {
  constructor(scene) {
    this.scene = scene;
    this.wreck = findPlatform('wreck');
    this.gunPlatform = findPlatform('beyond');
    this.pickup = new GunMoment(scene, GUN_SPOT, this.gunPlatform);
    this.prompt = new KeyPrompt(scene);
    this.holdPrompt = new KeyPrompt(scene, null, true);
    this.beforeLedge = findPlatform('stepA2'); // 여기서는 꾹 눌러 뛰어야 다음 발판에 오른다
    this.cursor = new CursorDemo(scene);
    this.anyKey = false;
    scene.input.keyboard.on('keydown', () => (this.anyKey = true));
    this.begin();
  }

  // 맨 처음부터
  begin() {
    this.checkpoint = this.wreck;
    this.waking = 0; // 눈뜨기 시작하고 지난 시간(초). 다 일어나면 null
    this.climbed = false; // 꾹 눌러 높은 발판에 올라 봤는지
    this.learned = false; // 펜로즈로 첫 발판에 올라섰는지
    this.pickup.reset();
  }

  // 지나온 발판들. 무너져서 되돌아갈 수 없고, 다이빙할 길도 막지 않는다.
  get passed() {
    return PLATFORMS.slice(0, PLATFORMS.indexOf(this.checkpoint));
  }

  // 출구는 갈림길에 서야 나타난다. 그 전에 중력건으로 잡아 지름길로 쓰지 못하게 한다.
  // 한 바퀴 가까이 앞에 있는 발판은 아직 없는 것으로 둔다. 길이 한 바퀴를 넘어서, 안 그러면 머리 위에 겹쳐 지름길이 된다.
  reveal() {
    const reached = PLATFORMS.indexOf(this.checkpoint);
    for (const platform of PLATFORMS.slice(reached + 1)) {
      const open = platform.fork === this.checkpoint.name && (!platform.secret || this.scene.lab.found);
      const close = platform.home.angle - this.checkpoint.home.angle < AHEAD && (!platform.veiled || this.scene.lab.opened);
      const near = platform.fork ? open : close;
      if (near && platform.radius === Infinity) platform.reset();
      else if (!near) platform.vanish();
    }
  }

  // 다시 시작할 곳. 발판 왼쪽이라 오른쪽 다이빙까지 달릴 자리가 있다.
  get start() {
    const { home, length } = this.checkpoint;
    const along = this.checkpoint === this.wreck ? 0 : this.checkpoint.shelter ? -0.42 : -0.2; // 가운데에서 얼마나 떨어질지(발판 길이의 비율)
    return { angle: home.angle + (along * length) / home.radius, radius: home.radius };
  }

  // 주인공이 다시 나타날 때. 바로 전에 begin을 불렀으면 눈뜨는 장면부터 시작한다.
  restart(player) {
    for (const platform of PLATFORMS) platform.reset();
    for (const passed of this.passed) passed.vanish();
    this.reveal();
    if (this.checkpoint === this.wreck) this.sinking = 0;
    else this.wreck.vanish();
    if (this.pickup.state !== 'done') this.pickup.reset();
    player.radius = player.peak = this.start.radius;
    this.anyKey = false;
    if (this.waking !== 0) return;
    player.tilt = -Math.PI / 2;
    if (this.scene.title.shown) return; // 타이틀에서는 카메라가 멀리서 다가온다
    const camera = this.scene.cameras.main;
    this.scene.tweens.killTweensOf(camera);
    camera.setZoom(WAKE_ZOOM).fadeIn(1300, 0, 0, 0);
    this.scene.tweens.add({ targets: camera, zoom: 1, duration: 2600, ease: 'Sine.easeInOut' });
  }

  get timeScale() {
    return this.pickup.timeScale;
  }

  // 물리 스텝마다 주인공을 움직이기 전에 부른다. true면 연출이 주인공을 직접 옮겼다.
  step(dt, player) {
    this.wake(player);
    this.sink(dt);
    const carried = this.pickup.step(dt, player);
    player.locked = this.waking !== null || this.pickup.busy;

    const platform = player.grounded && player.standingOn;
    this.climbed ||= PLATFORMS.indexOf(platform) > PLATFORMS.indexOf(this.beforeLedge);
    // 다시 시작할 곳은 가장 멀리 간 발판이다. 가벼운 발판은 잔해가 없어 다시 오를 수 없으므로 뺀다.
    if (platform && platform.weight !== 'light' && !platform.stone && PLATFORMS.indexOf(platform) > PLATFORMS.indexOf(this.checkpoint)) {
      this.checkpoint = platform;
      this.learned = true;
      for (const passed of this.passed) passed.collapse();
      this.reveal();
    }
    return carried;
  }

  wake(player) {
    player.tilt = 0;
    if (this.waking === null) return;
    this.waking += STEP;
    if (this.anyKey && this.waking > 0.5) this.waking = Math.max(this.waking, LIE_TIME);
    const up = Clamp((this.waking - LIE_TIME) / RISE_TIME, 0, 1);
    player.tilt = Linear(-Math.PI / 2, 0, Easing.Back.Out(up));
    player.crouching = up > 0 && up < 1;
    if (up === 1) this.waking = null;
  }

  sink(dt) {
    if (this.waking !== null || this.wreck.radius === Infinity) return;
    this.sinking += dt;
    const t = this.sinking;
    const radius = this.wreck.home.radius - SINK_SPEED * (t + t ** 3 / (3 * SINK_RAMP ** 2));
    // 삼켜지면 없는 발판이 된다. 중력건을 얻을 때까지 남아 있으면 다음 다이빙 길을 막으므로 화면 밖에서 없앤다.
    const gone = radius <= 270 || this.pickup.state !== 'floating';
    this.wreck.radius = gone ? Infinity : radius;
    this.wreck.radiusBefore = this.wreck.radius;
  }

  draw(dt, player, booster, zoom, project) {
    this.pickup.draw(dt, player, zoom, project);
    const { alive } = player;
    this.cursor.draw(dt, alive && this.pickup.prompting ? this.pickup.aimPath : null, GUN_COLOR);
    const teach = !this.learned && booster.preview && booster.closeness(player) > PROMPT_CLOSENESS;
    const beside = project(player.angleAround, player.centerRadius);
    this.prompt.draw(dt, teach ? { x: beside.x + 84 * zoom, y: beside.y - 8 } : null, PENROSE_COLOR);
    const high = !this.climbed && player.grounded && player.standingOn === this.beforeLedge && alive;
    this.holdPrompt.draw(dt, high ? { x: beside.x, y: beside.y - 64 * zoom } : null, GUN_COLOR);
  }
}
