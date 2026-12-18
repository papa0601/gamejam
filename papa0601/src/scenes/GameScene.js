import * as Phaser from 'phaser';
import { choosePieces, loadAssets } from '../assets.js';
import { BackgroundDebris } from '../BackgroundDebris.js';
import { Chase } from '../chase/Chase.js';
import { Ending } from '../chase/Ending.js';
import { ReactionToggle } from '../ReactionToggle.js';
import { GravityWave } from '../gimmicks/GravityWave.js';
import { PhotonRing } from '../gimmicks/PhotonRing.js';
import { speedToReach } from '../gravity.js';
import { GravityGun } from '../gravitygun/GravityGun.js';
import { Opening } from '../opening/Opening.js';
import { Booster } from '../penrose/Booster.js';
import { BoostFx } from '../penrose/BoostFx.js';
import { Impact } from '../penrose/Impact.js';
import { ERGO_WIDTH } from '../penrose/tuning.js';
import { STEP, hasPlatformBelow, jumpComesFirst } from '../physics.js';
import { PLAYER_SCALE, Player } from '../Player.js';
import { DEBRIS_SPOTS, GUN_SPOT, PLATFORMS, findPlatform } from '../rings.js';
import backdropShader from '../shaders/backdrop.frag?raw';
import blackHoleShader from '../shaders/blackhole.frag?raw';
import { viewAt } from '../view.js';

// 카메라: 주인공을 따라 세상이 블랙홀을 축으로 돈다. 높이에 따른 줌은 view.js에 있다.
const TURN_FOLLOW = 10; // 클수록 회전이 주인공에 바짝 붙는다
const ZOOM_FOLLOW = 4;
const REACH_FOLLOW = 14; // 부스트 궤적 끝이 보이게 물러나는 빠르기
const TOP_MARGIN = 70; // 크게 튀어 올라도 주인공 위로 남기는 화면 여백(px)

const WARM_LIGHT = 0xff9a4a; // 블랙홀이 비추는 빛
const COOL_LIGHT = 0xa9d4ff; // 주인공 둘레의 빛
const DANGER_TINT = 0xff7060; // 위험할 때 몸에 입히는 색
const DANGER_LIGHT = 0xff5040; // 삼켜지기 직전

export class GameScene extends Phaser.Scene {
  constructor() {
    super('GameScene');
  }

  preload() {
    loadAssets(this);
  }

  create() {
    this.createGlowTexture();
    this.view = { x: this.scale.width / 2, y: 0, angle: 0, radius: 0, reach: 0, zoom: 1 };
    this.holeOnScreen = new Phaser.Geom.Circle();
    this.hole = new Chase(this, findPlatform('blockD')); // hole.size = 블랙홀 반지름. 이 원에 닿으면 낙사한다

    this.addShader('Backdrop', backdropShader);
    this.backgroundDebris = new BackgroundDebris(this);
    this.world = this.add.container(); // 원점 = 블랙홀 중심
    this.platformArt = PLATFORMS.map((platform) => this.createPlatform(platform));
    this.booster = this.createBooster();
    this.impact = new Impact(this);
    this.addShader('BlackHole', blackHoleShader); // 발판보다 앞
    this.createDust();

    this.playerGlow = this.add
      .image(0, 0, 'glow')
      .setTint(COOL_LIGHT)
      .setBlendMode(Phaser.BlendModes.ADD);
    this.front = this.add.container(); // world와 같은 좌표, 블랙홀보다 앞
    this.boostFx = new BoostFx(this, this.front);
    this.wave = new GravityWave(this, ['waveA', 'waveB'].map(findPlatform));
    this.player = new Player(this);
    this.ring = new PhotonRing(this, this.booster, findPlatform('blockB'));
    this.children.bringToTop(this.booster.hud);
    this.opening = new Opening(this);
    this.waveStarts = ['blockC', 'waveA', 'waveB'].map(findPlatform); // 여기서 다시 시작하는 동안 물결이 보인다
    this.ringStart = findPlatform('blockA'); // 여기서 다시 시작하는 동안 광자 고리가 켜져 있다
    this.gun = new GravityGun(this, PLATFORMS);
    new ReactionToggle(this); // 테스트용
    this.exitGlow = this.createExitGlow();
    this.ending = new Ending(this, findPlatform('exit'));
    this.input.keyboard.addKey('R').on('down', () => this.beginAgain());
    this.leftover = 0;
    this.clock = 0; // 별과 블랙홀이 움직이는 시간(초). 중력건을 얻는 장면에서 함께 느려진다
    this.restart();
  }

