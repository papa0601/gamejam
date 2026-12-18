import * as Phaser from 'phaser';
import fragmentSource from './edgeBlur.frag?raw';
import { BLUR_START, BLUR_STRENGTH } from './tuning.js';

const NAME = 'FilterEdgeBlur';

class EdgeBlurNode extends Phaser.Renderer.WebGL.RenderNodes.BaseFilterShader {
  constructor(manager) {
    super(NAME, manager, null, fragmentSource);
  }

  setupUniforms({ amount, from, to }, { width, height }) {
    const { programManager } = this;
    programManager.setUniform('uResolution', [width, height]);
    programManager.setUniform('uStrength', BLUR_STRENGTH * amount);
    programManager.setUniform('uStart', BLUR_START);
    programManager.setUniform('uFrom', [from.x, from.y]);
    programManager.setUniform('uTo', [to.x, to.y]);
  }
}

// 카메라에 거는 테두리 블러. 세기가 0이면 아예 꺼 둔다.
export class EdgeBlur extends Phaser.Filters.Controller {
  constructor(scene) {
    const { renderNodes } = scene.renderer;
    if (!renderNodes.hasNode(NAME)) renderNodes.addNodeConstructor(NAME, EdgeBlurNode);
    const camera = scene.cameras.main;
    super(camera, NAME);
    this.set(0);
    camera.filters.external.add(this);
  }

  // amount: 0~1. from, to: 또렷하게 남길 선분의 화면 위치
  set(amount, from = { x: 0, y: 0 }, to = from) {
    Object.assign(this, { amount, from, to });
    this.setActive(amount > 0);
  }
}
