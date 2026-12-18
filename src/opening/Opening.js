import * as Phaser from 'phaser';
import { STEP } from '../physics.js';
import { HOOK_SPOT, findPlatform } from '../rings.js';
import { CursorDemo } from './CursorDemo.js';
import { HookMoment } from './HookMoment.js';
import { KeyPrompt } from './KeyPrompt.js';
import { LIE_TIME, RISE_TIME, SINK_RAMP, SINK_SPEED, WAKE_ZOOM } from './tuning.js';

const { Clamp, Linear, Easing } = Phaser.Math;
const PROMPT_CLOSENESS = 0.6; // 첫 다이빙에서 이만큼 블랙홀에 가까워야 Space 키를 보여 준다(0~1). 너무 일찍 누르지 않게
const PENROSE_COLOR = 0xd9ccff;
const HOOK_COLOR = 0x34e9ed;

// 게임 첫 장면: 가라앉는 시설 조각에서 눈뜨기 → 첫 펜로즈 → 몇 번의 다이빙 → 그래플링 훅
// 죽으면 마지막으로 밟은 발판에서 바로 다시 시작한다.
export class Opening {
  // moveWreck(radius): 가라앉는 조각의 그림을 옮기는 함수
  constructor(scene, moveWreck) {
    this.scene = scene;
    this.moveWreck = moveWreck;
    this.wreck = findPlatform('wreck');
    this.wreckHeight = this.wreck.radius;
    this.hook = new HookMoment(scene, HOOK_SPOT, findPlatform('beyond'));
    this.prompt = new KeyPrompt(scene);
    this.cursor = new CursorDemo(scene);
    this.anyKey = false;
    scene.input.keyboard.on('keydown', () => (this.anyKey = true));
    this.begin();
  }

  // 맨 처음부터
  begin() {
    this.checkpoint = this.wreck;
    this.waking = 0; // 눈뜨기 시작하고 지난 시간(초). 다 일어나면 null
    this.learned = false; // 펜로즈로 첫 발판에 올라섰는지
    this.hook.reset();
  }

  // 다시 시작할 곳. 발판 왼쪽이라 오른쪽 다이빙까지 달릴 자리가 있다.
  get start() {
    const { start, end, radius } = this.checkpoint;
    return { angle: Linear(start, end, this.checkpoint === this.wreck ? 0.5 : 0.3), radius };
  }

  // 주인공이 다시 나타날 때. 바로 전에 begin을 불렀으면 눈뜨는 장면부터 시작한다.
  restart(player) {
    if (this.checkpoint === this.wreck) {
      this.sinking = 0;
      this.placeWreck(this.wreckHeight);
    }
    if (this.hook.state !== 'done') this.hook.reset();
    player.radius = player.peak = this.start.radius;
    this.anyKey = false;
    if (this.waking !== 0) return;
    const camera = this.scene.cameras.main;
    this.scene.tweens.killTweensOf(camera);
    camera.setZoom(WAKE_ZOOM).fadeIn(1300, 0, 0, 0);
    this.scene.tweens.add({ targets: camera, zoom: 1, duration: 2600, ease: 'Sine.easeInOut' });
  }

  get timeScale() {
    return this.hook.timeScale;
  }

  // 물리 스텝마다 주인공을 움직이기 전에 부른다. true면 연출이 주인공을 직접 옮겼다.
  step(dt, player) {
    this.wake(player);
    this.sink(dt);
    const carried = this.hook.step(dt, player);
    player.locked = this.waking !== null || this.hook.busy;

    const platform = player.grounded && player.standingOn;
    if (platform && platform !== this.checkpoint) {
      this.checkpoint = platform;
      this.learned = true;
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
    const radius = this.wreckHeight - SINK_SPEED * (t + t ** 3 / (3 * SINK_RAMP ** 2));
    this.placeWreck(radius > 270 ? radius : Infinity); // 삼켜지면 없는 발판이 된다
  }

  placeWreck(radius) {
    this.wreck.radius = radius;
    this.moveWreck(radius);
  }

  draw(dt, player, booster, zoom, project) {
    this.hook.draw(dt, player, zoom, project);
    const { alive } = player;
    this.cursor.draw(dt, alive && this.hook.prompting ? this.hook.aimPath : null, HOOK_COLOR);
    const teach = !this.learned && booster.preview && booster.closeness(player) > PROMPT_CLOSENESS;
    const beside = project(player.angleAround, player.centerRadius);
    this.prompt.draw(dt, teach ? { x: beside.x + 84 * zoom, y: beside.y - 8 } : null, PENROSE_COLOR);
  }
}