  update(time, delta) {
    this.leftover += Math.min(delta / 1000, 0.1);
    while (this.leftover >= STEP) {
      this.leftover -= STEP;
      this.simulate();
    }
    const { timeScale } = this.opening;
    this.clock += (delta / 1000) * timeScale;
    for (const emitter of [this.dust, this.booster.sparks, this.booster.streaks]) emitter.timeScale = timeScale;
    this.placeWorld();
    this.wave.draw(this.view, this.hole.size, this.waveStarts.includes(this.opening.checkpoint));
    this.ring.draw(delta / 1000, this.view, (angle, radius) => this.project(angle, radius));
    this.player.updatePose(this.impact.freeze > 0);
    this.boostFx.draw((delta / 1000) * timeScale, this.booster, this.player);
    const project = (angle, radius) => this.project(angle, radius);
    this.opening.draw(delta / 1000, this.player, this.booster, this.view.zoom, project);
    this.gun.draw(delta / 1000, this.player, this.view.zoom, project, this.mouse, this.booster.preview ? this.booster.power(this.player) : 0);
    this.ending.draw(delta / 1000);
  }

  simulate() {
    const { player, view, booster, impact, opening } = this;
    if (this.ending.done || impact.holds(STEP)) return;
    const dt = STEP * booster.timeScale * opening.timeScale;
    this.ending.step(STEP, player);
    if (player.alive) this.hole.step(dt, player);
    const boosted = booster.step(dt, player);
    if (boosted) {
      impact.play(boosted, player.stretch);
      this.boostFx.play(boosted, player);
      this.flightApex = boosted.apex ?? 0;
      this.gun.release(player, true);
      if (boosted.kind === 'penrose') this.gun.charge(boosted.strength);
    }
    const carried = opening.step(dt, player);
    this.ring.on = opening.checkpoint === this.ringStart;
    booster.enable('ring', this.ring.on);
    const riding = player.alive && this.ring.step(dt, player);
    const { x, y } = this.mouse;
    this.gun.step(dt, player, this.unproject(x, y), opening.pickup.state === 'done' && player.alive && !riding);
    this.stepPlatforms(dt);
    if (player.alive && !carried && !riding) {
      const before = player.radius;
      player.step(dt, this.hole.size);
      this.ring.afterMove(player, before);
      if (player.centerRadius <= this.hole.size) this.swallow();
    }
    this.unwind();
    view.angle += (player.angleAround - view.angle) * (1 - Math.exp(-TURN_FOLLOW * STEP));
    booster.afterMove(player);
    if (player.fallSpeed >= 0) this.flightApex = 0;
    // 잔해를 들고 떨어지는 동안에는 뛰어내린 높이까지 계속 보여 준다. 궤적이 그려질 자리다.
    const diveTop = booster.held && !player.grounded ? player.peak : 0;
    const reach = Math.max(
      player.centerRadius,
      this.flightApex,
      diveTop,
      booster.preview?.apex ?? 0,
      opening.pickup.viewReach,
      this.ring.viewReach,
    );
    view.reach += (reach - view.reach) * (1 - Math.exp(-REACH_FOLLOW * STEP));
    if (player.alive) view.radius += (player.radius - view.radius) * (1 - Math.exp(-ZOOM_FOLLOW * STEP));
  }

  // 광자 고리를 몇 바퀴 돌고 내려앉아도, 각도는 밟은 발판에 맞춘다.
  unwind() {
    const { player, view } = this;
    if (!player.grounded) return;
    const extra = Math.round((player.angleAround - player.standingOn.angle) / (Math.PI * 2)) * Math.PI * 2;
    player.angleAround -= extra;
    view.angle -= extra;
  }

