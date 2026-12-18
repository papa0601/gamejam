// 그림 파일과 프레임 구성. 파일은 public/assets/에 있고, 원본은 asset_test_room/에 있다.

export function loadAssets(scene) {
  scene.load.setPath('assets');
  scene.load.spritesheet('walk', 'researcher_walk.png', { frameWidth: 64, frameHeight: 96 }); // 걷기 8장
  scene.load.spritesheet('jump', 'researcher_jump.png', { frameWidth: 64, frameHeight: 96 }); // 서기와 점프 12장
  scene.load.spritesheet('crouch', 'researcher_crouch_walk.png', { frameWidth: 64, frameHeight: 96 }); // 웅크려 걷기 6장
  scene.load.spritesheet('debris', 'debris.png', { frameWidth: 40, frameHeight: 36 }); // 작은 것 4개, 큰 것 8개
  scene.load.spritesheet('platforms', 'platforms.png', { frameWidth: 96, frameHeight: 24 });
  scene.load.spritesheet('platforms-light', 'platforms_light.png', { frameWidth: 96, frameHeight: 24 }); // 가벼운 발판 3종
  scene.load.spritesheet('platforms-heavy', 'platforms_heavy.png', { frameWidth: 96, frameHeight: 40 }); // 무거운 발판 왼쪽, 가운데, 오른쪽
  scene.load.spritesheet('join-ends', 'platform_join_ends.png', { frameWidth: 16, frameHeight: 20 }); // 가벼운 조각의 왼쪽 끝, 오른쪽 끝
  scene.load.spritesheet('join-seam', 'platform_join_seam.png', { frameWidth: 24, frameHeight: 20 }); // 합쳐진 이음매 2장
  scene.load.spritesheet('energy-cell', 'energy_cell.png', { frameWidth: 24, frameHeight: 24 }); // 3장
  scene.load.image('shelter-tunnel', 'shelter_tunnel.png'); // 안쪽 180×40, 바깥 200×62
  scene.load.image('gravity-item', 'gravity_item.png'); // 떠 있는 중력건
  scene.load.image('gravity-body', 'gravity_body.png'); // 손에 든 중력건
  scene.load.image('gravity-body-active', 'gravity_body_active.png'); // 힘을 쓰는 동안
  scene.load.spritesheet('gravity-beam', 'gravity_beam.png', { frameWidth: 32, frameHeight: 12 });
  scene.load.spritesheet('gravity-muzzle', 'gravity_muzzle.png', { frameWidth: 24, frameHeight: 24 });
  scene.load.spritesheet('gravity-field', 'gravity_target_field.png', { frameWidth: 40, frameHeight: 40 });
  scene.load.spritesheet('gravity-lock', 'gravity_lock_on.png', { frameWidth: 40, frameHeight: 40 });
  scene.load.spritesheet('gravity-release', 'gravity_release.png', { frameWidth: 40, frameHeight: 40 });
  scene.load.spritesheet('penrose-particles', 'penrose_particles.png', { frameWidth: 16, frameHeight: 16 });
  scene.load.spritesheet('penrose-rings', 'penrose_rings.png', { frameWidth: 48, frameHeight: 48 });

  // 배경에 떠다니는 조각과 거기 붙는 효과
  scene.load.spritesheet('background-debris', 'background_debris.png', { frameWidth: 80, frameHeight: 60 });
  for (const i of [1, 2, 3]) scene.load.image(`background-glass-${i}`, `background_glass_${i}.png`);
  scene.load.spritesheet('micro-debris', 'micro_debris.png', { frameWidth: 16, frameHeight: 16 });
  scene.load.spritesheet('flame-small', 'flame_small.png', { frameWidth: 12, frameHeight: 16 });
  scene.load.spritesheet('flame-jet', 'flame_jet.png', { frameWidth: 24, frameHeight: 16 });
  scene.load.spritesheet('electric-spark', 'electric_spark.png', { frameWidth: 16, frameHeight: 16 });
}

// 발판 조각: sheet와 frame = 그림, width = 밟을 수 있는 윗면 길이(px), origin = 윗면 가운데의 위치(비율)
const CELL = 96; // 한 칸의 너비(px)
const TOP = 2; // 칸 위에서 밟는 면까지(px)
const piece = (sheet, height) => (frame, width, left = (CELL - width) / 2) => ({
  sheet, frame, width, origin: { x: (left + width / 2) / CELL, y: TOP / height },
});
const plain = piece('platforms', 24);
const light = piece('platforms-light', 24);
const heavy = piece('platforms-heavy', 40);

const walkway = plain(0, 32);
const shield = plain(1, 32);
const truss = plain(2, 58);
const harvester = plain(3, 60);
const corridor = plain(4, 80);
const bridge = plain(5, 80);

// 가벼운 조각에 덧대는 부품. origin = 발판 윗면의 끝이나 이음매에 맞출 곳(비율)
export const JOIN_ENDS = [{ x: 6 / 16, y: 2 / 20 }, { x: 9 / 16, y: 2 / 20 }]; // 왼쪽, 오른쪽
export const JOIN_SEAM = { x: 12 / 24, y: 2 / 20 };

// 발판에 이어 붙일 조각들. 무게마다 그림이 다르다. 길이 차이가 가장 작은 조합을 고르고, 같으면 돌아가며 쓴다.
const LAYOUTS = {
  light: [
    [light(0, 92, 2)], [light(1, 96, 0)], [light(2, 90, 3)],
    [light(0, 92, 2), light(1, 96, 0)], [light(1, 96, 0), light(2, 90, 3)], // 합쳐진 조각
    [light(2, 90, 3), light(0, 92, 2), light(1, 96, 0)],
  ],
  heavy: [
    [heavy(0, 82, 14), heavy(1, 96, 0), heavy(2, 82, 0)],
    [heavy(0, 82, 14), heavy(1, 96, 0), heavy(1, 96, 0), heavy(2, 82, 0)],
  ],
  fixed: [
    [corridor, harvester, bridge, walkway],
    [truss, corridor, harvester, truss],
    [bridge, truss, shield, corridor],
    [harvester, bridge],
    [corridor, truss],
    [truss, harvester, truss],
    [harvester, truss, harvester],
    [corridor, truss, harvester],
    [bridge, harvester, truss],
  ],
};

// 이만큼까지는 길이가 달라도 늘이거나 줄여 쓴다(로그 비율). 가벼운 발판은 세 가지가 고루 나오게 넉넉히 둔다.
const FIT = { fixed: 0.08, heavy: 0.08, light: 0.2 };

// 그림이 짧거나 길면 scale로 맞춘다.
export function choosePieces(length, weight, variant) {
  const layouts = LAYOUTS[weight];
  const total = (pieces) => pieces.reduce((sum, { width }) => sum + width, 0);
  const misfit = (pieces) => Math.abs(Math.log(length / total(pieces)));
  const close = layouts.filter((pieces) => misfit(pieces) < FIT[weight]);
  const pieces = close.length
    ? close[variant % close.length]
    : layouts.reduce((best, next) => (misfit(next) < misfit(best) ? next : best));
  return { pieces, scale: length / total(pieces) };
}
