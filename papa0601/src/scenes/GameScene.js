import * as Phaser from 'phaser';
import { JOIN_ENDS, JOIN_SEAM, choosePieces, loadAssets } from '../assets.js';
import { Ambience } from '../Ambience.js';
import { Captions } from '../Captions.js';
import { BackgroundDebris } from '../BackgroundDebris.js';
import { Chase } from '../chase/Chase.js';
import { Ending } from '../chase/Ending.js';
import { Exits } from '../chase/Exits.js';
import { Warning } from '../chase/Warning.js';
import { ReactionToggle } from '../ReactionToggle.js';
import { Title } from '../Title.js';
import { GravityWave } from '../gimmicks/GravityWave.js';
import { Cells } from '../gimmicks/Cells.js';
import { Chips } from '../gimmicks/Chips.js';
import { Junk } from '../gimmicks/Junk.js';
import { Lab } from '../gimmicks/Lab.js';
import { Orbits } from '../gimmicks/Orbit.js';
import { ORBIT_RISE } from '../gimmicks/tuning.js';
import { Shelters } from '../gimmicks/Shelter.js';
import { speedToReach } from '../gravity.js';
import { GravityGun } from '../gravitygun/GravityGun.js';
import { Opening } from '../opening/Opening.js';
import { Booster } from '../penrose/Booster.js';
import { BoostFx } from '../penrose/BoostFx.js';
import { Impact } from '../penrose/Impact.js';
import { playJump, playLand, playSwallow } from '../penrose/sound.js';
import { ERGO_WIDTH } from '../penrose/tuning.js';
import { STEP, hasPlatformBelow, jumpComesFirst } from '../physics.js';
import { PLAYER_SCALE, Player } from '../Player.js';
import { CELL_SPOTS, DEBRIS_SPOTS, GUN_SPOT, PLATFORMS, findPlatform } from '../rings.js';
import backdropShader from '../shaders/backdrop.frag?raw';
import blackHoleShader from '../shaders/blackhole.frag?raw';
import { viewAt } from '../view.js';

// 카메라: 주인공을 따라 세상이 블랙홀을 축으로 돈다. 높이에 따른 줌은 view.js에 있다.
const TURN_FOLLOW = 10; // 클수록 회전이 주인공에 바짝 붙는다
const ZOOM_FOLLOW = 4;
const REACH_FOLLOW = 14; // 부스트 궤적 끝이 보이게 물러나는 빠르기
const LOOK_DOWN_FOLLOW = 3; // 추격 경고 때 아래를 비추러 내려가는 빠르기
const LOOK_DOWN_MARGIN = 60; // 그때 블랙홀이 부풀어 오를 자리가 화면 아래 끝에서 떨어진 거리(px)
const LOOK_DOWN_TOP = 165; // 그때도 주인공은 화면 위에서 이만큼 아래에 있다(px). 안내 글에 가리지 않게
const CLOSE_ZOOM = 0.74; // 뛰어서 건너는 동안은 적어도 이만큼 다가간다. 잔해를 주우면 다시 물러나 다이빙할 곳을 보여 준다
const CLOSE_FOLLOW = 2.5;
const TOP_MARGIN = 70; // 크게 튀어 올라도 주인공 위로 남기는 화면 여백(px)

const LOUD_FALL = 700; // 이 빠르기로 내려앉으면 착지 소리가 가장 크다(px/s)

