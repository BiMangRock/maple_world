// ---------- 튜토리얼 ----------
// build_ui.cjs 에서 Toast 바로 앞에 넣는다. 그 파일의 sp, box, tx, btn, push, mon, fade 를 쓴다
// 부모인 Tutorial 은 늘 켜져 있고, 안쪽 조각을 CardTutorial.mlua 가 켜고 끈다
{ // 이름이 다른 조각과 겹치지 않게 묶는다
const TUT = { roger: '246c6cea7fb44becad8bb93b0d1c73f5', hand: '3930c5d2e85b4bff8467aada64fda7f5', grab: '1ea1b81aa7a24f8c8d251ce809a7b723',
  village: '705e11152f9e4a5a9d50fad4f776b1bf', flower: '31dedf93878a421085ebca151e30e782', shroom: 'a95cfed2c8fe4d2cb64cbb62db051f92', slime: '8694d91526334f22b26d0ed3be75a6c1' };
// 색은 게임 전체 디자인(ui-design/kit_book.cjs)과 같다. 바깥의 옛 색과 옛 단추 대신 이 블록 안의 것을 쓴다
const SKY = '#8FD8F0', GRASS = '#86C940', CREAM = '#FFF6DF', EDGE = '#4A2C17', INK = EDGE;
const ORANGE = ['#FF9440', '#D9641A'], GO = ['#7CC93A', '#4E8F1C'], TAN = ['#D9B98C', '#AC875A'], SEA = ['#38A9F0', '#1B76BD']; // [앞면, 아래쪽 옆면]
const outl = { outline: true, outline_color: EDGE, outline_width: 0.25, face_dilate: 0.25 };
// 모서리를 r 만큼 둥글린 판. 크기가 조금씩 다른 기본 판을 겹쳐서 만든다. 파일에 적은 UIScale 과 회전은 메이커가 읽지 않으니 쓰지 않는다
const side = (n, t, x, y, w, h, size) => { // 왼쪽 맞춤 글. 세로는 가운데에 둔다
  tx(n, t, x, y, w, h, size, { color: INK, alignment: 'left' });
  b.patchComponent(n, 'MOD.Core.TextGUIRendererComponent', { VerticalAlignment: 512 });
};
const R0 = 6; // 기본 판의 모서리 반지름(어림값)
const soft = (n, x, y, w, h, color, r, o = {}) => {
  const d = Math.max(0, Math.min(r, h / 2, w / 2) - R0), N = Math.ceil(d * Math.PI / 2 / 7);
  const cut = i => [w - 2 * d * (1 - Math.cos(i / N * Math.PI / 2)), h - 2 * d * (1 - Math.sin(i / N * Math.PI / 2))].map(Math.round);
  if (!N) return box(n, x, y, w, h, color, 1, o);
  box(n, x, y, ...cut(0), color, 1, o);
  for (let i = 1; i <= N; i++) box(`${n}/R${i}`, 0, 0, ...cut(i), color, 1, o);
};
const page = (n, x, y, w, h, inner) => { // 그림책 한 장: 밤색 선, 흰 테두리, 속지. 뒤쪽 누르기를 막는다
  soft(n + 'Edge', x, y, w, h, EDGE, 30, { raycast: true });
  soft(n + 'White', x, y, w - 14, h - 14, W, 24);
  soft(n + 'Inner', x, y, w - 38, h - 38, inner, 14);
};
const face = (n, x, y, w, h, [front, side], r) => { // 아래쪽에 옆면이 보이는 도톰한 판. 제목표와 단추가 같이 쓴다
  const lip = Math.min(8, h * 0.1);
  soft(n + 'Edge', x, y, w, h, EDGE, r);
  soft(n + 'Side', x, y, w - 8, h - 8, side, r - 4);
  soft(n + 'Front', x, y + lip / 2, w - 8, h - 8 - lip, front, r - 4);
  box(n + 'Gloss', x, y + h / 2 - 5 - h * 0.07, w - h * 0.7, Math.max(3, h * 0.05), W, 0.55);
};
const pill = (n, x, y, w, h, text, size, r = h / 2) => { // 주황색 제목표
  face(n, x, y, w, h, ORANGE, r);
  tx(n, text, x, y + 2, w - 30, h - 8, size, { bold: true, ...outl });
};
const push = (n, x, y, w, h, label, size, color) => { // 단추. 누르는 곳은 투명하고 그 안에 판을 그린다
  btn(n, x, y, w, h, clear);
  face(n + '/', 0, 0, w, h, color, h > 60 ? 20 : 12);
  tx(n + '/Label', label, 0, 3, w - 16, h - 8, size, { bold: true, ...outl });
};
const cloud = (n, x, y, k) => { soft(n + 'A', x, y, 170 * k, 44 * k, '#E9F7FC', 22); soft(n + 'B', x - 10 * k, y + 22 * k, 90 * k, 44 * k, '#E9F7FC', 22); };
const roger = (n, x, y, k) => sp(n, x, y + 36 * k, 56 * k, 72 * k, { image_ruid: TUT.roger }); // x, y 는 발밑이다
const town = (n, w, top, line, k) => { // 헤네시스 풍경. 속지 위쪽 top 부터 땅 끝 line 까지, 그 아래는 크림색 종이
  cloud(n + '/Cloud1', -w / 2 + 140, top - 62, 1);
  cloud(n + '/Cloud2', w / 2 - 140, top - 80, 0.9);
  sp(n + '/Village', w / 2 - 22 - 320 * k, line + 42 + 170 * k, 640 * k, 341 * k, { image_ruid: TUT.village });
  box(n + '/Ground', 0, line + 21, w, 46, GRASS);
  box(n + '/GroundTop', 0, line + 42, w, 10, '#A9E05A');
  sp(n + '/Flower', -w / 2 + 48, line + 50, 72, 102, { image_ruid: TUT.flower });
  mon(n + '/Shroom', w / 2 - 645 * k, line + 12, 96, 90, { image_ruid: TUT.shroom });
  mon(n + '/Slime', w / 2 - 74, line + 12, 108, 78, { image_ruid: TUT.slime });
  box(n + '/Line', 0, line, w, 6, EDGE);
};
b.empty('Tutorial', { rect_size: [1920, 1080] });
btn('Tutorial/Veil', 0, 0, 3200, 1800, { ...clear, enable: false }); // 읽는 동안 어디를 눌러도 넘어간다
b.empty('Tutorial/Dim', { rect_size: [1920, 1080], enable: false });
for (const s of 'TBLR') box('Tutorial/Dim/' + s, 0, 0, 100, 100, '#000000', 0.55);
for (const f of ['F1', 'F2']) {
  b.empty('Tutorial/' + f, { rect_size: [100, 100], enable: false }); fade('Tutorial/' + f);
  for (const [part, color] of [['Edge', EDGE], ['Line', GOLD]]) for (const s of 'TBLR') box(`Tutorial/${f}/${part}${s}`, 0, 0, 100, 8, color);
}
// 말풍선. 왼쪽은 로저 액자, 오른쪽은 꼬리가 달린 풍선이다. CardTutorial 이 이 800 x 230 을 재서 놓을 자리를 고른다
b.empty('Tutorial/Bubble', { rect_size: [800, 230], enable: false });
page('Tutorial/Bubble/Photo', -324, 8, 152, 200, SKY);
box('Tutorial/Bubble/PhotoGrass', -324, -61, 114, 24, GRASS);
roger('Tutorial/Bubble/Roger', -321, -64, 1.85);
pill('Tutorial/Bubble/RogerName', -324, -92, 112, 40, '로저', 23);
// 왼쪽을 보는 꼬리. 길이가 다른 판을 겹친다. 오른쪽 끝은 풍선 안에 숨는다
const tail = (n, tip, size, color) => { for (let i = 0; i < 6; i++) { const w = -200 - tip - i * 4; box(n + i, tip + i * 4 + w / 2, 0, w, size + i * 7, color); } };
tail('Tutorial/Bubble/TailEdge', -260, 14, EDGE);
soft('Tutorial/Bubble/PaperEdge', 82, -11, 636, 208, EDGE, 30, { raycast: true });
soft('Tutorial/Bubble/PaperWhite', 82, -11, 622, 194, W, 24);
tail('Tutorial/Bubble/Tail', -250, 6, W);
soft('Tutorial/Bubble/Paper', 82, -11, 602, 174, CREAM, 14);
pill('Tutorial/Bubble/Title', -24, 88, 384, 54, '', 29);
side('Tutorial/Bubble/Text', '', 87, 4, 580, 112, 28);
for (let i = 1; i <= 18; i++) { // 단계 수만큼 점을 찍는다. 지난 단계의 점은 CardTutorial 이 On 을 켠다
  box('Tutorial/Bubble/Dot' + i, -198 + (i - 1) * 13, -80, 10, 10, '#E8D9B5'); box(`Tutorial/Bubble/Dot${i}/On`, 0, 0, 10, 10, ORANGE[0], 1, { enable: false });
}
tx('Tutorial/Bubble/Tap', '아무 데나 눌러 봐!', 138, -80, 200, 32, 22, { color: '#1D6FC2', bold: true });
push('Tutorial/Bubble/Skip', 308, -77, 130, 38, '건너뛰기', 20, TAN);
sp('Tutorial/Hand', 0, 0, 72, 84, { image_ruid: TUT.hand, enable: false });
sp('Tutorial/Grab', 0, 0, 78, 72, { image_ruid: TUT.grab, enable: false });
// 처음 온 사람에게 묻는 창
b.empty('Tutorial/Ask', { rect_size: [1920, 1080], enable: false });
box('Tutorial/Ask/Dim', 0, 0, 3200, 1800, '#000000', 0.65, { raycast: true });
page('Tutorial/Ask/', 0, 0, 1040, 690, SKY);
soft('Tutorial/Ask/Cream', 0, -195, 1002, 262, CREAM, 14);
box('Tutorial/Ask/CreamTop', 0, -90, 1002, 54, CREAM);
b.empty('Tutorial/Ask/Town', { rect_size: [1002, 652] });
town('Tutorial/Ask/Town', 1002, 326, -64, 1);
roger('Tutorial/Ask/Roger', -312, -54, 3.85);
pill('Tutorial/Ask/Title', 0, -70, 620, 78, '', 42);
tx('Tutorial/Ask/Text', '', 0, -161, 940, 90, 31, { color: INK }); // 제목과 글은 CardTutorial 이 채운다
push('Tutorial/Ask/Yes', -285, -264, 350, 96, '좋아, 해 볼래!', 40, GO);
push('Tutorial/Ask/Book', 50, -264, 280, 96, '키워드 책', 36, SEA);
push('Tutorial/Ask/No', 315, -264, 210, 96, '나중에', 34, TAN);
// 마치는 화면
b.empty('Tutorial/Finish', { rect_size: [1920, 1080], enable: false });
box('Tutorial/Finish/Dim', 0, 0, 3200, 1800, '#000000', 0.75, { raycast: true });
page('Tutorial/Finish/', 0, 0, 1160, 860, SKY);
soft('Tutorial/Finish/Cream', 0, -119, 1122, 584, CREAM, 14);
box('Tutorial/Finish/CreamTop', 0, 148, 1122, 50, CREAM);
b.empty('Tutorial/Finish/Town', { rect_size: [1122, 822] });
town('Tutorial/Finish/Town', 1122, 411, 173, 0.58);
roger('Tutorial/Finish/Roger', -360, 183, 2.9);
pill('Tutorial/Finish/Title', 0, 166, 640, 84, '이겼다! 너 소질 있는데?', 46);
[['MP', '내 턴마다 한 칸씩 늘고 꽉 채워져'], ['등장', '손에서 낼 때 펑!'], ['드롭', '쓰러질 때 펑!'],
  ['파티', '같은 종족 친구가 내 전장에 있으면 발동해'], ['길막기', '이 녀석부터 때려야 해'], ['보호막', '처음 맞는 한 대는 막아 줘'],
  ['신속', '나오자마자 적 몬스터를 때릴 수 있어']].forEach(([k, v], i) => {
  const y = 90 - i * 50, p = 'Tutorial/Finish/K' + (i + 1);
  face(p, -350, y, 140, 44, ORANGE, 18);
  tx(p, k, -350, y + 1, 132, 38, 25, { bold: true, ...outl });
  side('Tutorial/Finish/V' + (i + 1), v, 90, y, 680, 46, 29);
});
push('Tutorial/Finish/Again', -350, -322, 260, 100, '한 번 더!', 36, TAN);
push('Tutorial/Finish/Book', -40, -322, 320, 100, '키워드 책 보기', 36, SEA);
push('Tutorial/Finish/Go', 315, -322, 350, 100, '진짜 대전 가자!', 36, GO);
// 키워드 책. 갈래 단추 넷과 줄 여덟 개만 있고, 글은 CardTutorial 의 Pages 가 채운다
b.empty('Tutorial/Book', { rect_size: [1920, 1080], enable: false });
box('Tutorial/Book/Dim', 0, 0, 3200, 1800, '#000000', 0.75, { raycast: true });
page('Tutorial/Book/', 0, 0, 1240, 980, SKY);
soft('Tutorial/Book/Cream', 0, -96, 1202, 750, CREAM, 14);
box('Tutorial/Book/CreamTop', 0, 254, 1202, 50, CREAM);
b.empty('Tutorial/Book/Town', { rect_size: [1202, 942] });
town('Tutorial/Book/Town', 1202, 471, 279, 0.45);
roger('Tutorial/Book/Roger', -420, 289, 2.4);
soft('Tutorial/Book/SayEdge', -50, 396, 560, 76, EDGE, 22);
soft('Tutorial/Book/SayWhite', -50, 396, 548, 64, W, 18);
tx('Tutorial/Book/Say', '', -50, 396, 530, 60, 26, { color: INK });
pill('Tutorial/Book/Title', 0, 276, 420, 76, '키워드 책', 42);
for (let i = 1; i <= 4; i++) {
  const p = 'Tutorial/Book/T' + i, x = (i - 2.5) * 284;
  push(p, x, 192, 268, 62, '', 28, TAN);
  b.empty('Tutorial/Book/On' + i, { pos: [x, 192], rect_size: [268, 62], enable: false }); // 펼친 갈래. 누르는 단추 위에 덮는다
  face(`Tutorial/Book/On${i}/`, 0, 0, 268, 62, ORANGE, 20);
  tx(`Tutorial/Book/On${i}/Label`, '', 0, 3, 252, 54, 28, { bold: true, ...outl });
}
for (let i = 1; i <= 8; i++) {
  const p = 'Tutorial/Book/L' + i;
  b.empty(p, { pos: [0, 126 - (i - 1) * 62], rect_size: [1140, 60] });
  face(p + '/', -475, 0, 184, 46, ORANGE, 18);
  tx(p + '/Name', '', -475, 1, 176, 40, 25, { bold: true, ...outl });
  side(p + '/Text', '', 100, 0, 920, 62, 25);
}
push('Tutorial/Book/Close', 0, -410, 320, 88, '덮기', 38, GO);
}
