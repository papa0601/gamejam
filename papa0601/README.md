# 블랙홀 탈출: 펜로즈 부스터 프로토타입

블랙홀 둘레를 빙빙 돌며, 일부러 높은 데서 떨어졌다가 삼켜지기 직전에 튀어 올라 탈출하는 2D 플랫포머입니다. Phaser 4 + Vite.

```
npm install
npm run dev
```

http://localhost:5173 에서 열립니다.

## 키

| 키 | 동작 |
|---|---|
| A D | 이동 |
| Space(땅에서) | 점프(길게 누르면 높이) |
| Space(잔해를 들고 떨어지는 중) | 잔해 쓰기: 펜로즈 부스트 또는 밀기. 방향은 누르고 있는 A/D를 따름 |
| 마우스 + 좌클릭 누르고 있기 | 중력건으로 당기기(총을 얻은 뒤) |
| 마우스 + 우클릭 누르고 있기 | 중력건으로 밀기(총을 얻은 뒤) |
| R | 눈뜨는 장면부터 다시 |
| T | (테스트용) 가벼운 발판의 반작용 방식 바꾸기: 실제로 밀림 ↔ 출렁였다 제자리 |

잔해는 닿으면 저절로 집습니다.

## 규칙

- **펜로즈 부스트(보라 띠 안):** 세기 = 떨어진 높이 × 누른 순간 블랙홀과의 가까움. 버틸수록 이득이고, 표면에 닿으면 죽습니다.
- **밀기(보라 띠 밖):** 잔해를 아래로 민 반동으로 떠오릅니다. 타이밍은 없고, 무거운 잔해일수록 높이 뜹니다.
- **누르기 전:** 지금 누르면 날아갈 길이 점선으로 보입니다. 금색이면 그대로 중력건에 닿습니다.
- **삼켜지기 직전:** 시간이 부드럽게 느려지고 몸이 빨갛게 번쩍입니다.
- **누른 직후:** 잠깐 멈췄다가 흔들림, 줌, 효과음과 함께 튑니다.

## 오프닝 흐름

1. 블랙홀로 가라앉는 시설 조각 위에서 눈을 뜹니다(아무 키나 누르면 바로 일어남).
2. 오른쪽 가장자리 밖의 잔해를 잡으며 뛰어내리고, D를 누른 채 공중에서 Space로 첫 발판에 올라갑니다.
3. 같은 방법으로 두 번째, 세 번째 발판까지 올라갑니다. 발판은 갈수록 높습니다.
4. 길이 끊긴 세 번째 발판에서 다이빙하면 솟아오르는 길 옆에 중력건이 떠 있고, 가까이 지나가면 끌려와 손에 붙습니다.
5. 총을 잡으면 날아가던 기세로 발판 바로 앞까지 밀려가며 시간이 느려지고 화면 테두리가 흐려집니다. 살짝 못 미친 발판까지 점선이 이어진 뒤, 가짜 커서가 발판으로 옮겨 가 좌클릭을 누르고 있는 시연이 되풀이됩니다.
6. 발판 쪽을 겨누고 좌클릭을 누르고 있으면 슬로우가 풀리며 짧게 옆으로 끌려가 내려앉습니다. 도중에 손을 떼면 다시 느려집니다. 처음 쓰는 중력건이 모자란 착지를 맞추는 도구라는 것을 여기서 배웁니다.
7. 그 발판에서 잔해를 들고 깊이 떨어졌다가 펜로즈로 솟아, 넓고 무거운 발판을 중력건으로 당겨 내려앉습니다. 펜로즈를 잘 쓸수록 덜 당겨도 됩니다.
8. 그 위는 무거운 발판마다 잔해가 떠 있습니다. 깊이 떨어져 펜로즈로 솟으면 중력건 에너지가 차고, 그 에너지로 다음 무거운 발판까지 날아갑니다. 모자라면 중간의 가벼운 발판을 발밑으로 불러 한 번 더 뜁니다.

총을 얻은 뒤로 지나온 발판은 무너져 블랙홀로 떨어집니다. 되돌아갈 수 없고, 다이빙할 길은 늘 비어 있습니다.

죽으면 가장 멀리 간 발판에서 바로 다시 시작하고, 움직인 발판은 모두 처음 자리로 돌아갑니다.

## 파일

