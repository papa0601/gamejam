import { blackHolePull } from './gravity.js';
import { CROUCH_PACE } from './gimmicks/tuning.js';
import { PLATFORMS, isOver } from './rings.js';

// 주인공의 움직임. 실제 주인공과 궤적 미리보기가 같은 코드를 쓴다.
// body: { angleAround, radius, peak, speedAround, fallSpeed, grounded, diving, launched, flung, glide, coyote, jumpBuffer, jumpHold, crouching }
//   angleAround = 블랙홀 둘레의 각도(라디안, 오른쪽이 +), radius = 중심에서 발까지(px)
//   peak = 땅을 떠난 뒤 가장 높았던 radius, diving = 잔해를 들고 있는지
//   launched = 부스터로 튀어 나간 뒤 아직 땅을 밟지 않았는지
//   flung = 중력건으로 날아가는 중인지. 땅을 밟을 때까지 기세가 줄지 않는다
//   glide = 기세대로 흘러가는 중이면 그동안의 중력 비율, 아니면 null(수평 속도도 줄지 않는다)

//   carry = 움직이는 발판에서 물려받아 공중에서도 흘러가는 속도(px/s)
//   thrust = 마지막으로 뛴 발판이 받쳐 준 점프 힘의 배율
//   crouching = 웅크렸는지. 땅에서 천천히 걷는다

// Celeste의 조작 수치(320×180 화면 기준)를 960×540에 맞춰 3배로 키운 값. 단위는 px, 초.
const RUN_SPEED = 270;
const RUN_ACCEL = 3000;
const OVERSPEED_DECEL = 1200; // 최고 속도를 넘었을 때 줄어드는 정도
const AIR_CONTROL = 0.65;
const JUMP_SPEED = 315;
const JUMP_BOOST = 120; // 달리면서 점프할 때 더해지는 수평 속도
const JUMP_HOLD_TIME = 0.3; // 점프를 누르고 있으면 상승이 유지되는 시간. 톡 누르면 45px쯤, 꾹 누르면 140px쯤 뛴다
const COYOTE_TIME = 0.1; // 발판에서 떨어진 직후에도 점프할 수 있는 시간
const APEX_SPEED = 120; // 정점 부근에서 점프를 누르고 있으면 중력 절반
const JUMP_PULL = 1150; // 뛰어서 건널 때의 가장 약한 중력(px/s²). 블랙홀에서 멀어져도 점프가 둥둥 뜨지 않는다
const MAX_FALL = 480;
// 잔해를 들고 다이빙하면 떨어진 높이만큼 최고 낙하 속도가 올라간다.
const DIVE_GAIN = 1; // 1px 떨어질 때마다 늘어나는 속도(px/s)
const DIVE_MAX_FALL = 880;

export const JUMP_BUFFER_TIME = 0.1; // 착지 직전에 누른 점프를 기억하는 시간

export const STEP = 1 / 60;
export const BODY_WIDTH = 24;
export const BODY_HEIGHT = 33;

const approach = (value, target, step) =>
  value < target ? Math.min(value + step, target) : Math.max(value - step, target);

// 몸이 받는 중력. 부스터나 중력건으로 날아가는 동안은 블랙홀의 끌림 그대로다.
const pullOn = (body, holeSize) => {
  const pull = blackHolePull(holeSize, centerRadius(body));
  return body.launched || body.flung || body.glide != null ? pull : Math.max(pull, JUMP_PULL);
};

export const centerRadius = (body) => body.radius + BODY_HEIGHT / 2;

// input: { direction: -1 | 0 | 1, jumpHeld }
// ahead: 궤적을 미리 그릴 때, 지금부터 지난 시간(초). 발판이 그만큼 움직인 것으로 본다
export function stepBody(body, dt, holeSize, input, ahead = 0) {
  ride(body);
  control(body, dt, pullOn(body, holeSize), input);
  move(body, dt, ahead);
}

// 블랙홀 반대 방향으로 튀어 나간다.
export function launchBody(body, speed) {
  body.fallSpeed = -speed;
  body.speedAround += body.carry;
  body.carry = 0;
  body.peak = body.radius;
  body.grounded = false;
  body.launched = true;
  body.coyote = 0;
  body.jumpBuffer = 0;
  body.jumpHold = 0;
}

