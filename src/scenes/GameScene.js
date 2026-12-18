import * as Phaser from 'phaser';
import { Booster, ERGO_RADIUS } from '../Booster.js';
import { STEP } from '../physics.js';
import { PLAYER_COLOR, Player } from '../Player.js';
import { DEBRIS_SPOTS, ESCAPE_RADIUS, PLATFORMS, RINGS } from '../rings.js';
import { playHit, playPop } from '../sound.js';
import backdropShader from '../shaders/backdrop.frag?raw';
import blackHoleShader from '../shaders/blackhole.frag?raw';

const HOLE_SIZE = 310; // 블랙홀 반지름(px). 이 원에 닿으면 낙사한다.
const START = { angle: 0, radius: RINGS[0].radius };

// 카메라: 주인공을 따라 세상이 블랙홀을 축으로 돈다.
// 바깥 고리로 갈수록 줌아웃해서 블랙홀이 늘 화면 아래에 남는다.
const INNER_VIEW = { radius: RINGS[0].radius, zoom: 1, holeY: 690 };
const OUTER_VIEW = { radius: RINGS.at(-1).radius, zoom: 0.76, holeY: 715 };
const TURN_FOLLOW = 10; // 클수록 회전이 주인공에 바짝 붙는다
const ZOOM_FOLLOW = 4;
const REACH_FOLLOW = 14; // 부스트 궤적 끝이 보이게 물러나는 빠르기
const TOP_MARGIN = 70; // 크게 튀어 올라도 주인공 위로 남기는 화면 여백(px)
const HIT_STOP = [0.08, 0.12]; // 펜로즈 부스트 순간 잠깐 멈추는 시간(초): 약할 때, 셀 때
const HIT_STOP_POWER = 0.35; // 이보다 약하게 튀면 멈추지 않는다

const PLATFORM_THICKNESS = 14;
const SOLID_COLOR = 0x161a2e;
const WARM_LIGHT = 0xff9a4a; // 블랙홀이 비추는 빛
const COOL_LIGHT = 0xa9d4ff; // 탈출구가 비추는 빛
const DANGER_LIGHT = 0xff5040; // 삼켜지기 직전

export class GameScene extends Phaser.Scene {
  constructor() {
    super('GameScene');
  }

  create() {
    this.createGlowTexture();
    this.view = { x: this.scale.width / 2, y: 0, angle: 0, radius: 0, reach: 0, zoom: 1 };
    this.holeOnScreen = new Phaser.Geom.Circle();

    this.addShader('Backdrop', backdropShader, { uEscapeRadius: ESCAPE_RADIUS });
    this.world = this.add.container(); // 원점 = 블랙홀 중심
    PLATFORMS.forEach((platform) => this.createPlatform(platform));
    this.booster = new Booster(this, this.world, HOLE_SIZE, DEBRIS_SPOTS);
    this.addShader('BlackHole', blackHoleShader, { uErgoRadius: ERGO_RADIUS }); // 발판보다 앞
    this.createDust();

    this.playerGlow = this.add
      .image(0, 0, 'glow')
      .setTint(COOL_LIGHT)
      .setBlendMode(Phaser.BlendModes.ADD);
    this.player = new Player(this);
    this.children.bringToTop(this.booster.hud);
    this.leftover = 0;
    this.freeze = 0;
    this.restart();
  }

  update(time, delta) {
    this.leftover += Math.min(delta / 1000, 0.1);
    while (this.leftover >= STEP) {
      this.leftover -= STEP;
      this.simulate();
    }
    this.placeWorld();
  }

  simulate() {
    const { player, view, booster } = this;
    if (this.freeze > 0) {
      this.freeze -= STEP;
      return;
    }
    const dt = STEP * booster.timeScale;
    const boosted = booster.step(dt, player);
    if (boosted) this.pop(boosted);
    if (player.alive) {
      player.step(dt, HOLE_SIZE);
      if (player.centerRadius <= HOLE_SIZE) this.swallow();
      else if (player.centerRadius >= ESCAPE_RADIUS) this.restart(0xdcecff); // 탈출 성공. 다음 구역이 생기기 전까지는 처음으로.
    }
    view.angle += (player.angleAround - view.angle) * (1 - Math.exp(-TURN_FOLLOW * STEP));
    booster.updateTimeScale(player);
    booster.updatePreview(player);
    if (player.fallSpeed >= 0) this.flightApex = 0;
    // 잔해를 들고 떨어지는 동안에는 뛰어내린 높이까지 계속 보여 준다. 궤적이 그려질 자리다.
    const diveTop = booster.held && !player.grounded ? player.peak : 0;
    const reach = Math.max(player.centerRadius, this.flightApex, diveTop, booster.preview?.apex ?? 0);
    view.reach += (reach - view.reach) * (1 - Math.exp(-REACH_FOLLOW * STEP));
    if (player.alive) view.radius += (player.radius - view.radius) * (1 - Math.exp(-ZOOM_FOLLOW * STEP));
  }

