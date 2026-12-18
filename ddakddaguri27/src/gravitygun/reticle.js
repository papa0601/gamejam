export const PULL_COLOR = 0x34e9ed;
export const PUSH_COLOR = 0xffa45c;

const INK = 0x0e1f3e;

// 십자선에 원이 있는 조준선
export function drawReticle(graphics, x, y, size, color) {
  for (const [width, tint] of [[6, INK], [2.5, color]]) {
    graphics.lineStyle(width, tint, 1).strokeCircle(x, y, size);
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const near = size * 0.4;
      const far = size * 1.6;
      graphics.lineBetween(x + dx * near, y + dy * near, x + dx * far, y + dy * far);
    }
  }
  graphics.fillStyle(color, 1).fillCircle(x, y, 2);
}
