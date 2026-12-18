// 중력건의 빔, 총구 빛, 잡은 곳의 소용돌이, 잡고 놓는 순간의 고리.
// 그림은 당기는 청록색뿐이라, 미는 주황색과 위로 억지로 당길 때의 빨간색은 같은 그림의 색만 바꿔 만든다.

const THICK = 1.7; // 빔과 총구 빛의 크기 배율
const FRAMES = 8;
const LOOP_TIME = 0.08; // 되풀이되는 그림의 한 장(초)
const BURST_TIME = 0.055; // 한 번 터지는 그림의 한 장(초)
const BEAM = { height: 12, middle: 5 };
const MUZZLE = { size: 24, anchor: [7, 12] };
const JAM_SHAKE = 3; // 위로 억지로 당길 때 빔이 떨리는 폭(px)

// 원본 색 → 밀 때의 색, 위로 억지로 당길 때의 색
const PALETTES = {
  push: {
    '125367': '6b3414', '176a83': '8a451a', '089fad': 'c4621f', '0ac9cc': 'f0892e',
    '34e9ed': 'ffa45c', '82f6f4': 'ffd09a', 'dcfdf5': 'fff3df',
  },
  jam: {
    '125367': '4a1014', '176a83': '6e161a', '089fad': 'a8221f', '0ac9cc': 'e0362e',
    '34e9ed': 'ff6a5c', '82f6f4': 'ffa89c', 'dcfdf5': 'ffe8e2',
  },
};

// style: 'pull' | 'push' | 'jam'
const keyOf = (name, style) => (style === 'pull' ? `gravity-${name}` : `gravity-${name}-${style}`);
const styleOf = (pull) => (pull ? 'pull' : 'push');

function recolor(scene, name, style) {
  const key = keyOf(name, style);
  if (scene.textures.exists(key)) return;
  const source = scene.textures.get(keyOf(name, 'pull')).getSourceImage();
  const canvas = document.createElement('canvas');
  canvas.width = source.width;
  canvas.height = source.height;
  const context = canvas.getContext('2d');
  context.drawImage(source, 0, 0);
  const pixels = context.getImageData(0, 0, canvas.width, canvas.height);
  const { data } = pixels;
  for (let i = 0; i < data.length; i += 4) {
    const from = ((data[i] << 16) | (data[i + 1] << 8) | data[i + 2]).toString(16).padStart(6, '0');
    const to = data[i + 3] && PALETTES[style][from];
    if (to) for (let c = 0; c < 3; c++) data[i + c] = parseInt(to.slice(c * 2, c * 2 + 2), 16);
  }
  context.putImageData(pixels, 0, 0);
  scene.textures.addSpriteSheet(key, canvas, { frameWidth: canvas.width / FRAMES, frameHeight: canvas.height });
}

export class GunFx {
  constructor(scene) {
    this.scene = scene;
    for (const name of ['beam', 'muzzle', 'field', 'lock', 'release']) {
      for (const style of Object.keys(PALETTES)) recolor(scene, name, style);
    }
    this.beam = scene.add.tileSprite(0, 0, 32, BEAM.height, keyOf('beam', 'pull'), 0);
    this.beam.setOrigin(0, (BEAM.middle + 0.5) / BEAM.height);
    this.muzzle = scene.add.sprite(0, 0, keyOf('muzzle', 'pull'), 0);
    this.muzzle.setOrigin(MUZZLE.anchor[0] / MUZZLE.size, MUZZLE.anchor[1] / MUZZLE.size);
    this.field = scene.add.sprite(0, 0, keyOf('field', 'pull'), 0);
    this.bursts = [];
    this.clock = 0;
  }

  reset() {
    for (const { sprite } of this.bursts) sprite.destroy();
    this.bursts = [];
  }

  // kind: 'lock'(잡는 순간) 또는 'release'(놓는 순간)
  // spot: 블랙홀 기준 위치 { angle, radius }를 돌려주는 함수. 발판이 움직이면 고리도 따라간다.
  burst(kind, spot, pull) {
    const sprite = this.scene.add.sprite(0, 0, keyOf(kind, styleOf(pull)), 0);
    this.bursts.push({ sprite, spot, time: 0 });
  }

  // link: 이어져 있으면 { from, to, pull, held, power, jam }, 아니면 null. 위치는 화면 기준이고 held = 빔이 발판에 닿았는지,
  // power = 출력(0~1). 약하면 빔이 가늘어지고 깜빡인다. jam = 위로 억지로 당기는 중이면 빨갛게 떨린다
  draw(dt, link, zoom, project) {
    this.clock += dt;
    for (const part of [this.beam, this.muzzle, this.field]) part.setVisible(link !== null);
    if (link) this.drawLink(link, zoom);

    this.bursts = this.bursts.filter((burst) => {
      burst.time += dt;
      const frame = Math.floor(burst.time / BURST_TIME);
      if (frame >= FRAMES) {
        burst.sprite.destroy();
        return false;
      }
      const { angle, radius } = burst.spot();
      const { x, y } = project(angle, radius);
      burst.sprite.setPosition(x, y).setScale(zoom * 1.5).setFrame(frame);
      return true;
    });
  }

  drawLink({ from, to, pull, held, power = 1, jam = false }, zoom) {
    const step = Math.floor(this.clock / LOOP_TIME) % FRAMES;
    const frame = pull ? step : FRAMES - 1 - step; // 밀 때는 거꾸로 흐른다
    const style = jam ? 'jam' : styleOf(pull);
    if (jam) {
      const shake = () => (Math.random() * 2 - 1) * JAM_SHAKE * zoom;
      from = { x: from.x + shake(), y: from.y + shake() };
      to = { x: to.x + shake(), y: to.y + shake() };
    }
    const aim = Math.atan2(to.y - from.y, to.x - from.x);
    const length = Math.hypot(to.x - from.x, to.y - from.y);
    const thick = zoom * THICK * (jam ? 0.9 : 0.5 + 0.5 * power); // 억지로 당길 때는 가늘어지지 않고 빨갛게 보인다
    this.beam.setAlpha(jam ? 0.35 + 0.65 * Math.random() : 1 - (1 - power) * Math.random() * 0.8);
    this.beam.setTexture(keyOf('beam', style), frame).setPosition(from.x, from.y).setRotation(aim).setScale(thick);
    this.beam.setSize(Math.max(1, length / thick), BEAM.height);
    this.muzzle.setTexture(keyOf('muzzle', style), frame).setPosition(from.x, from.y).setRotation(aim).setScale(thick);
    this.field.setTexture(keyOf('field', style), frame).setPosition(to.x, to.y).setScale(zoom * 1.5).setVisible(held);
  }
}
