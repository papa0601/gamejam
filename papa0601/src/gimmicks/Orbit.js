import * as Phaser from 'phaser';
import { ORBITS } from '../rings.js';
import { ORBIT_FALLOFF, ORBIT_SPEED, ORBIT_WARN } from './tuning.js';

const RAIL_COLOR = 0xffd98a;
const LEAVE_COLOR = 0xff7a66; // 곧 레일 끝에서 사라진다
const RAIL_DEPTH = 20; // 발판 윗면에서 레일까지(px)
const TIE_EVERY = 46; // 레일 눈금의 간격(px)
const SEEN = 1.7; // 주인공에게서 이 각도 안에 있는 레일만 그린다(rad)
const { Wrap } = Phaser.Math.Angle;

// 그 높이의 궤도가 도는 빠르기(px/s). 블랙홀에 가까울수록 빠르다.
const speedAt = (radius) => ORBIT_SPEED * (700 / radius) ** ORBIT_FALLOFF;

// 고정 궤도 발판. 레일을 따라 일정한 속도로 오른쪽으로 돌고, 레일 끝에서 사라졌다가 처음에서 다시 나온다.
// 간격이 일정해서 기다리면 늘 다음 발판이 온다. 중력건으로는 잡히지 않는다.
export class Orbits {
  // world: 원점이 블랙홀 중심인 컨테이너. 발판보다 먼저 만들어야 레일이 발판 뒤에 그려진다
  constructor(scene, world) {
    this.art = scene.add.graphics();
    world.add(this.art);
    for (const orbit of ORBITS) {
      orbit.speed = speedAt(orbit.radius) * orbit.rush;
      orbit.cars.forEach((car, i) => {
        car.drift = orbit.speed;
        car.path = (ahead) => this.angleAt(orbit, i, this.time + ahead);
      });
    }
    this.reset();
  }

  reset() {
    this.time = 0;
  }

  // 레일 처음에서 발판 왼쪽 끝까지(px)
  along({ speed, every, cars }, i, time) {
    return (i * every + speed * time) % (cars.length * every);
  }

  angleAt(orbit, i, time) {
    return orbit.start + (this.along(orbit, i, time) + orbit.long / 2) / orbit.radius;
  }

  // 발판들이 움직이기 전에 물리 스텝마다 부른다.
  step(dt) {
    const before = this.time;
    this.time += dt;
    for (const orbit of ORBITS) {
      orbit.cars.forEach((car, i) => {
        const restarted = this.along(orbit, i, this.time) < this.along(orbit, i, before);
        car.moveTo(this.angleAt(orbit, i, this.time));
        if (restarted) car.moved.angle = 0; // 위에 선 주인공은 레일 끝에 남는다
      });
    }
  }

  draw(player, zoom) {
    const { art } = this;
    art.clear();
    for (const orbit of ORBITS) {
      const cars = orbit.cars.filter((car) => car.radius !== Infinity && car.collapsing === 0);
      const middle = orbit.start + orbit.length / 2 / orbit.radius;
      if (cars.length === 0 || Math.abs(Wrap(middle - player.angleAround)) > SEEN) continue;
      this.drawRail(orbit, zoom);
      for (const car of cars) this.drawClamps(orbit, car, orbit.cars.indexOf(car), zoom);
    }
  }

  // 희미한 궤도선. 눈금은 발판과 같은 빠르기로 흐른다.
  drawRail({ start, length, radius, speed }, zoom) {
    const { art } = this;
    const rail = radius - RAIL_DEPTH;
    const at = (x) => start + x / radius - Math.PI / 2;
    art.lineStyle(2 / zoom, RAIL_COLOR, 0.38).beginPath().arc(0, 0, rail, at(0), at(length)).strokePath();
    for (let x = (speed * this.time) % TIE_EVERY; x < length; x += TIE_EVERY) this.mark(at(x), rail - 5, rail + 5, 1.5 / zoom, RAIL_COLOR, 0.3);
    for (const x of [0, length]) this.mark(at(x), rail - 12, rail + 12, 3 / zoom, RAIL_COLOR, 0.6);
  }

  // 발판을 레일에 문 집게. 곧 사라질 발판은 깜빡인다.
  drawClamps(orbit, car, i, zoom) {
    const left = (orbit.cars.length * orbit.every - this.along(orbit, i, this.time)) / orbit.speed;
    const leaving = left < ORBIT_WARN;
    const color = leaving ? LEAVE_COLOR : RAIL_COLOR;
    const blink = leaving ? 0.35 + 0.65 * Math.sin((ORBIT_WARN - left) * 16) ** 2 : 1;
    const half = car.length / 2;
    const at = (x) => car.angle + x / car.radius - Math.PI / 2;
    for (const x of [-half * 0.6, half * 0.6]) {
      this.mark(at(x), car.radius - RAIL_DEPTH - 5, car.radius - 4, 7, color, 0.9 * blink);
      this.mark(at(x - 8), car.radius - RAIL_DEPTH, car.radius - RAIL_DEPTH + 4, 9, color, 0.9 * blink);
      this.mark(at(x + 8), car.radius - RAIL_DEPTH, car.radius - RAIL_DEPTH + 4, 9, color, 0.9 * blink);
    }
    this.art.lineStyle(3, color, 0.85 * blink).beginPath().arc(0, 0, car.radius + 2, at(-half), at(half)).strokePath();
  }

  // 중심에서 뻗는 방향의 짧은 선. angle은 Phaser의 각도(오른쪽이 0)
  mark(angle, from, to, width, color, alpha) {
    const [x, y] = [Math.cos(angle), Math.sin(angle)];
    this.art.lineStyle(width, color, alpha).lineBetween(x * from, y * from, x * to, y * to);
  }
}
