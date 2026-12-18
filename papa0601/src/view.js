// 카메라가 높이에 따라 물러나는 정도. 표에 없는 높이는 양옆 값을 섞는다.
//   radius = 주인공의 높이(블랙홀 중심에서, px), zoom = 작을수록 멀리서 본다
//   holeY = 화면에서 블랙홀 중심의 높이(px). 클수록 주인공이 화면 가운데로 내려오고 위쪽이 넓게 보인다
const VIEWS = [
  { radius: 400, zoom: 1, holeY: 690 },
  { radius: 720, zoom: 0.76, holeY: 715 },
  { radius: 920, zoom: 0.68, holeY: 725 }, // 여기까지는 블랙홀이 화면 아래에 보인다
  { radius: 1150, zoom: 0.6, holeY: 860 }, // 중력건으로 날아다니는 구간
  { radius: 1500, zoom: 0.52, holeY: 990 },
  { radius: 2400, zoom: 0.52, holeY: 1458 }, // 추격 구간. 쫓아오는 블랙홀이 화면 아래에 걸친다
];

export function viewAt(radius) {
  const above = VIEWS.findIndex((view) => view.radius >= radius);
  if (above === 0) return VIEWS[0];
  if (above === -1) return VIEWS.at(-1);
  const [from, to] = [VIEWS[above - 1], VIEWS[above]];
  const t = (radius - from.radius) / (to.radius - from.radius);
  return { zoom: from.zoom + (to.zoom - from.zoom) * t, holeY: from.holeY + (to.holeY - from.holeY) * t };
}
