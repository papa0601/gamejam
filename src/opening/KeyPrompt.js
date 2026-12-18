// 버튼을 누르는 애니메이션. 글자 설명 없이 어떤 키인지, 또는 마우스 좌클릭인지만 보여 준다.
const LETTERS = {
  X: ['10001', '10001', '01010', '00100', '01010', '10001', '10001'],
};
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
const MOUSE_PIXEL = 3;
const PIXEL = 2;
const SIZE = 28;
const DEPTH = 5; // 키가 눌리는 깊이(px)
const CYCLE = 0.85; // 한 번 누르는 주기(초)

export class KeyPrompt {
  constructor(scene) {
    this.graphics = scene.add.graphics();
    this.letter = null;
    this.time = 0;
  }

  // 매 프레임 부른다. letter는 LETTERS의 글자나 'mouse', null이면 숨긴다. x, y = 그림 가운데의 화면 위치
  draw(dt, letter, x = 0, y = 0, color = 0xffffff) {
    const { graphics } = this;
    this.time = letter === this.letter ? this.time + dt : 0;
    this.letter = letter;
    graphics.clear();
    if (!letter) return;

    const phase = (this.time % CYCLE) / CYCLE;
    const pressed = phase > 0.5 && phase < 0.75;
    graphics.setAlpha(Math.min(1, this.time / 0.12));
    if (letter === 'mouse') {
      this.drawMouse(x, y, color, pressed, phase);
      return;
    }
    const left = Math.round(x - SIZE / 2);
    const top = Math.round(y - SIZE / 2);
    const push = pressed ? DEPTH - 1 : 0;

    if (phase > 0.5) {
      const spread = (phase - 0.5) * 2;
      graphics.lineStyle(2, color, 0.8 * (1 - spread));
      const ring = SIZE + 8 + 26 * spread;
      graphics.strokeRect(x - ring / 2, y - ring / 2 + DEPTH, ring, ring);
    }
    graphics.fillStyle(0x0e1f3e).fillRect(left - 2, top - 2 + push, SIZE + 4, SIZE + 4 + DEPTH - push);
    graphics.fillStyle(0x7f7380).fillRect(left, top + push, SIZE, SIZE + DEPTH - push);
    graphics.fillStyle(pressed ? color : 0xf3dcc8).fillRect(left, top + push, SIZE, SIZE);
    graphics.fillStyle(0x0e1f3e);
    LETTERS[letter].forEach((row, r) =>
      [...row].forEach((bit, c) => {
        if (bit === '1') graphics.fillRect(left + 9 + c * PIXEL, top + 7 + push + r * PIXEL, PIXEL, PIXEL);
      }),
    );
  }

  drawMouse(x, y, color, pressed, phase) {
    const { graphics } = this;
    const left = Math.round(x - (MOUSE[0].length * MOUSE_PIXEL) / 2);
    const top = Math.round(y - (MOUSE.length * MOUSE_PIXEL) / 2);
    const colors = { '#': 0x0e1f3e, L: pressed ? color : 0xf3dcc8, W: 0x7f7380, o: 0xc3b5b1 };
    MOUSE.forEach((row, r) =>
      [...row].forEach((cell, c) => {
        if (cell === '.') return;
        const sink = pressed && cell === 'L' && r === 1 ? colors['#'] : colors[cell]; // 눌리면 버튼 윗줄이 들어간다
        graphics.fillStyle(sink).fillRect(left + c * MOUSE_PIXEL, top + r * MOUSE_PIXEL, MOUSE_PIXEL, MOUSE_PIXEL);
      }),
    );
    if (phase <= 0.5) return;
    // 왼쪽 버튼에서 퍼지는 딸깍 표시
    const spread = (phase - 0.5) * 2;
    graphics.lineStyle(3, color, 1 - spread);
    for (const turn of [-2.75, -2.2, -1.65]) {
      const near = 24 + 10 * spread;
      const originX = left + 4 * MOUSE_PIXEL;
      const originY = top + 4 * MOUSE_PIXEL;
      graphics.lineBetween(
        originX + Math.cos(turn) * near,
        originY + Math.sin(turn) * near,
        originX + Math.cos(turn) * (near + 8),
        originY + Math.sin(turn) * (near + 8),
      );
    }
  }
}
