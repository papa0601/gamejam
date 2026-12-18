export const PULL_COLOR = 0x34e9ed;
export const PUSH_COLOR = 0xffa45c;

const INK = 0x0e1f3e;

// 총구에서 발판까지 이어지는 중력 빔. 점이 당길 때는 총 쪽으로, 밀 때는 발판 쪽으로 흐른다.
export function drawBeam(graphics, from, to, { time, pull, zoom }) {
  const color = pull ? PULL_COLOR : PUSH_COLOR;
  const dx = to.x - from.x;
  const dy = to.y - from.y;
  const length = Math.hypot(dx, dy) || 1;
  const at = (along, side) => ({
    x: from.x + (dx * along - dy * side) / length,
    y: from.y + (dy * along + dx * side) / length,
  });
  graphics.lineStyle(13 * zoom, color, 0.16).lineBetween(from.x, from.y, to.x, to.y);
  for (const turn of [0, Math.PI]) {
    graphics.lineStyle(2.4 * zoom, color, 0.9).beginPath().moveTo(from.x, from.y);
    for (let along = 8; along < length; along += 8) {
      const swell = Math.sin((Math.PI * along) / length) * 7 * zoom;
      const { x, y } = at(along, swell * Math.sin(along * 0.05 - time * 16 + turn));
      graphics.lineTo(x, y);
    }
    graphics.lineTo(to.x, to.y).strokePath();
  }
  const gap = 34 * zoom;
  const flow = (time * 260 * zoom) % gap;
  graphics.fillStyle(0xffffff, 0.9);
  for (let along = pull ? gap - flow : flow; along < length; along += gap) {
    const { x, y } = at(along, 0);
    graphics.fillCircle(x, y, 2.6 * zoom);
  }
}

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