// 움직이는 발판 위에 서 있으면 함께 움직인다.
function ride(body) {
  if (!body.grounded || !body.standingOn) return;
  const { moved, drift } = body.standingOn;
  body.carry = drift;
  body.angleAround += moved.angle;
  body.radius += moved.radius;
}

function control(body, dt, gravity, { direction, jumpHeld }) {
  body.coyote = body.grounded ? COYOTE_TIME : body.coyote - dt;
  body.jumpBuffer -= dt;
  body.jumpHold -= dt;

  const runSpeed = RUN_SPEED * (body.crouching && body.grounded ? CROUCH_PACE : 1);
  const overspeed = direction !== 0 && body.speedAround * direction > runSpeed;
  const accel = (overspeed ? OVERSPEED_DECEL : RUN_ACCEL) * (body.grounded ? 1 : AIR_CONTROL);
  const gliding = body.glide != null;
  const coasting = gliding || (body.flung && (direction === 0 || overspeed));
  if (!coasting) body.speedAround = approach(body.speedAround, direction * runSpeed, accel * dt);

  // 부스터와 점프가 같은 키라서, 누른 채 날아가도 궤적이 달라지지 않게 한다.
  const nearApex = jumpHeld && !body.launched && Math.abs(body.fallSpeed) < APEX_SPEED;
  const drop = body.peak - body.radius;
  const maxFall = body.diving ? Math.min(MAX_FALL + drop * DIVE_GAIN, DIVE_MAX_FALL) : MAX_FALL;
  const pull = gravity * (gliding ? body.glide : nearApex ? 0.5 : 1);
  body.fallSpeed = Math.min(body.fallSpeed + pull * dt, maxFall);

  if (body.jumpBuffer > 0 && body.coyote > 0) {
    body.thrust = body.standingOn?.thrust ?? 1;
    if (body.grounded) body.standingOn.jumpedOff();
    body.jumpBuffer = 0;
    body.coyote = 0;
    body.jumpHold = JUMP_HOLD_TIME;
    body.speedAround += direction * JUMP_BOOST;
    body.fallSpeed = -JUMP_SPEED * body.thrust;
  } else if (body.jumpHold > 0) {
    if (jumpHeld) body.fallSpeed = -JUMP_SPEED * body.thrust;
    else body.jumpHold = 0;
  }
}

function move(body, dt, ahead) {
  const before = body.radius;
  const carry = body.grounded ? 0 : body.carry; // 땅에서는 ride가 이미 옮겼다
  body.angleAround += ((body.speedAround + carry) * dt) / body.radius;
  body.radius -= body.fallSpeed * dt;
  body.peak = Math.max(body.peak, body.radius);
  body.grounded = false;
  if (body.fallSpeed < 0) return;

  // 발판은 위에서 내려올 때만 밟힌다. 아래에서는 뚫고 올라간다.
  for (const platform of PLATFORMS) {
    // 올라오는 발판이 발을 지나친 때도 밟은 것으로 친다.
    const crossed = before >= Math.min(platform.radiusBefore, platform.radius) && body.radius <= platform.radius;
    if (crossed && isOver(platform, body.angleAround, BODY_WIDTH / 2, ahead)) {
      body.radius = platform.radius;
      body.peak = platform.radius;
      body.fallSpeed = 0;
      body.grounded = true;
      body.launched = false;
      body.flung = false;
      body.standingOn = platform;
      return;
    }
  }
}

// 바로 아래(블랙홀 쪽)에 발판이 있는지
export function hasPlatformBelow(body) {
  return PLATFORMS.some(
    (platform) => platform.radius <= body.radius && isOver(platform, body.angleAround, BODY_WIDTH / 2),
  );
}

// 지금 점프 키를 누르면 부스터가 아니라 점프가 되어야 하는지: 발판을 막 벗어났거나 곧 착지한다.
export function jumpComesFirst(body, holeSize) {
  if (body.grounded || body.coyote > 0) return true;
  const gravity = pullOn(body, holeSize);
  const time = JUMP_BUFFER_TIME;
  const soon = body.radius - body.fallSpeed * time - (gravity * time ** 2) / 2;
  return PLATFORMS.some(
    (platform) =>
      platform.radius <= body.radius &&
      platform.radius >= soon &&
      isOver(platform, body.angleAround, BODY_WIDTH / 2),
  );
}
