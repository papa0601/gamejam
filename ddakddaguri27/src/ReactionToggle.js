import { reaction } from './Platform.js';

const KEY = 'T';
const NAMES = { drift: '실제로 밀림', bounce: '출렁였다 제자리' };
const SHOW_TIME = 1600; // ms

// 테스트용: 가벼운 발판에서 뛸 때의 반작용 방식을 키 하나로 바꿔 본다.
// 방식이 정해지면 이 파일과 GameScene의 한 줄을 지우고, Platform.js의 reaction을 정한 값으로 둔다.
export class ReactionToggle {
  constructor(scene) {
    this.label = scene.add.text(16, 506, '', { fontFamily: 'sans-serif', fontSize: '16px', color: '#cfe8ff' });
    this.label.setAlpha(0);
    scene.input.keyboard.addKey(KEY).on('down', () => {
      reaction.mode = reaction.mode === 'drift' ? 'bounce' : 'drift';
      this.label.setText(`[${KEY}] 가벼운 발판: ${NAMES[reaction.mode]}`).setAlpha(1);
      scene.tweens.killTweensOf(this.label);
      scene.tweens.add({ targets: this.label, alpha: 0, delay: SHOW_TIME, duration: 300 });
    });
  }
}
