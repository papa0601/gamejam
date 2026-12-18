// 그림 파일과 프레임 구성. 파일은 public/assets/에 있고, 원본은 asset_test_room/에 있다.

export function loadAssets(scene) {
  scene.load.setPath('assets');
  scene.load.spritesheet('walk', 'researcher_walk.png', { frameWidth: 64, frameHeight: 96 }); // 걷기 8장
  scene.load.spritesheet('jump', 'researcher_jump.png', { frameWidth: 64, frameHeight: 96 }); // 서기와 점프 12장
  scene.load.spritesheet('debris', 'debris.png', { frameWidth: 40, frameHeight: 36 }); // 작은 것 4개, 큰 것 8개
  scene.load.spritesheet('platforms', 'platforms.png', { frameWidth: 96, frameHeight: 24 });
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

// 발판 조각: frame = platforms 시트의 번호, width = 밟을 수 있는 윗면 길이(px)
export const PIECES = {
  walkway: { frame: 0, width: 32 },
  shield: { frame: 1, width: 32 },
  truss: { frame: 2, width: 58 },
  harvester: { frame: 3, width: 60 },
  corridor: { frame: 4, width: 80 },
  bridge: { frame: 5, width: 80 },
};
export const PIECE_TOP = 2 / 24; // 조각 그림에서 밟는 면의 높이(비율)

const { walkway, shield, truss, harvester, corridor, bridge } = PIECES;

// 발판 길이에 맞춰 이어 붙일 조각들. 길이 차이가 가장 작은 조합을 고르고, 같으면 돌아가며 쓴다.
const LAYOUTS = [
  [corridor, harvester, bridge, walkway],
  [truss, corridor, harvester, truss],
  [bridge, truss, shield, corridor],
  [harvester, bridge],
  [corridor, truss],
  [truss, harvester, truss],
  [harvester, truss, harvester],
  [corridor, truss, harvester],
  [bridge, harvester, truss],
  [truss, truss],
  [walkway, truss],
];

export function choosePieces(length, variant) {
  const total = (pieces) => pieces.reduce((sum, { width }) => sum + width, 0);
  const misfit = (pieces) => Math.abs(Math.log(length / total(pieces)));
  const close = LAYOUTS.filter((pieces) => misfit(pieces) < 0.08);
  const pieces = close.length
    ? close[variant % close.length]
    : LAYOUTS.reduce((best, next) => (misfit(next) < misfit(best) ? next : best));
  return { pieces, scale: length / total(pieces) };
}
