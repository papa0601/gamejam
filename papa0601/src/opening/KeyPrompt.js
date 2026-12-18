// 키를 누르는 애니메이션. 글자 설명 없이 키 그림만 보여 준다.
const SPACE_WIDTH = 72;
const LETTER_WIDTH = 30;
const HEIGHT = 26;
const DEPTH = 5; // 키가 눌리는 깊이(px)
const CYCLE = 0.85; // 한 번 누르는 주기(초)

export class KeyPrompt {
  // letter: 글자 키면 그 글자, 없으면 스페이스바. held: 톡 누르지 않고 누르고 있는 모습으로 보여 준다
  constructor(scene, letter, held = Boolean(letter)) {
    this.graphics = scene.add.graphics();
    this.held = held;
    this.letter = letter && scene.add.text(0, 0, letter, { fontFamily: 'monospace', fontSize: 18, fontStyle: 'bold', color: '#0e1f3e' }).setOrigin(0.5);
    this.time = 0;
  }

  // 매 프레임 부른다. spot = 키 가운데의 화면 위치, 없으면 숨긴다.
  draw(dt, spot, color) {
    const { graphics } = this;
    this.time = spot ? this.time + dt : 0;
    graphics.clear();
    this.letter?.setVisible(Boolean(spot));
    if (!spot) return;
    const width = this.letter ? LETTER_WIDTH : SPACE_WIDTH;
    const { x, y } = spot;

    const phase = (this.time % CYCLE) / CYCLE;
    const pressed = phase > 0.5 && phase < (this.held ? 0.97 : 0.75);
    graphics.setAlpha(Math.min(1, this.time / 0.12));

    const left = Math.round(x - width / 2);
    const top = Math.round(y - HEIGHT / 2);
    const push = pressed ? DEPTH - 1 : 0;

    if (phase > 0.5) {
      const spread = (phase - 0.5) * 2;
      const grow = 8 + 26 * spread;
      graphics.lineStyle(2, color, 0.8 * (1 - spread));
      graphics.strokeRect(left - grow / 2, top - grow / 2 + DEPTH, width + grow, HEIGHT + grow);
    }
    graphics.fillStyle(0x0e1f3e).fillRect(left - 2, top - 2 + push, width + 4, HEIGHT + 4 + DEPTH - push);
    graphics.fillStyle(0x7f7380).fillRect(left, top + push, width, HEIGHT + DEPTH - push);
    graphics.fillStyle(pressed ? color : 0xf3dcc8).fillRect(left, top + push, width, HEIGHT);
    if (this.letter) {
      this.letter.setPosition(left + width / 2, top + HEIGHT / 2 + push).setAlpha(graphics.alpha);
      return;
    }
    // 스페이스바 기호(⎵)
    graphics.fillStyle(0x0e1f3e);
    graphics.fillRect(left + 22, top + 15 + push, 28, 3);
    graphics.fillRect(left + 22, top + 9 + push, 3, 6);
    graphics.fillRect(left + 47, top + 9 + push, 3, 6);
  }
}