| 파일 | 내용 |
|---|---|
| `src/penrose/tuning.js` | **조절값 전부** |
| `src/penrose/rules.js` | 세기, 슬로우, 위험 신호 계산. Phaser 없이도 쓸 수 있음 |
| `src/penrose/Booster.js` | 잔해, 키 입력, 점선 궤적 |
| `src/penrose/Impact.js`, `sound.js` | 히트스톱, 흔들림, 줌, 임시 효과음 |
| `src/penrose/BoostFx.js` | 모으기와 터지기 고리 이펙트 |
| `src/opening/tuning.js` | **오프닝 조절값 전부** |
| `src/opening/Opening.js` | 눈뜨기, 가라앉는 조각, 다시 시작할 발판 |
| `src/opening/GunMoment.js` | 중력건을 얻고 끌려가는 장면(한 번뿐인 연출) |
| `src/opening/EdgeBlur.js`, `edgeBlur.frag` | 슬로우 동안의 테두리 블러 |
| `src/opening/CursorDemo.js` | 커서를 옮겨 좌클릭을 누르고 있는 시연 |
| `src/opening/KeyPrompt.js` | 스페이스바 누르는 애니메이션 |
| `src/gravitygun/tuning.js` | **중력건 조절값 전부** |
| `src/gravitygun/GravityGun.js` | 중력건: 겨누기, 당기기, 밀기, 에너지 |
| `src/gravitygun/limits.js` | 높이별, 방향별 출력 계산. Phaser 없이도 쓸 수 있음 |
| `src/gravitygun/GunSprite.js`, `GunFx.js`, `reticle.js` | 손에 든 총, 빔과 잡는 효과, 조준선 |
| `src/view.js` | 높이에 따른 카메라 줌과 블랙홀 위치 |
| `src/ReactionToggle.js` | 테스트용 T 키. 방식이 정해지면 지움 |
| `src/Platform.js` | 발판 하나: 무게, 움직임, 제자리로 돌아가기 |
| `src/assets.js`, `public/assets/` | 그림 파일, 프레임 구성, 발판 조각 조합 |
| `src/BackgroundDebris.js` | 배경에 떠다니는 시설 조각. 개수, 밝기, 빠르기는 파일 맨 위 |
| `src/physics.js`, `gravity.js` | 이동, 점프, 중력(궤적 미리보기도 같은 코드를 씀) |
| `src/rings.js` | 발판, 잔해, 중력건 배치 |
| `src/scenes/GameScene.js` | 카메라와 전체 연결 |

자주 만질 조절값:

| 값 | 바꾸면 |
|---|---|
| `FULL_REACH` | 최대로 튀는 높이 |
| `CLOSENESS_CURVE` | 키우면 마지막까지 버틴 보상이 커짐 |
| `SLOW_GAP` | 줄이면 슬로우가 더 늦게 걸림 |
| `CRAWL_SPEED` | 줄이면 마지막 순간이 더 느려짐 |
| `MAX_LIFT` | 아주 높은 데서 떨어졌을 때 `FULL_REACH`보다 더 높이 튀는 한도 |
| `PUSH_SPEED` | 밀기로 뜨는 높이. `FULL_REACH`를 바꾸면 함께 바꿔야 밀기가 펜로즈보다 높이 뜨지 않음 |

`FULL_REACH`나 `PUSH_SPEED`를 바꾸면 `src/rings.js`의 발판과 중력건 위치도 다시 맞춰야 합니다.

오프닝에서 자주 만질 값(`src/opening/tuning.js`):

| 값 | 바꾸면 |
|---|---|
| `SINK_SPEED`, `SINK_RAMP` | 시설 조각이 가라앉는 빠르기 |
| `MAGNET_RANGE`, `MAGNET_SPEED` | 총이 끌려오기 시작하는 거리와 끌려오는 빠르기 |
| `CATCH_DISTANCE` | 손에 잡히는 거리 |
| `SLOW_SCALE`, `SLOW_IN_TIME` | 잡았을 때 느려지는 정도와 감속 시간 |
| `GLIDE_SPEED`, `GLIDE_SHORT`, `GLIDE_GRAVITY` | 잡은 뒤 발판 앞까지 흘러가는 빠르기, 발판에 못 미치는 거리, 기다리는 동안 가라앉는 정도 |
| `BLUR_STRENGTH`, `BLUR_START` | 테두리 블러의 세기와 시작 위치 |
| `BLUR_IN_TIME`, `BLUR_OUT_TIME` | 블러가 들어오고 빠지는 시간 |
| `LINK_DELAY`, `LINK_TIME`, `PROMPT_DELAY` | 점선과 커서 시연이 나타나는 박자 |
| `PULL_TIME` | 끌려가는 시간(그동안 누르고 있어야 함) |
| `AIM_SLACK` | 조준이 빗나가도 봐주는 각도 |

