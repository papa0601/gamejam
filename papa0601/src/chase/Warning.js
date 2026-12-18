const RED = 0xff3b2e;
const DASHES = 48; // 부풀어 오를 자리를 그리는 점선의 수(화면에 보이는 호만큼)
const DASH_SPAN = 1.6; // 점선을 그리는 범위(rad)
const CLOSE_GAP = 330; // 블랙홀이 이만큼 가까우면 화면 가장자리가 붉어지기 시작한다(px)
const EDGE = 90; // 붉은 가장자리의 폭(px)

// 추격의 경고. 부풀기 전에는 어디까지 차오를지 점선과 화살표로 보여 주고,
// 쫓기는 동안에는 블랙홀이 가까울수록 화면 가장자리가 붉게 뛴다.
export class Warning {
  constructor(scene) {
    this.scene = scene;
    this.lines = scene.add.graphics();
    this.edges = scene.add.graphics().setDepth(800);
  }

  draw(chase, player, view, project) {
    const { lines } = this;
    lines.clear();
    const now = this.scene.time.now / 1000;
    const blink = 0.5 + 0.5 * Math.sin(now * 11);
    if (chase.swelling) this.drawReach(chase, view, project, now, blink);

    const gap = player.centerRadius - chase.size;
    const close = chase.active && player.alive ? Math.max(0, 1 - gap / CLOSE_GAP) : 0;
    this.drawEdges(chase.warning > 0 ? 0.35 + 0.45 * blink : close * (0.35 + 0.35 * blink));
  }

  drawReach(chase, view, project, now, blink) {
    const { lines } = this;
    const at = (i) => view.angle + ((i + 0.5) / DASHES - 0.5) * DASH_SPAN;
    const half = (DASH_SPAN / DASHES) * 0.3;
    lines.lineStyle(4, RED, 0.45 + 0.55 * blink);
    for (let i = 0; i < DASHES; i++) {
      const [from, to] = [project(at(i) - half, chase.swellTo), project(at(i) + half, chase.swellTo)];
      lines.lineBetween(from.x, from.y, to.x, to.y);
    }
    // 블랙홀 표면에서 점선까지 올라가는 화살표
    const climb = (now * 0.9) % 1;
    const radius = chase.size + (chase.swellTo - chase.size) * climb;
    lines.lineStyle(5, RED, Math.sin(climb * Math.PI));
    for (let i = 3; i < DASHES; i += 6) {
      const tip = project(at(i), radius + 22);
      for (const side of [-1, 1]) {
        const foot = project(at(i) + (side * 26) / radius, radius);
        lines.lineBetween(foot.x, foot.y, tip.x, tip.y);
      }
    }
  }

  drawEdges(strength) {
    const { edges } = this;
    const { width, height } = this.scene.scale;
    edges.clear();
    if (strength <= 0) return;
    const a = strength * 0.75;
    edges.fillGradientStyle(RED, RED, RED, RED, 0, 0, a, a).fillRect(0, height - EDGE, width, EDGE);
    edges.fillGradientStyle(RED, RED, RED, RED, a, 0, a, 0).fillRect(0, 0, EDGE, height);
    edges.fillGradientStyle(RED, RED, RED, RED, 0, a, 0, a).fillRect(width - EDGE, 0, EDGE, height);
  }
}
