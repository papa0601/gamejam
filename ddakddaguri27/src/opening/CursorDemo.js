import * as Phaser from 'phaser';

// 시연용 가짜 커서: 주인공 곁에서 겨눌 곳까지 옮겨 가 좌클릭을 누르고 있는 동작을 되풀이한다.
// # 테두리, o 안쪽
const ARROW = [
  '#..........',
  '##.........',
  '#o#........',
  '#oo#.......',
  '#ooo#......',
  '#oooo#.....',
  '#ooooo#....',
  '#oooooo#...',
  '#ooooooo#..',
  '#oooooooo#.',
  '#ooooo#####',
  '#oo#oo#....',
  '#o#.#oo#...',
  '##..#oo#...',
  '.....##....',
];
// # 테두리, L 왼쪽 버튼, W 휠, o 몸통
const MOUSE = [
  '...#######...',
  '..#LLL#ooo#..',
  '.#LLLL#oooo#.',
  '#LLLL#W#oooo#',
  '#LLLL#W#oooo#',
  '#LLLL#W#oooo#',
  '#LLLLL#ooooo#',
  '#############',
  '#ooooooooooo#',
  '#ooooooooooo#',
  '#ooooooooooo#',
  '#ooooooooooo#',
  '.#ooooooooo#.',
  '..#ooooooo#..',
  '...#######...',
];
const PIXEL = 2;
const INK = 0x0e1f3e;
const CREAM = 0xf3dcc8;

// 한 번 시연하는 동안의 시각(초)
const LEAVE = 0.25;
const ARRIVE = 1.05;
const PRESS = 1.25;
const RELEASE = 2.65; // 누르고 있어야 한다는 것이 보이게 길게 누른다
const FADE = 2.75;
const CYCLE = 3.1;
const RING_EVERY = 0.45; // 누르고 있는 동안 고리가 퍼지는 간격(초)

const { Clamp, Linear, Easing } = Phaser.Math;

export class CursorDemo {
  constructor(scene) {
    this.graphics = scene.add.graphics();
    this.time = 0;
  }

  // 매 프레임 부른다. path = { from, to }(화면 위치), 없으면 숨긴다.
  draw(dt, path, color) {
    const { graphics } = this;
    graphics.clear();
    this.time = path ? this.time + dt : 0;
    if (!path) return;

    const time = this.time % CYCLE;
    const t = Easing.Cubic.InOut(Clamp((time - LEAVE) / (ARRIVE - LEAVE), 0, 1));
    const x = Math.round(Linear(path.from.x, path.to.x, t));
    const y = Math.round(Linear(path.from.y, path.to.y, t));
    const pressed = time >= PRESS && time < RELEASE;
    graphics.setAlpha(Math.min(Clamp(time / 0.15, 0, 1), Clamp((CYCLE - time) / (CYCLE - FADE), 0, 1)));

    if (pressed) {
      const spread = ((time - PRESS) % RING_EVERY) / RING_EVERY;
      graphics.lineStyle(3, color, 1 - spread).strokeCircle(x, y, 10 + 30 * spread);
    }
    const sink = pressed ? 2 : 0;
    this.drawPixels(ARROW, x + sink, y + sink, { '#': INK, o: CREAM });
    this.drawPixels(MOUSE, x + 28, y + 14, { '#': INK, L: pressed ? color : CREAM, W: 0x7f7380, o: 0xa89c9b });
  }

  drawPixels(rows, left, top, colors) {
    rows.forEach((row, r) =>
      [...row].forEach((cell, c) => {
        if (cell === '.') return;
        this.graphics.fillStyle(colors[cell]).fillRect(left + c * PIXEL, top + r * PIXEL, PIXEL, PIXEL);
      }),
    );
  }
}
