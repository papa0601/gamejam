import * as Phaser from 'phaser';
import { ORBITS } from '../rings.js';
import { ORBIT_FALLOFF, ORBIT_RISE, ORBIT_SPEED, ORBIT_WARN } from './tuning.js';

const GLOW = 0xffd98a;
const LEAVE = 0xff7a66; // 곧 뒤로 돌아간다
const BACK = 0x6f7fa8;
const DUST = 90; // 고리 하나에 흐르는 먼지의 수
const SEEN = 1.7; // 주인공에게서 이 각도 안에 있는 고리만 그린다(rad)
const { Wrap } = Phaser.Math.Angle;
const TAU = Math.PI * 2;

// 그 높이의 고리가 도는 빠르기(px/s). 블랙홀에 가까울수록 빠르다.
const speedAt = (radius) => ORBIT_SPEED * (700 / radius) ** ORBIT_FALLOFF;

// 파편 고리: 화면 깊이 방향의 축을 두고 도는 파편들. 앞쪽 절반은 오른쪽으로 지나가며 밟을 수 있고,
// 끝에서 뒤로 돌아가 작고 어둡게 되돌아온다. 뒤에 있는 동안에는 밟히지도 잡히지도 않는다.
// 고리 위의 자리 turn(rad): 0 = 맨 앞 가운데, ±π/2 = 양 끝, π = 맨 뒤 가운데
export class Orbits {
  // world: 원점이 블랙홀 중심인 컨테이너. 발판보다 먼저 만들어야 고리가 발판 뒤에 그려진다
  constructor(scene, world) {
    this.art = scene.add.graphics();
    world.add(this.art);
    for (const orbit of ORBITS) {
      orbit.spin = (Math.PI * speedAt(orbit.radius) * orbit.rush) / orbit.span; // 도는 빠르기(rad/s). 앞을 지나는 평균 빠르기가 speedAt이 된다
      orbit.cars.forEach((car, i) => {
        const turn = (ahead) => this.turn(orbit, i, this.time + ahead);
        car.path = (ahead) => this.angleAt(orbit, turn(ahead));
        car.behindIn = (ahead) => Math.cos(turn(ahead)) < 0;
      });
      orbit.dust = Array.from({ length: DUST }, () => ({ turn: Math.random() * TAU, off: Math.random() ** 2 * 26 - 8, size: 1 + Math.random() * 2.2 }));
    }
    this.reset();
  }

  reset() {
    this.time = 0;
    for (const orbit of ORBITS) this.place(orbit);
  }

  turn({ spin, cars }, i, time) {
    return Phaser.Math.Wrap(spin * time + (i * TAU) / cars.length, -Math.PI, Math.PI);
  }

  angleAt({ middle, span, radius }, turn) {
    return middle + (Math.sin(turn) * span) / 2 / radius;
  }

  place(orbit) {
    orbit.cars.forEach((car, i) => {
      const turn = this.turn(orbit, i, this.time);
      const { spin, span } = orbit;
      car.moveTo(this.angleAt(orbit, turn));
      car.behind = Math.cos(turn) < 0;
      car.depth = Math.max(0, -Math.cos(turn)); // 뒤로 물러난 정도(0~1)
      car.drift = car.behind ? 0 : (spin * span * Math.cos(turn)) / 2;
      car.leaving = (Math.PI / 2 - turn) / spin; // 뒤로 돌아갈 때까지 남은 시간(초)
    });
  }

  // 발판들이 움직이기 전에 물리 스텝마다 부른다.
  step(dt) {
    this.time += dt;
    for (const orbit of ORBITS) this.place(orbit);
  }

  draw(player, zoom) {
    const { art } = this;
    art.clear();
    for (const orbit of ORBITS) {
      const cars = orbit.cars.filter((car) => car.radius !== Infinity && car.collapsing === 0);
      if (cars.length === 0 || Math.abs(Wrap(orbit.middle - player.angleAround)) > SEEN) continue;
      this.drawRing(orbit, zoom);
      for (const car of cars) if (!car.behind) this.drawEdge(car);
    }
  }

  // 고리 위의 자리 → 세상 좌표. out = 고리에서 바깥으로 벗어난 거리(px)
  spot(orbit, turn, out = 0) {
    const angle = this.angleAt({ ...orbit, span: orbit.span + orbit.long }, turn);
    const radius = orbit.radius - 12 + out + ORBIT_RISE * Math.max(0, -Math.cos(turn));
    return { x: Math.sin(angle) * radius, y: -Math.cos(angle) * radius };
  }

  // 기울어진 고리와 그 위를 같은 빠르기로 흐르는 먼지. 앞은 밝고 크고, 뒤는 어둡고 작다.
  drawRing(orbit, zoom) {
    const { art } = this;
    const half = (from) => Array.from({ length: 33 }, (_, i) => this.spot(orbit, from + (i / 32) * Math.PI));
    art.lineStyle(1.5 / zoom, BACK, 0.35).strokePoints(half(Math.PI / 2));
    art.lineStyle(2 / zoom, GLOW, 0.22).strokePoints(half(-Math.PI / 2));
    for (const { turn, off, size } of orbit.dust) {
      const now = turn + orbit.spin * this.time;
      const near = (1 + Math.cos(now)) / 2;
      const { x, y } = this.spot(orbit, now, off);
      art.fillStyle(near > 0.5 ? GLOW : BACK, 0.2 + 0.5 * near).fillCircle(x, y, size * (0.6 + 0.7 * near));
    }
  }

  // 밟을 수 있는 파편의 윗면. 앞으로 나오면서 켜지고, 뒤로 돌아가기 전에 깜빡인다.
  drawEdge(car) {
    const leaving = car.leaving < ORBIT_WARN;
    const blink = leaving ? 0.35 + 0.65 * Math.sin((ORBIT_WARN - car.leaving) * 14) ** 2 : 1;
    const half = car.length / 2 / car.radius;
    const from = car.angle - Math.PI / 2 - half;
    this.art.lineStyle(9, leaving ? LEAVE : GLOW, 0.16 * blink).beginPath().arc(0, 0, car.radius + 1, from, from + half * 2).strokePath();
    this.art.lineStyle(3, leaving ? LEAVE : GLOW, 0.9 * blink).beginPath().arc(0, 0, car.radius + 2, from, from + half * 2).strokePath();
  }
}