  stepPlatforms(dt) {
    const { player } = this;
    const landing = player.grounded && player.standingOn;
    if (landing && landing !== this.landedOn) landing.landedOn();
    this.landedOn = landing;
    this.wave.step(dt);
    for (const platform of PLATFORMS) {
      platform.step(dt, platform === landing);
      if (platform.radius < this.hole.size - 40) platform.vanish(); // 부풀어 오른 블랙홀에 삼켜진다
    }
  }

  createBooster() {
    return new Booster(this, this.world, {
      hole: this.hole,
      spots: DEBRIS_SPOTS,
      speedToReach: (from, to) => speedToReach(this.hole.size, from, to),
      inShaft: (player) => player.fallSpeed > 0 && !player.grounded && !hasPlatformBelow(player),
      blocked: (player) => player.locked || jumpComesFirst(player, this.hole.size),
      predict: (speed, scaleAt, steps) =>
        this.player.predictLaunch(
          speed,
          (step) => STEP * scaleAt(step),
          this.hole.size,
          this.opening.pickup.foresee(),
          steps,
        ),
    });
  }

  // 블랙홀 기준 위치를 화면 위치로 옮긴다.
  placeWorld() {
    const { view, player } = this;
    const { zoom, holeY } = viewAt(view.radius);
    view.y = holeY;
    view.zoom = Math.min(
      zoom,
      (view.y - TOP_MARGIN) / player.centerRadius,
      (view.y - TOP_MARGIN / 2) / view.reach,
    );

    for (const object of [this.world, this.dust, this.front]) {
      object.setPosition(view.x, view.y).setRotation(-view.angle).setScale(view.zoom);
    }
    const items = [...DEBRIS_SPOTS, GUN_SPOT].map(({ angle, radius }) => this.project(angle, radius));
    this.backgroundDebris.draw(this.clock, view, items);
    for (const place of this.platformArt) place();
    this.holeOnScreen.setTo(view.x, view.y, this.hole.size * view.zoom);

    const lying = 12 * Math.abs(Math.sin(player.tilt)); // 누우면 몸 두께만큼 띄운다
    const feet = this.project(player.angleAround, player.radius + lying);
    const middle = this.project(player.angleAround, player.centerRadius);
    const size = view.zoom * PLAYER_SCALE;
    player.setPosition(feet.x, feet.y).setRotation(feet.lean + player.tilt);
    player.setScale(size * player.stretch.x, size * player.stretch.y);
    const danger = this.booster.danger(player);
    const blink = danger > 0 && Math.sin(this.time.now * 0.038) > -0.2;
    player.setTint(blink ? DANGER_TINT : 0xffffff);
    const glowSize = (150 + 130 * danger) * view.zoom;
    this.playerGlow
      .setPosition(middle.x, middle.y)
      .setTint(danger > 0 ? DANGER_LIGHT : COOL_LIGHT)
      .setDisplaySize(glowSize, glowSize)
      .setAlpha(0.45 * player.alpha);
    this.placeExitGlow();
    this.booster.draw(player, view.zoom, (angle, radius) => this.project(angle, radius));
  }

  project(angle, radius) {
    const { view } = this;
    const lean = angle - view.angle;
    const distance = radius * view.zoom;
    return { x: view.x + Math.sin(lean) * distance, y: view.y - Math.cos(lean) * distance, lean };
  }

  // 화면 위치를 블랙홀 기준 위치로 옮긴다. project의 반대
  unproject(x, y) {
    const { view } = this;
    const dx = x - view.x;
    const dy = view.y - y;
    return { angle: view.angle + Math.atan2(dx, dy), radius: Math.hypot(dx, dy) / view.zoom };
  }

  get mouse() {
    const { activePointer } = this.input;
    return this.cameras.main.getWorldPoint(activePointer.x, activePointer.y);
  }

