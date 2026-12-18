import * as Phaser from 'phaser';
import { playStart } from './penrose/sound.js';

const { Clamp, Easing, Linear } = Phaser.Math;

const NAME = '블랙홀 탈출';
const LINE = '무너진 에너지 시설. 남은 길은 바깥뿐이다.';
const FONT = '"Nanum Myeongjo", "Batang", "AppleMyungjo", serif';

// 타이틀에서 블랙홀을 멀리서 보는 구도. 화면 오른쪽에 블랙홀, 왼쪽에 제목
const WIDE = { x: 660, y: 292, zoom: 0.4 };
const SWAY = { angle: 0.22, speed: 0.13 }; // 세상이 천천히 흔들리는 폭(rad)과 빠르기
const ZOOM_TIME = 2.4; // 키를 누르면 주인공에게 다가가는 시간(초)
const GLOW_ROOM = 30; // 제목의 빛이 잘리지 않게 글자 둘레에 두는 여백(px)
const APPEAR_TIME = 1.6; // 처음에 글자가 나타나는 시간(초)

// 타이틀 화면. 멀리서 블랙홀을 보여 주다가, 아무 키나 누르면 그대로 주인공에게 다가가 게임이 시작된다.
export class Title {
  constructor(scene) {
    this.scene = scene;
    this.shown = true; // 키를 기다리는 중
    this.time = 0;
    this.away = 1; // 멀리 있는 정도. 1 = 타이틀 구도, 0 = 게임 구도
    const text = (y, content, size, color) =>
      scene.add.text(64 - GLOW_ROOM, y, content, { fontFamily: FONT, fontSize: size, color }).setOrigin(0, 0.5).setPadding(GLOW_ROOM).setDepth(900);
    this.name = text(206, NAME, 60, '#fff3e2').setFontStyle('bold').setShadow(0, 0, '#ff8a3c', 22, true, true);
    this.line = text(266, LINE, 17, '#c9b6a8');
    this.hint = text(352, '아무 키나 누르세요', 16, '#a9d4ff');
    const start = () => this.start();
    scene.input.keyboard.once('keydown', start);
    scene.input.once('pointerdown', start);
  }

  start() {
    if (!this.shown) return;
    this.shown = false;
    this.time = 0;
    this.scene.opening.anyKey = false; // 타이틀에서 누른 키로 눈뜨기를 건너뛰지 않게
    playStart(this.scene);
  }

  // 매 프레임, 카메라 구도를 정한 뒤에 부른다. 구도를 멀리서 보는 쪽으로 섞는다.
  frame(dt, view) {
    if (this.away === 0) return;
    this.time += dt;
    if (!this.shown) this.away = 1 - Clamp(this.time / ZOOM_TIME, 0, 1);
    const far = Easing.Cubic.InOut(this.away);
    view.x = Linear(view.x, WIDE.x, far);
    view.y = Linear(view.y, WIDE.y, far);
    view.zoom = Linear(view.zoom, WIDE.zoom, far);
    view.sway = SWAY.angle * Math.sin(this.scene.clock * SWAY.speed) * far;

    const appear = (from) => (this.shown ? Clamp((this.time - from) / APPEAR_TIME, 0, 1) : Clamp(1 - this.time / 0.5, 0, 1));
    this.name.setAlpha(appear(0.3));
    this.line.setAlpha(appear(1));
    this.hint.setAlpha(appear(1.8) * (0.65 + 0.35 * Math.sin(this.time * 3)));
  }
}