## 중력건과 발판

중력건은 팀원 프로토타입(`tina` 폴더)의 규칙을 가져와 이 게임의 중력에 맞춘 것입니다.

| 겨눈 발판 | 땅에서 당기기 | 공중에서 당기기 | 땅에서 밀기 | 공중에서 밀기 |
|---|---|---|---|---|
| 가벼움(얇은 뼈대, 태양광판, 은박) | 서 있는 발판 끝에 와서 붙음 | 발밑으로 날아옴 | 멀리 밀려남 | 밀려나고 나도 조금 튕김 |
| 무거움(두꺼운 장갑판, 원자로, 엔진) | 거의 꿈쩍하지 않음 | 내가 끌려감 | 거의 꿈쩍하지 않음 | 내가 크게 튕겨 나감 |
| 보통 | 안 움직임 | 내가 끌려감 | 안 움직임 | 내가 크게 튕겨 나감 |

- 에너지는 **펜로즈를 쓸 때만** 찹니다. 높은 데서 떨어져 블랙홀에 가까이서 쓸수록 많이 찹니다. 조준선 둘레의 고리와 주인공 왼쪽의 휜 막대가 남은 양이고, 떨어지는 동안에는 지금 튀면 찰 만큼이 보라색으로 보입니다. 가득 차면 공중에서 1.7초쯤 쓸 수 있습니다.
- 블랙홀에 가까우면 블랙홀이 방해해서 힘이 방향마다 따로 약해집니다. 위(블랙홀 반대쪽)로 끌어올리는 힘이 가장 많이 약해지고, 아래로 당기는 힘은 그대로입니다.

  | 구간(몸 중심 높이) | 위 | 옆 | 아래 |
  |---|---|---|---|
  | 저궤도(750 아래) | 0~15% | 35% | 100% |
  | 중궤도(800~1050) | 40~60% | 70% | 100% |
  | 고궤도(1100 위) | 100% | 100% | 100% |

  구간 사이 50px에서는 값이 이어지게 섞입니다. 낮은 곳에서는 펜로즈가 주역이고, 중력건은 옆으로 착지를 맞추는 정도로만 씁니다. 이미 솟는 중이면 위의 발판을 당겨도 그 기세를 거의 꺾지 않습니다.
- 출력은 조준선 아래의 눈금 다섯 칸입니다. 지금 높이의 옆 출력을 보여 주고, 약한 만큼 보라색으로 꺼집니다. 사거리도 옆 출력에 따라 줄어듭니다.
- 저궤도에서 위로 억지로 당기면 빔이 빨갛게 떨리고 소리가 지직거리며 끊깁니다.
- 조준선이 빨가면 사거리 밖이거나 에너지가 바닥난 것입니다.
- 가벼운 발판에서 뛰면 반작용으로 발판이 블랙홀 쪽으로 천천히 가라앉고, 내려앉을 때도 조금 꺼집니다. 점프 높이는 그대로입니다. 세기는 `src/Platform.js`의 `JUMP_KICK` 하나로 조절합니다.
- 움직인 발판은 저절로 돌아오지 않습니다.
- 발판의 무게는 `src/rings.js`의 `weight`(`'light'`, `'heavy'`)로 정합니다. 무게별 그림은 `src/assets.js`의 `LAYOUTS`에 있습니다.
- 총과 빔 그림의 원본은 `asset_test_room/gravity_tool`입니다. 밀 때의 주황색은 `GunFx.js`가 청록색 그림에서 색만 바꿔 만듭니다.

자주 만질 값(`src/gravitygun/tuning.js`):

| 값 | 바꾸면 |
|---|---|
| `LIMITS` | 구간 경계(`height`)와 방향별 출력(`up`, `side`, `down`) |
| `JAM_UP`, `JAM_SLOPE` | 빔이 빨갛게 떨리는 조건: 위 출력이 이보다 약한 곳에서, 이만큼 위를 향해 당길 때 |
| `RANGE`, `AIM_SLACK` | 겨눌 수 있는 거리, 조준이 벗어나도 봐주는 거리 |
| `PLATFORM_SPEED`, `CATCH_SPEED` | 발판이 움직이는 빠르기(`heavy`가 작을수록 무거운 발판이 버팀), 발밑으로 날아오는 빠르기 |
| `REEL_SPEED` | 무거운 발판으로 끌려가는 빠르기 |
| `RECOIL_SPEED`, `RECOIL_ACCEL` | 밀었을 때 튕겨 나가는 세기 |
| `CHARGE` | 펜로즈 한 번에 에너지가 차는 양 |
| `DRAIN_AIR`, `DRAIN_GROUND` | 에너지가 닳는 빠르기 |

