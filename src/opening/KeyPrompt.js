// 버튼을 누르는 애니메이션. 글자 설명 없이 어떤 키인지만 보여 준다.
const LETTERS = {
  X: ['10001', '10001', '01010', '00100', '01010', '10001', '10001'],
  E: ['11111', '10000', '10000', '11110', '10000', '10000', '11111'],
};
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

  // 매 프레임 부른다. letter가 null이면 숨긴다. x, y = 키 가운데의 화면 위치
  draw(dt, letter, x = 0, y = 0, color = 0xffffff) {
    const { graphics } = this;
    this.time = letter === this.letter ? this.time + dt : 0;
    this.letter = letter;
    graphics.clear();
    if (!letter) return;

    const phase = (this.time % CYCLE) / CYCLE;
    const pressed = phase > 0.5 && phase < 0.75;
    const left = Math.round(x - SIZE / 2);
    const top = Math.round(y - SIZE / 2);
    const push = pressed ? DEPTH - 1 : 0;
    graphics.setAlpha(Math.min(1, this.time / 0.12));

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
}