  // 퐁: 튀어 오르는 순간의 손맛. 세게 튈수록 강하다.
  pop({ kind, power, apex = 0 }) {
    const camera = this.cameras.main;
    const { stretch } = this.player;
    const hold = kind === 'penrose' && power >= HIT_STOP_POWER ? Phaser.Math.Linear(...HIT_STOP, power) : 0;
    this.freeze = hold;
    this.flightApex = apex;

    stretch.x = 1 + 0.5 * power; // 납작하게 눌렸다가
    stretch.y = 1 - 0.45 * power;
    this.tweens.add({ targets: stretch, x: 1, y: 1, delay: hold * 1000, duration: 520, ease: 'Elastic.easeOut' });
    if (kind === 'penrose') {
      playHit(this);
      // 멈췄다가 풀리는 순간에 흔들림과 소리가 터진다.
      this.time.delayedCall(hold * 1000, () => {
        camera.shake(120 + 180 * power, 0.003 + 0.011 * power);
        playPop(this, power);
      });
    }
    if (hold === 0) return;

    // 멈춘 동안 살짝 당겨 보고, 풀리면서 물러난다.
    this.tweens.killTweensOf(camera);
    this.tweens.chain({
      targets: camera,
      tweens: [
        { zoom: 1 + 0.09 * power, duration: hold * 1000, ease: 'Quad.easeOut' },
        { zoom: 1, duration: 320, ease: 'Cubic.easeOut' },
      ],
    });
  }

  // 블랙홀 기준 위치를 화면 위치로 옮긴다.
  placeWorld() {
    const { view, player } = this;
    const out = Phaser.Math.Clamp(
      (view.radius - INNER_VIEW.radius) / (OUTER_VIEW.radius - INNER_VIEW.radius),
      0,
      1,
    );
    view.y = Phaser.Math.Linear(INNER_VIEW.holeY, OUTER_VIEW.holeY, out);
    view.zoom = Math.min(
      Phaser.Math.Linear(INNER_VIEW.zoom, OUTER_VIEW.zoom, out),
      (view.y - TOP_MARGIN) / player.centerRadius,
      (view.y - TOP_MARGIN / 2) / view.reach,
    );

    for (const object of [this.world, this.dust]) {
      object.setPosition(view.x, view.y).setRotation(-view.angle).setScale(view.zoom);
    }
    this.holeOnScreen.setTo(view.x, view.y, HOLE_SIZE * view.zoom);

    const spot = this.project(player.angleAround, player.centerRadius);
    player.setPosition(spot.x, spot.y).setRotation(spot.lean);
    player.setScale(view.zoom * player.stretch.x, view.zoom * player.stretch.y);
    const danger = this.booster.danger(player);
    const blink = danger > 0 && Math.sin(this.time.now * 0.038) > -0.2;
    player.setFillStyle(blink ? DANGER_LIGHT : PLAYER_COLOR);
    const glowSize = (150 + 130 * danger) * view.zoom;
    this.playerGlow
      .setPosition(player.x, player.y)
      .setTint(danger > 0 ? DANGER_LIGHT : COOL_LIGHT)
      .setDisplaySize(glowSize, glowSize)
      .setAlpha(0.45 * player.alpha);
    this.booster.draw(player, view.zoom, (angle, radius) => this.project(angle, radius));
  }

  project(angle, radius) {
    const { view } = this;
    const lean = angle - view.angle;
    const distance = radius * view.zoom;
    return { x: view.x + Math.sin(lean) * distance, y: view.y - Math.cos(lean) * distance, lean };
  }

  // 낙사: 중심 쪽으로 길게 늘어나며 빨려 들어간다.
  swallow() {
    const { player } = this;
    player.alive = false;
    this.booster.drop();
    this.tweens.killTweensOf(player.stretch);
    this.tweens.add({ targets: player.stretch, x: 0.1, y: 2.2, duration: 420, ease: 'Quad.easeIn' });
    this.tweens.add({
      targets: player,
      radius: HOLE_SIZE * 0.5,
      alpha: 0,
      duration: 420,
      ease: 'Quad.easeIn',
      onComplete: () => this.restart(0x000000),
    });
  }

