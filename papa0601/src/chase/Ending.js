// 끝 화면: 출구에 닿으면 게임을 멈추고 걸린 시간을 보여 준다.

const FADE_TIME = 0.9; // 어두워지고 글자가 나타나는 데 걸리는 시간(초)
const SHADE = 0.72; // 어두워지는 정도
const FONT = '"Malgun Gothic", "Apple SD Gothic Neo", sans-serif';

const clockText = (seconds) => `${Math.floor(seconds / 60)}:${String(Math.floor(seconds % 60)).padStart(2, '0')}`;

export class Ending {
  // exit: 밟으면 끝나는 발판
  constructor(scene, exit) {
    this.scene = scene;
    this.exit = exit;
    const { width, height } = scene.scale;
    const text = (y, size, color) =>
      scene.add.text(width / 2, y, '', { fontFamily: FONT, fontSize: size, color, align: 'center' }).setOrigin(0.5);
    this.shade = scene.add.rectangle(width / 2, height / 2, width * 1.2, height * 1.2, 0x05070f);
    this.title = text(height / 2 - 40, 44, '#f4f8ff');
    this.record = text(height / 2 + 26, 20, '#a9d4ff');
    this.again = text(height / 2 + 74, 16, '#8a92aa');
    this.parts = [this.shade, this.title, this.record, this.again];
    for (const part of this.parts) part.setDepth(1000);
    this.begin();
  }

  // 처음부터 다시
  begin() {
    this.time = 0; // 걸린 시간(초)
    this.deaths = 0;
    this.done = false;
    this.since = 0; // 끝난 뒤 지난 시간(초)
  }

  // 물리 스텝마다 부른다. 끝났으면 true
  step(dt, player) {
    if (this.done) return true;
    this.time += dt;
    if (player.grounded && player.standingOn === this.exit) this.finish();
    return this.done;
  }

  finish() {
    this.done = true;
    this.title.setText('탈출 성공');
    this.record.setText(`${clockText(this.time)}   ·   빨려 들어간 횟수 ${this.deaths}`);
    this.again.setText('R  처음부터 다시');
  }

  draw(dt) {
    if (this.done) this.since += dt;
    const shown = (from) => Math.min(1, Math.max(0, (this.since - from) / FADE_TIME));
    this.shade.setAlpha(SHADE * shown(0));
    for (const part of this.parts.slice(1)) part.setAlpha(shown(FADE_TIME / 2));
  }
}
