// 끝 화면: 세 출구 가운데 하나에 닿으면 게임을 멈추고 결말과 걸린 시간을 보여 준다.
import { playEscape } from '../penrose/sound.js';
import { findPlatform } from '../rings.js';
import { ENDINGS } from './endings.js';
import { FONT } from './Exits.js';

const FADE_TIME = 0.9; // 어두워지고 글자가 나타나는 데 걸리는 시간(초)
const SHADE = 0.78; // 어두워지는 정도
const READY_TIME = 1.4; // 이만큼 지나야 Space를 받는다(초). 날아오며 누르던 키에 넘어가지 않게

const clockText = (seconds) => `${Math.floor(seconds / 60)}:${String(Math.floor(seconds % 60)).padStart(2, '0')}`;

export class Ending {
  constructor(scene) {
    this.scene = scene;
    this.seen = new Set(); // 지금까지 본 결말
    const { width, height } = scene.scale;
    const text = (y, size, color) =>
      scene.add.text(width / 2, height / 2 + y, '', { fontFamily: FONT, fontSize: size, color, align: 'center', lineSpacing: 8 }).setOrigin(0.5);
    this.shade = scene.add.rectangle(width / 2, height / 2, width * 1.2, height * 1.2, 0x05070f);
    this.title = text(-120, 44, '#f4f8ff');
    this.name = text(-62, 24, '#ffffff');
    this.story = text(6, 19, '#dfe6f5');
    this.record = text(84, 18, '#a9d4ff');
    this.keys = text(134, 15, '#8a92aa');
    this.parts = [this.shade, this.title, this.name, this.story, this.record, this.keys];
    for (const part of this.parts) part.setDepth(1000);
    this.begin();
  }

  // 처음부터 다시
  begin() {
    this.time = 0; // 걸린 시간(초)
    this.deaths = 0;
    this.resume();
  }

  // 끝 화면을 닫고 이어서
  resume() {
    this.done = false;
    this.since = 0; // 끝난 뒤 지난 시간(초)
  }

  get ready() {
    return this.done && this.since > READY_TIME;
  }

  // 물리 스텝마다 부른다. 끝났으면 true
  step(dt, player) {
    if (this.done) return true;
    this.time += dt;
    const ending = player.grounded && ENDINGS.find(({ exit }) => findPlatform(exit) === player.standingOn);
    if (ending) this.finish(ending);
    return this.done;
  }

  finish(ending) {
    this.done = true;
    this.seen.add(ending);
    playEscape(this.scene);
    this.title.setText('탈출 성공');
    this.name.setText(ending.name).setTint(ending.color);
    this.story.setText(ending.lines);
    this.record.setText(`${clockText(this.time)}   ·   빨려 들어간 횟수 ${this.deaths}   ·   결말 ${this.seen.size}/${ENDINGS.length}`);
    this.keys.setText('Space  갈림길로 돌아가기      R  처음부터 다시');
  }

  draw(dt) {
    if (this.done) this.since += dt;
    const shown = (from) => Math.min(1, Math.max(0, (this.since - from) / FADE_TIME));
    this.shade.setAlpha(SHADE * shown(0));
    this.parts.slice(1).forEach((part, i) => part.setAlpha(shown(FADE_TIME * (0.4 + 0.15 * i))));
  }
}