const WARM_LIGHT = 0xff9a4a; // 블랙홀이 비추는 빛
const COOL_LIGHT = 0xa9d4ff; // 주인공 둘레의 빛
const DANGER_TINT = 0xff7060; // 위험할 때 몸에 입히는 색
const BACK_TINT = 0x7d8bb5; // 파편 고리의 뒤쪽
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
    this.view = { x: this.scale.width / 2, y: 0, angle: 0, sway: 0, radius: 0, reach: 0, zoom: 1, lookDown: 0, close: 0 };
    this.holeOnScreen = new Phaser.Geom.Circle();
    this.hole = new Chase(this); // hole.size = 블랙홀 반지름. 이 원에 닿으면 낙사한다

    this.addShader('Backdrop', backdropShader);
    this.backgroundDebris = new BackgroundDebris(this);
    this.world = this.add.container(); // 원점 = 블랙홀 중심
    this.lab = new Lab(this, this.world);
    this.orbits = new Orbits(this, this.world);
    this.platformArt = PLATFORMS.filter((platform) => !platform.junk).map((platform) => this.createPlatform(platform));
    this.junk = new Junk(this, this.world, PLATFORMS.filter((platform) => platform.junk));
    this.cells = new Cells(this, this.world, CELL_SPOTS);
    this.booster = this.createBooster();
    this.impact = new Impact(this);
    this.addShader('BlackHole', blackHoleShader); // 발판보다 앞
    this.createDust();
    this.jet = this.add.particles(0, 0, 'glow', {
      emitting: false,
      lifespan: { min: 160, max: 300 },
      speed: { min: 10, max: 50 },
      scale: { start: 0.16, end: 0 },
      alpha: { start: 0.8, end: 0 },
      tint: COOL_LIGHT,
      blendMode: Phaser.BlendModes.ADD,
    });
    this.world.add(this.jet);

    this.playerGlow = this.add
      .image(0, 0, 'glow')
      .setTint(COOL_LIGHT)
      .setBlendMode(Phaser.BlendModes.ADD);
    this.front = this.add.container(); // world와 같은 좌표, 블랙홀보다 앞
    this.boostFx = new BoostFx(this, this.front, this.world);
    this.wave = new GravityWave(this, PLATFORMS.filter((platform) => platform.wave));
    this.shelters = new Shelters(this);
    this.chips = new Chips(this, PLATFORMS);
    this.warning = new Warning(this);
    this.captions = new Captions(this);
    this.player = new Player(this);
    this.children.bringToTop(this.booster.hud);
    this.opening = new Opening(this);
    this.gun = new GravityGun(this, PLATFORMS);
    new ReactionToggle(this); // 테스트용
    this.fork = findPlatform('blockJ'); // 출구로 갈라지는 발판
    this.exits = new Exits(this, this.fork);
    this.ending = new Ending(this);
    this.title = new Title(this);
    this.ambience = new Ambience(this);
    this.input.keyboard.addKey('R').on('down', () => !this.title.shown && this.beginAgain());
    this.input.keyboard.addKey('SPACE').on('down', () => this.ending.ready && this.backToFork());
    this.leftover = 0;
    this.clock = 0; // 별과 블랙홀이 움직이는 시간(초). 중력건을 얻는 장면에서 함께 느려진다
    this.restart();
  }

  update(time, delta) {
    if (!this.title.shown) this.leftover += Math.min(delta / 1000, 0.1);
    while (this.leftover >= STEP) {
      this.leftover -= STEP;
      this.simulate();
    }
    const { timeScale } = this.opening;
    this.clock += (delta / 1000) * timeScale;
    for (const emitter of [this.dust, this.jet, this.booster.sparks, this.booster.streaks]) emitter.timeScale = timeScale;
    this.placeWorld(delta / 1000);
    this.player.updatePose(this.impact.freeze > 0);
    this.boostFx.draw((delta / 1000) * timeScale, this.booster, this.player, this.player.shape(this.hole.size));
    this.ambience.draw(this.player.centerRadius - this.hole.size, this.hole.active, this.ending.done);
    const project = (angle, radius) => this.project(angle, radius);
    this.orbits.draw(this.player, this.view.zoom);
    this.junk.draw(this.clock, this.view.zoom);
    this.cells.draw(this.clock, this.view.zoom);
    this.lab.draw(this.clock, this.view.zoom);
    this.wave.draw(this.player, this.view, this.hole.size, project);
    this.shelters.draw(delta / 1000, this.player, this.view.zoom, project);
    this.chips.draw(this.player, this.view.zoom, project, this.gun);
    this.warning.draw(this.hole, this.player, this.view, project);
    this.captions.draw(delta / 1000);
    this.opening.draw(delta / 1000, this.player, this.booster, this.view.zoom, project);
    this.gun.draw(delta / 1000, this.player, this.view.zoom, project, this.mouse, this.booster.preview ? this.booster.power(this.player) : 0);
    this.exits.draw(this.clock, this.view.zoom, this.ending.done ? null : this.opening.checkpoint, project);
    this.ending.draw(delta / 1000);
  }

  simulate() {
    const { player, view, booster, impact, opening } = this;
    if (this.ending.done || impact.holds(STEP)) return;
    const dt = STEP * booster.timeScale * opening.timeScale;
    this.ending.step(STEP, player);
    if (player.alive) this.hole.step(dt, player, opening.checkpoint);
    const boosted = booster.step(dt, player);
    if (boosted) {
      impact.play(boosted, player.stretch);
      this.boostFx.play(boosted, player);
      this.flightApex = boosted.apex ?? 0;
      this.gun.release(player, true);
      if (boosted.kind === 'penrose') this.gun.charge(boosted.strength);
    }
    const carried = opening.step(dt, player);
    const { x, y } = this.mouse;
    this.gun.step(dt, player, this.unproject(x, y), opening.pickup.state === 'done' && player.alive);
    this.stepPlatforms(dt);
    if (player.alive && !carried) {
      this.shelters.before(player);
      player.step(dt, this.hole.size);
      if (player.jumpHold > 0 && player.controls.jumpHeld) this.puff();
      const snap = this.shelters.after(dt, player, this.hole.size);
      if (snap) {
        const boost = { kind: 'penrose', power: 0.4 + 0.6 * snap.power };
        impact.play(boost, player.stretch);
        this.boostFx.play(boost, player);
        this.flightApex = snap.apex;
      }
      this.cells.step(dt, player, this.gun);
      this.lab.step(player);
      if (player.centerRadius <= this.hole.size) this.swallow();
    }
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
    );
    view.reach += (reach - view.reach) * (1 - Math.exp(-REACH_FOLLOW * STEP));
    view.lookDown += (Number(this.hole.swelling) - view.lookDown) * (1 - Math.exp(-LOOK_DOWN_FOLLOW * STEP));
    const running = !player.launched && !player.flung && !booster.held && !this.hole.active && !opening.checkpoint.wide;
    view.close += (Number(running) - view.close) * (1 - Math.exp(-CLOSE_FOLLOW * STEP));
    if (player.alive) view.radius += (player.radius - view.radius) * (1 - Math.exp(-ZOOM_FOLLOW * STEP));
  }

  // 점프를 누르고 있는 동안 발밑에서 나오는 분사. 오래 누를수록 높이 뛴다는 것을 보여 준다.
  puff() {
    const { angleAround, radius } = this.player;
    this.jet.emitParticleAt(Math.sin(angleAround) * radius, -Math.cos(angleAround) * radius, 2);
  }

  stepPlatforms(dt) {
    const { player } = this;
    const landing = player.grounded && player.standingOn;
    if (landing && landing !== this.landedOn) {
      landing.landedOn();
      this.captions.arrive(landing);
      playLand(this, Math.min(1, this.fellAt / LOUD_FALL));
    } else if (!landing && this.landedOn && player.fallSpeed < 0 && !player.launched) playJump(this);
    this.fellAt = player.fallSpeed; // 내려앉으면 0이 되므로 바로 전 값을 기억한다
    this.landedOn = landing;
    this.wave.step(dt);
    this.orbits.step(dt);
    this.junk.step(dt, landing);
    this.shelters.sink(dt, player);
    for (const platform of PLATFORMS) {
      platform.step(dt, platform === landing);
      if (platform.radius < this.hole.size - 40) platform.vanish(); // 부풀어 오른 블랙홀에 삼켜진다
    }
    this.chips.step(dt, player, this.gun);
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
  placeWorld(dt) {
    const { view, player } = this;
    const far = viewAt(view.radius);
    const zoom = Phaser.Math.Linear(far.zoom, Math.max(far.zoom, CLOSE_ZOOM), view.close);
    const holeY = far.holeY + view.radius * (zoom - far.zoom); // 다가가도 주인공은 같은 높이에 있다
    const shown = this.scale.height - LOOK_DOWN_MARGIN + (this.hole.swellTo ?? 0) * zoom; // 부풀어 오를 자리가 보이는 높이
    const lowest = Math.max(shown, LOOK_DOWN_TOP + player.centerRadius * zoom);
    view.y = holeY - Math.max(0, holeY - lowest) * view.lookDown;
    view.x = this.scale.width / 2;
    view.zoom = Math.min(
      zoom,
      (view.y - TOP_MARGIN) / player.centerRadius,
      (view.y - TOP_MARGIN / 2) / view.reach,
    );
    this.title.frame(dt, view);

    for (const object of [this.world, this.dust, this.front]) {
      object.setPosition(view.x, view.y).setRotation(-view.angle - view.sway).setScale(view.zoom);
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
    const shape = player.shape(this.hole.size);
    player.setScale(size * shape.x, size * shape.y);
    const danger = this.booster.danger(player);
    const blink = danger > 0 && Math.sin(this.time.now * 0.038) > -0.2;
    player.setTint(blink ? DANGER_TINT : 0xffffff);
    const glowSize = (150 + 130 * danger) * view.zoom;
    this.playerGlow
      .setPosition(middle.x, middle.y)
      .setTint(danger > 0 ? DANGER_LIGHT : COOL_LIGHT)
      .setDisplaySize(glowSize, glowSize)
      .setAlpha(0.45 * player.alpha);
    this.booster.draw(player, view.zoom, (angle, radius) => this.project(angle, radius));
  }

  project(angle, radius) {
    const { view } = this;
    const lean = angle - view.angle - view.sway;
    const distance = radius * view.zoom;
    return { x: view.x + Math.sin(lean) * distance, y: view.y - Math.cos(lean) * distance, lean };
  }

  // 화면 위치를 블랙홀 기준 위치로 옮긴다. project의 반대
  unproject(x, y) {
    const { view } = this;
    const dx = x - view.x;
    const dy = view.y - y;
    return { angle: view.angle + view.sway + Math.atan2(dx, dy), radius: Math.hypot(dx, dy) / view.zoom };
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
    playSwallow(this);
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
    this.captions.begin();
    this.lab.begin();
    this.restart();
  }

  // 끝 화면에서 갈림길로 돌아가 다른 출구를 고른다.
  backToFork() {
    this.ending.resume();
    this.opening.checkpoint = this.fork;
    this.restart(0x000000);
  }

  // 마지막으로 밟은 발판에서 다시
  restart(fadeColor) {
    const { start } = this.opening;
    this.hole.restart(this.opening.checkpoint);
    this.landedOn = null; // 지난 스텝에 서 있던 발판
    this.fellAt = 0; // 지난 스텝에 떨어지던 빠르기(px/s)
    this.player.respawn(start.angle, start.radius);
    this.booster.reset();
    this.impact.reset();
    this.boostFx.reset();
    this.gun.reset();
    this.wave.reset();
    this.orbits.reset();
    this.junk.reset();
    this.cells.reset();
    this.chips.reset();
    this.shelters.reset();
    this.opening.restart(this.player);
    this.view.angle = start.angle;
    this.view.lookDown = 0;
    this.view.close = Number(!this.hole.active);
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
      setUniform('uRotation', view.angle + view.sway);
      setUniform('uFlare', this.boostFx.flare);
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
  // 합쳐져서 길이가 달라진 발판은 그림을 다시 잇는다.
  createPlatform(platform) {
    const { weight } = platform;
    const order = PLATFORMS.filter((other) => other.weight === weight).indexOf(platform);
    const holder = this.add.container();
    this.world.add(holder);
    let placed = [];
    let built = 0; // 지금 그림의 길이(px)
    const build = () => {
      built = platform.length;
      holder.removeAll(true);
      const { pieces, scale } = choosePieces(built, weight, order);
      let left = -built / 2;
      placed = pieces.map(({ sheet, frame, width, origin }) => {
        const image = this.add.image(0, 0, sheet, frame).setOrigin(origin.x, origin.y).setScale(scale);
        image.home = scale;
        holder.add(image);
        const offset = left + (width * scale) / 2; // 발판 가운데에서 조각 가운데까지(px)
        left += width * scale;
        return { image, offset };
      });
      if (weight === 'light') fit();
    };
    // 가벼운 조각의 양 끝 부품과, 합쳐진 곳마다의 이음매
    const fit = () => {
      const add = (sheet, frame, origin, offset) => {
        const image = this.add.image(0, 0, sheet, frame).setOrigin(origin.x, origin.y);
        holder.add(image);
        placed.push({ image, offset, seam: sheet === 'join-seam' });
      };
      add('join-ends', 0, JOIN_ENDS[0], -built / 2);
      add('join-ends', 1, JOIN_ENDS[1], built / 2);
      for (let i = 1; i < platform.mass; i++) add('join-seam', 0, JOIN_SEAM, (i / platform.mass - 0.5) * built);
    };
    return () => {
      const { angle, depth } = platform;
      const radius = platform.radius + ORBIT_RISE * depth;
      const near = 1 - 0.45 * depth; // 고리 뒤쪽의 파편은 작고 어둡다
      if (built !== platform.length) build();
      for (const { image, offset, seam } of placed) {
        if (seam) image.setFrame(Math.floor(this.clock * 4.5) % 2);
        image.setVisible(radius !== Infinity);
        if (!image.visible) continue;
        const middle = angle + (offset * near) / radius;
        image.setPosition(Math.sin(middle) * radius, -Math.cos(middle) * radius).setRotation(middle);
        if (platform.path) image.setScale(image.home * near).setAlpha(depth > 0 ? 0.75 - 0.3 * depth : 1).setTint(depth > 0 ? BACK_TINT : 0xffffff);
      }
    };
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