  // 낙사: 중심 쪽으로 길게 늘어나며 빨려 들어간다.
  swallow() {
    const { player } = this;
    player.alive = false;
    this.ending.deaths += 1;
    this.booster.drop();
    this.tweens.killTweensOf(player.stretch);
    this.tweens.add({ targets: player.stretch, x: 0.1, y: 2.2, duration: 420, ease: 'Quad.easeIn' });
    this.tweens.add({
      targets: player,
      radius: this.hole.size * 0.5,
      alpha: 0,
      duration: 420,
      ease: 'Quad.easeIn',
      onComplete: () => this.restart(0x000000),
    });
  }

  // 눈뜨는 장면부터 다시
  beginAgain() {
    this.tweens.killTweensOf([this.player, this.player.stretch]);
    this.opening.begin();
    this.hole.calm();
    this.ending.begin();
    this.restart();
  }

  // 마지막으로 밟은 발판에서 다시
  restart(fadeColor) {
    const { start } = this.opening;
    this.hole.restart(this.opening.checkpoint);
    this.landedOn = null; // 지난 스텝에 서 있던 발판
    this.player.respawn(start.angle, start.radius);
    this.booster.reset();
    this.impact.reset();
    this.boostFx.reset();
    this.gun.reset();
    this.ring.reset();
    this.wave.reset();
    this.opening.restart(this.player);
    this.view.angle = start.angle;
    this.view.radius = this.player.radius;
    this.view.reach = this.player.radius;
    this.flightApex = 0; // 펜로즈로 솟는 동안 도착할 정점
    if (fadeColor === undefined) return;
    const { red, green, blue } = Phaser.Display.Color.IntegerToColor(fadeColor);
    this.cameras.main.fadeIn(350, red, green, blue);
  }

  addShader(name, fragmentSource, initialUniforms = {}) {
    const { width, height } = this.scale;
    const { view } = this;
    const setupUniforms = (setUniform) => {
      setUniform('uTime', this.clock);
      setUniform('uResolution', [width, height]);
      setUniform('uCenter', [view.x, view.y]);
      setUniform('uRadius', this.hole.size);
      setUniform('uErgoRadius', this.hole.size + ERGO_WIDTH);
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
      const radius = this.hole.size + Phaser.Math.Between(140, 690);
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

  // 조각 그림을 호를 따라 이어 붙인다. 돌려주는 함수를 부르면 발판의 지금 위치로 그림을 옮긴다.
  createPlatform(platform) {
    const { weight } = platform;
    const order = PLATFORMS.filter((other) => other.weight === weight).indexOf(platform);
    const { pieces, scale } = choosePieces(platform.length, weight, order);
    let left = -platform.length / 2;
    const placed = pieces.map(({ sheet, frame, width, origin }) => {
      const image = this.add.image(0, 0, sheet, frame).setOrigin(origin.x, origin.y).setScale(scale);
      this.world.add(image);
      const offset = left + (width * scale) / 2; // 발판 가운데에서 조각 가운데까지(px)
      left += width * scale;
      return { image, offset };
    });
    return () => {
      const { angle, radius } = platform;
      for (const { image, offset } of placed) {
        image.setVisible(radius !== Infinity);
        if (!image.visible) continue;
        const middle = angle + offset / radius;
        image.setPosition(Math.sin(middle) * radius, -Math.cos(middle) * radius).setRotation(middle);
      }
    };
  }

  // 출구 발판 위로 솟은 빛기둥(임시 그림)
  createExitGlow() {
    return [1, 0.45].map((width) =>
      this.add.image(0, 0, 'glow').setTint(width === 1 ? COOL_LIGHT : 0xffffff).setBlendMode(Phaser.BlendModes.ADD),
    );
  }

  placeExitGlow() {
    const exit = findPlatform('exit');
    const { zoom } = this.view;
    const { x, y, lean } = this.project(exit.angle, exit.radius + 120);
    const pulse = 1 + 0.06 * Math.sin(this.clock * 3);
    this.exitGlow.forEach((glow, i) => {
      glow.setVisible(exit.radius !== Infinity).setPosition(x, y).setRotation(lean);
      glow.setDisplaySize((i === 0 ? 260 : 90) * zoom * pulse, (i === 0 ? 620 : 480) * zoom).setAlpha(i === 0 ? 0.6 : 0.8);
    });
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
