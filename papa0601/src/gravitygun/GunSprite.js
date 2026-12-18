// 손에 든 총 그림. 임시로 그래플링 훅 그림을 쓴다. 중력건 그림이 나오면 여기 ART만 바꾸면 된다.
// grip = 손잡이, muzzle = 총구 위치(그림 왼쪽 위에서, px)
const ART = { texture: 'grapple-body', width: 39, height: 25, grip: [5, 18], muzzle: [38, 11] };
const SCALE = 0.8;
export const HAND_HEIGHT = 15; // 발에서 손까지(px)

export class GunSprite {
  constructor(scene) {
    this.image = scene.add.image(0, 0, ART.texture);
  }

  setVisible(visible) {
    this.image.setVisible(visible);
  }

  // aim(화면 각도) 쪽을 겨눈다. 총구의 화면 위치를 돌려준다.
  aim(hand, zoom, aim) {
    const scale = zoom * SCALE;
    const flipped = Math.cos(aim) < 0; // 왼쪽을 겨눌 때 총이 거꾸로 서지 않게 위아래를 뒤집는다
    const fromTop = (y) => (flipped ? ART.height - y : y);
    const gripY = fromTop(ART.grip[1]);
    this.image.setFlip(false, flipped).setOrigin(ART.grip[0] / ART.width, gripY / ART.height);
    this.image.setPosition(hand.x, hand.y).setRotation(aim).setScale(scale);
    const x = (ART.muzzle[0] - ART.grip[0]) * scale;
    const y = (fromTop(ART.muzzle[1]) - gripY) * scale;
    return { x: hand.x + Math.cos(aim) * x - Math.sin(aim) * y, y: hand.y + Math.sin(aim) * x + Math.cos(aim) * y };
  }
}