  restart(fadeColor) {
    this.player.respawn(START.angle, START.radius);
    this.booster.reset();
    this.tweens.killTweensOf(this.cameras.main);
    this.cameras.main.setZoom(1);
    this.view.angle = START.angle;
    this.view.radius = START.radius;
    this.view.reach = START.radius;
    this.flightApex = 0; // 펜로즈로 솟는 동안 도착할 정점
    if (fadeColor === undefined) return;
    const { red, green, blue } = Phaser.Display.Color.IntegerToColor(fadeColor);
    this.cameras.main.fadeIn(350, red, green, blue);
  }

  addShader(name, fragmentSource, initialUniforms = {}) {
    const { width, height } = this.scale;
    const { view } = this;
    const setupUniforms = (setUniform) => {
      setUniform('uTime', this.time.now / 1000);
      setUniform('uResolution', [width, height]);
      setUniform('uCenter', [view.x, view.y]);
      setUniform('uRadius', HOLE_SIZE);
      setUniform('uZoom', view.zoom);
      setUniform('uRotation', view.angle);
      setUniform('uCharge', this.booster.held ? 0.4 + 1.6 * this.booster.heat(this.player) : 0);
      setUniform('uDanger', this.booster.danger(this.player));
    };
    return this.add.shader(
      { name, fragmentSource, initialUniforms, setupUniforms },
      width / 2,
      height / 2,
      width,
      height,
    );
  }

  // 블랙홀로 빨려 들어가는 빛 먼지. 표면에 닿으면 사라진다.
  createDust() {
    const getRandomPoint = (point) => {
      const angle = Math.random() * Math.PI * 2;
      const radius = Phaser.Math.Between(450, 1000);
      return point.setTo(Math.sin(angle) * radius, -Math.cos(angle) * radius);
    };
    this.dust = this.add.particles(0, 0, 'glow', {
      emitZone: { type: 'random', source: { getRandomPoint } },
      moveToX: 0,
      moveToY: 0,
      lifespan: { min: 5000, max: 9000 },
      frequency: 45,
      advance: 6000,
      scale: { min: 0.03, max: 0.08 },
      alpha: { values: [0, 0.7, 0.9] },
      tint: [WARM_LIGHT, 0xffd9a8, COOL_LIGHT],
      blendMode: Phaser.BlendModes.ADD,
      deathZone: { type: 'onEnter', source: this.holeOnScreen },
    });
  }

  createPlatform({ radius, start, end }) {
    const bottom = radius - PLATFORM_THICKNESS;
    // 블랙홀에 가까울수록 아랫면이 더 강하게 달궈진다.
    const heat = Phaser.Math.Clamp(1.1 - (radius - HOLE_SIZE) / 400, 0.15, 1);

    const glow = this.add.graphics().setBlendMode(Phaser.BlendModes.ADD);
    for (let i = 0; i < 10; i++) {
      const inset = (i * 3) / radius; // 아래로 갈수록 좁혀 끝이 각지지 않게 한다
      const alpha = heat * 0.4 * (1 - i / 10) ** 2;
      this.fillBand(glow, bottom - 3 * (i + 1), bottom - 3 * i, start + inset, end - inset, WARM_LIGHT, alpha);
    }

    const solid = this.add.graphics();
    this.fillBand(solid, bottom, radius, start, end, SOLID_COLOR, 1);
    this.fillBand(solid, radius - 2, radius, start, end, COOL_LIGHT, 0.85);
    this.fillBand(solid, bottom, bottom + 2, start, end, WARM_LIGHT, heat);
    this.world.add([glow, solid]);
  }

  // 블랙홀을 감싼 호 모양의 띠
  fillBand(graphics, inner, outer, start, end, color, alpha) {
    const pieces = Math.ceil((end - start) / 0.04);
    const at = (angle, radius) => [Math.sin(angle) * radius, -Math.cos(angle) * radius];
    graphics.fillStyle(color, alpha);
    for (let i = 0; i < pieces; i++) {
      const from = start + ((end - start) * i) / pieces;
      const to = start + ((end - start) * (i + 1)) / pieces;
      graphics.fillTriangle(...at(from, inner), ...at(from, outer), ...at(to, outer));
      graphics.fillTriangle(...at(from, inner), ...at(to, outer), ...at(to, inner));
    }
  }

  createGlowTexture() {
    const texture = this.textures.createCanvas('glow', 128, 128);
    const gradient = texture.context.createRadialGradient(64, 64, 0, 64, 64, 64);
    gradient.addColorStop(0, 'rgba(255,255,255,1)');
    gradient.addColorStop(0.3, 'rgba(255,255,255,0.35)');
    gradient.addColorStop(1, 'rgba(255,255,255,0)');
    texture.context.fillStyle = gradient;
    texture.context.fillRect(0, 0, 128, 128);
    texture.refresh();
  }
}
