import { FONT } from './chase/Exits.js';

const SHOW_TIME = 4.2; // 글이 떠 있는 시간(초)
const FADE_TIME = 0.5;

// 기믹이 처음 나오는 안전한 발판에 내려앉으면 뜨는 짧은 안내
const CAPTIONS = {
  ledge: { name: '파편 고리', line: '앞으로 나온 파편만 밟을 수 있습니다. 깜빡이면 곧 뒤로 돌아갑니다', color: '#ffd98a' },
  blockA: { name: '에너지 셀', line: '지나가면 중력건 에너지가 찹니다. 잠시 뒤 다시 나타납니다', color: '#34e9ed' },
  shelf: { name: '뭉친 쓰레기', line: '밟으면 떨리다가 조각조각 흩어집니다. 멈추지 말고 건너세요', color: '#e6ecfa' },
  shelterA: { name: '조석 쉘터', line: 'S를 누른 채 낮은 터널을 지나면, 나올 때 튀어 오릅니다', color: '#82f6f4' },
  blockC: { name: '조각 합치기', line: '틈 아래의 조각을 끌어 올려 합치세요. 그 끝에서 뛰면 중력건이 건너편에 닿습니다', color: '#8ff3c8' },
  blockN: { name: '중력파', line: '발판이 깜빡이면 곧 움직입니다. 가까워졌을 때 뛰세요', color: '#c4b2ff' },
  lab: { name: '버려진 관측실', line: '지도에 없는 시설입니다. 안에 무언가 남아 있습니다', color: '#ffc46b' },
  blockD: { name: '추격', line: '블랙홀이 붉은 점선까지 부풀어 오릅니다. 위로 달아나세요', color: '#ff8a7a' },
  blockJ: { name: '갈림길', line: '출구 하나를 고르세요. 어디로 나가느냐에 따라 결말이 다릅니다', color: '#f4f8ff' },
};

export class Captions {
  constructor(scene) {
    const text = (y, size) =>
      scene.add
        .text(scene.scale.width / 2, y, '', { fontFamily: FONT, fontSize: size, color: '#f4f8ff', stroke: '#05070f', strokeThickness: 5 })
        .setOrigin(0.5)
        .setDepth(850);
    this.name = text(58, 30).setFontStyle('bold');
    this.line = text(96, 17);
    this.begin();
  }

  // 처음부터 다시
  begin() {
    this.seen = new Set();
    this.left = 0; // 남은 시간(초)
  }

  // 발판에 내려앉을 때마다 부른다.
  arrive(platform) {
    const caption = CAPTIONS[platform.name];
    if (!caption || this.seen.has(platform)) return;
    this.seen.add(platform);
    this.show(caption);
  }

  // caption: { name, line, color }
  show({ name, line, color }) {
    this.left = SHOW_TIME;
    this.name.setText(name).setColor(color);
    this.line.setText(line);
  }

  draw(dt) {
    this.left = Math.max(0, this.left - dt);
    const alpha = Math.min(1, this.left / FADE_TIME, (SHOW_TIME - this.left) / FADE_TIME);
    this.name.setAlpha(alpha);
    this.line.setAlpha(alpha);
  }
}
