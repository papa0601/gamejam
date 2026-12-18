import * as Phaser from 'phaser';

// 배경에 떠다니는 시설 조각. 별보다 앞, 발판보다 뒤에 있고 게임에는 영향을 주지 않는다.
// 멀리 있는 것일수록 작고 어둡고 느리게 지나간다.

const PIECE_COUNT = 20; // 큰 조각 수. 블랙홀 둘레 한 바퀴에 흩어져 있어서 한 화면에는 두세 개가 보인다
const CRUMB_COUNT = 54; // 부스러기 수
const HEIGHT = [500, 1550]; // 떠 있는 높이의 범위(블랙홀 중심에서, px)
const PARALLAX = [0.66, 0.84]; // 발판에 견준 도는 빠르기 [먼 것, 가까운 것]. 별은 0.6
const PIECE_SIZE = [0.55, 1]; // 그림 배율 [먼 것, 가까운 것]
const CRUMB_SIZE = [0.5, 0.9];
const SHADE = [0x525c78, 0x8a92aa]; // 덧입히는 어두운 색 [먼 것, 가까운 것]. 밝을수록 눈에 띈다
const EFFECT_ALPHA = 0.6; // 불꽃과 스파크의 진하기
const CLEAR_RANGE = [50, 120]; // 집을 수 있는 물건에서 이 거리(px)에 걸쳐 흐려진다. 가까울수록 안 보인다
const DRIFT = [0.3, 1]; // 스스로 흘러가는 빠르기(도/s)
const SPIN = [1.5, 6]; // 제자리에서 도는 빠르기(도/s)

const RAD = Math.PI / 180;
const { Linear, Angle, Distance, Clamp } = Phaser.Math;

const PIECE_FRAMES = 12;
const CRUMB_FRAMES = 12;
const EFFECT_FRAMES = 8;

// 조각(background_debris 시트의 번호)에 붙는 효과. x, y = 조각 그림 가운데에서 붙는 자리까지(px)
const EFFECTS = {
  0: { texture: 'flame-small', x: 16, y: -21, origin: [0.5, 14 / 16], rotation: 0, frameTime: 0.11 }, // 회로 기판
  2: { texture: 'electric-spark', x: 27, y: -11, origin: [0.5, 0.5], rotation: 0, frameTime: 0.075 }, // 전선 다발
  4: { texture: 'flame-jet', x: 21, y: -17, origin: [1 / 24, 0.5], rotation: -Math.PI / 2, frameTime: 0.085 }, // 굽은 배관
};

export class BackgroundDebris {
  constructor(scene) {
    this.scene = scene;
    this.random = new Phaser.Math.RandomDataGenerator(['debris']); // 늘 같은 배치
    this.layer = scene.add.container();

    const crumbs = Array.from({ length: CRUMB_COUNT }, (_, i) => {
      const glass = i % 6 === 5;
      const texture = glass ? `background-glass-${1 + (Math.floor(i / 6) % 3)}` : 'micro-debris';
      return this.scatter(i, CRUMB_COUNT, CRUMB_SIZE, texture, glass ? undefined : i % CRUMB_FRAMES);
    });
    const order = this.random.shuffle(Array.from({ length: PIECE_COUNT }, (_, i) => i % PIECE_FRAMES));
    const pieces = order.map((frame, i) =>
      this.scatter(i, PIECE_COUNT, PIECE_SIZE, 'background-debris', frame, EFFECTS[frame]),
    );
    this.floating = [...crumbs, ...pieces].sort((a, b) => a.near - b.near);
    this.layer.add(this.floating.map(({ body }) => body));
  }

  // 한 바퀴를 count 칸으로 나눠 index번째 칸 어딘가에 하나를 띄운다.
  scatter(index, count, size, texture, frame, effect) {
    const { scene, random } = this;
    const near = random.frac(); // 0(먼 것)~1(가까운 것)
    const image = scene.add.image(0, 0, texture, frame).setTint(shade(near));
    const body = scene.add.container(0, 0, image);
    let glow = null;
    if (effect) {
      glow = scene.add
        .image(effect.x, effect.y, effect.texture, 0)
        .setOrigin(...effect.origin)
        .setRotation(effect.rotation)
        .setAlpha(EFFECT_ALPHA * Linear(0.6, 1, near));
      body.add(glow);
    }
    return {
      body,
      glow,
      effect,
      near,
      angle: ((index + random.realInRange(0.1, 0.9)) / count) * Math.PI * 2,
      radius: random.realInRange(...HEIGHT),
      parallax: Linear(...PARALLAX, near),
      size: Linear(...size, near),
      drift: random.realInRange(...DRIFT) * random.sign() * RAD,
      spin: random.realInRange(...SPIN) * random.sign() * RAD,
      lean: random.realInRange(0, Math.PI * 2),
    };
  }

  // time = 게임 시간(초), view = GameScene의 카메라 상태, items = 집을 수 있는 물건들의 화면 위치
  draw(time, view, items) {
    for (const { body, glow, effect, angle, radius, parallax, size, drift, spin, lean } of this.floating) {
      const at = Angle.Wrap(angle + drift * time - view.angle * parallax);
      body.setVisible(Math.abs(at) < Math.PI / 2);
      if (!body.visible) continue;
      const distance = radius * view.zoom;
      body
        .setPosition(view.x + Math.sin(at) * distance, view.y - Math.cos(at) * distance)
        .setRotation(at + lean + spin * time)
        .setScale(size * view.zoom);
      const gap = Math.min(...items.map((item) => Distance.BetweenPoints(item, body))) / view.zoom;
      body.setAlpha(Clamp((gap - CLEAR_RANGE[0]) / (CLEAR_RANGE[1] - CLEAR_RANGE[0]), 0, 1));
      glow?.setFrame(Math.floor(time / effect.frameTime) % EFFECT_FRAMES);
    }
  }
}

function shade(near) {
  const [far, close] = SHADE.map((color) => Phaser.Display.Color.IntegerToColor(color));
  const { r, g, b } = Phaser.Display.Color.Interpolate.ColorWithColor(far, close, 1, near);
  return Phaser.Display.Color.GetColor(r, g, b);
}
