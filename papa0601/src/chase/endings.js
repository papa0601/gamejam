// 마지막 발판에서 갈라지는 출구와 결말. 마지막 하나는 관측실의 기록을 찾아야 열린다. 어느 쪽으로 뛰느냐로 정해진다.
//   exit = rings.js의 발판 이름, color = 출구의 빛, lines = 끝 화면의 글
export const ENDINGS = [
  {
    exit: 'exitHome', // 바깥쪽(위)
    name: 'L2 귀환',
    color: 0x4fd8ee,
    lines: '구조대가 당신을 기지로 데려갔다.\n보고서에는 ‘설비 노후화’라고만 적혔다.',
  },
  {
    exit: 'exitAhead', // 도는 방향 앞쪽(오른쪽)
    name: 'L4 조우',
    color: 0xc08cff,
    lines: '시간을 쥔 자들이 문 앞에서 기다리고 있었다.\n비어 있는 관리자의 의자가 당신을 향해 있다.',
  },
  {
    exit: 'exitBehind', // 도는 방향 뒤쪽(왼쪽)
    name: 'L5 종결',
    color: 0x4fe0a0,
    lines: '당신은 블랙박스 원본을 터뜨렸다.\n이번에는 아무것도 되풀이되지 않는다.',
  },
  {
    exit: 'exitFar', // 왼쪽 위
    name: 'L3 이탈',
    color: 0xffc46b,
    lines: '아무도 보지 않는 그늘에 낡은 배 한 척이 있었다.\n당신은 기록을 싣고, 누구의 것도 아닌 곳으로 떠났다.',
  },
];