## 다른 코드로 옮기기

`src/penrose/` 폴더와 `public/assets/`의 `debris.png`, `penrose_particles.png`, `penrose_rings.png`를 복사합니다. 그림을 불러오는 방법은 `src/assets.js`에 있습니다. `src/penrose/`는 Phaser 말고는 바깥 코드를 가져오지 않습니다.

**1. 위치를 블랙홀 기준으로 준비합니다.** x, y를 쓰는 코드라면 이렇게 바꿉니다.

```js
angleAround = Math.atan2(x - holeX, holeY - y); // 위쪽이 0, 오른쪽으로 돌면 +
centerRadius = Math.hypot(x - holeX, y - holeY);
```

**2. 주인공에 아래 값을 둡니다.**

| 이름 | 뜻 |
|---|---|
| `angleAround`, `radius`, `centerRadius` | 각도(rad), 중심에서 발까지, 중심에서 몸 중심까지(px) |
| `fallSpeed` | 블랙홀 쪽으로 떨어지는 속도(px/s, 올라가면 −) |
| `drop` | 이번 낙하에서 가장 높았던 곳부터 떨어진 높이(px) |
| `grounded`, `alive` | 땅에 있는지, 살아 있는지 |
| `launch(speed)` | 블랙홀 반대쪽으로 튀어 나가기 |

`diving`(잔해를 들고 있는지)은 부스터가 써넣습니다. 지금 코드는 이 값이 켜져 있으면 최고 낙하 속도를 올립니다.

**3. 부스터를 만듭니다.** 예시는 `GameScene.js`의 `createBooster`에 있습니다.

| 옵션 | 뜻 |
|---|---|
| `holeSize` | 블랙홀 반지름(px) |
| `spots` | 잔해 위치 `[{ angle, radius, heavy }]` |
| `speedToReach(from, to)` | 그 게임의 중력에서 `to`까지 오르는 데 필요한 속도 |
| `blocked(player)` | Space를 눌러도 부스터를 쓰면 안 되는 순간인지(점프가 먼저이거나 연출 중) |
| `inShaft(player)` | 아래에 발판 없이 떨어지는 중인지(슬로우 조건) |
| `predict(speed, scaleAt, steps)` | 점선 궤적 `{ points: [{ angle, radius, rising }], end, apex }`. `end`는 `'land'`, `'goal'`(목표에 닿음), `'hole'`, `'far'` 중 하나 |

원점이 블랙홀 중심인 컨테이너와 텍스처 `'glow'`(둥근 빛, `GameScene.js`에서 만듦), `'debris'`, `'penrose-particles'`, `'penrose-rings'`도 필요합니다.

**4. 1/60초 고정 스텝마다 이 순서로 부릅니다.**

```js
if (impact.holds(STEP)) return;            // 히트스톱
const dt = STEP * booster.timeScale;       // 슬로우
const boosted = booster.step(dt, player);  // 키 처리
if (boosted) {
  impact.play(boosted, player.stretch);
  boostFx.play(boosted, player);
}
// ... dt만큼 주인공 이동, 죽음 판정 ...
booster.afterMove(player);                 // 슬로우와 점선 갱신
```

그릴 때는 `booster.draw(player, zoom, project)`와 `boostFx.draw(지난 시간(초), booster, player)`를 부릅니다. `project(angle, radius)`는 블랙홀 기준 위치를 화면의 `{ x, y }`로 바꾸는 함수입니다.

**확인할 것**
- 중력이나 화면 크기가 다르면 `tuning.js`의 거리 값(px)을 다시 맞춰야 합니다.
- 점선이 실제와 맞으려면 `predict`가 주인공과 같은 이동 코드를 써야 합니다.
- 띠가 달아오르는 효과는 `src/shaders/blackhole.frag`에 있습니다. 옮기지 않아도 부스터는 동작합니다.
- 부스터 키는 `Booster.js`의 `KeyCodes.SPACE`입니다. 점프와 겹치므로 떨어지는 중에만 듣습니다.
- 띠 밖에서도 Space가 밀기로 쓰입니다. 고궤도 기믹과 키나 잔해가 겹치면 어느 쪽이 먼저인지 정해야 합니다.
