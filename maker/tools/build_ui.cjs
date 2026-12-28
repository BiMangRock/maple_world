// ui/CardGame.ui 를 만든다: node tools/build_ui.cjs <msw-ui-system 폴더> <월드 폴더(out)>
const path = require('path');
const [, , SKILL, OUT] = process.argv;
const { UIBuilder } = require(path.join(SKILL, 'scripts/msw_ui_builder.cjs'));
const R = require('../../resources/ui_ruid.json');
const NPC = { me: '1ed87b7a7e794b96b2e69b35b2b6d2dd', foe: 'fb911e3df47b4b54997950df0726285a' };
// 길막기 방패, 화살표 머리와 마디, 과녁, 발판 빛, 얼음
const X = { shield: '7ea9d32c92c64351b90a9b9cf84c5072', head: '6ba597c0a1c14918b3a37c1f2d0fdaa2', link: '9707bca57629476eba3703f297645027', aim: '1aee4d37e09347b9aeb88b1bb3a4aa72', ring: 'aeae1954ae994e00861b14469a551104', ice: 'fc4f90ee446f49c8b6ac6bff6702af3c' };
const W = '#FFFFFF', EDGE = '#3A2112', WOOD = '#A5652B', PAPER = '#FBEBC8', INK = '#3A2112', GOLD = '#FFD23F', GREEN = '#6DB32B', BLUE = '#2F86DB', NIGHT = '#24160D';
const b = new UIBuilder('CardGame', 3, true);
b.patchComponent('/', 'MOD.Core.UIGroupComponent', { GroupOrder: 5, GroupType: 2 });
const sp = (n, x, y, w, h, o = {}) => b.sprite(n, { pos: [x, y], rect_size: [w, h], color: W, sprite_type: 0, ...o });
const box = (n, x, y, w, h, color, alpha = 1, o = {}) => b.sprite(n, { pos: [x, y], rect_size: [w, h], color, alpha, ...o });
const outl = { outline: true, outline_color: EDGE, outline_width: 0.25, face_dilate: 0.25 };
const tx = (n, t, x, y, w, h, size, o = {}) => {
  b.text(n, t, { pos: [x, y], rect_size: [w, h], size, color: W, ...o });
  b.patchComponent(n, 'MOD.Core.TextGUIRendererComponent', { Font: 'Maple' });
};
const btn = (n, x, y, w, h, o = {}) => b.button(n, '', { pos: [x, y], rect_size: [w, h], sprite_type: o.image_ruid ? 0 : 1, ...o });
const clear = { bg_color: { r: 1, g: 1, b: 1, a: 0 } };
const mon = (n, x, y, w, h, o, p = {}) => { sp(n, x, y, w, h, o); b.patchComponent(n, 'MOD.Core.SpriteGUIRendererComponent', { PreserveSprite: 1, ...p }); };
const fade = n => b.addComponent(n, 'MOD.Core.CanvasGroupComponent', { BlocksRaycasts: true, GroupAlpha: 1, Interactable: true });
const hover = n => b.upsertComponent(n, 'MOD.Core.UITouchReceiveComponent');
// 테두리, 몸통, 위쪽 윤기, 아래쪽 그늘을 겹친 판. 버튼과 표지판이 모두 이 모양이다
const skin = (n, w, h, color, on) => {
  box(n + '/Body', 0, 0, w - 8, h - 8, color);
  if (on) box(n + '/On', 0, 0, w - 8, h - 8, on);
  box(n + '/Gloss', 0, (h - 8) / 4, w - 16, (h - 16) / 2, W, 0.2);
  box(n + '/Lip', 0, -h / 2 + 9, w - 8, 10, '#000000', 0.2);
};
const push = (n, x, y, w, h, label, size, color, on) => {
  btn(n, x, y, w, h, { bg_color: EDGE });
  skin(n, w, h, color, on);
  tx(n + '/Label', label, 0, 2, w - 16, h - 8, size, { bold: true, ...outl });
};
const sign = (n, x, y, w, h, color, o = {}) => { box(n, x, y, w, h, EDGE, 1, o); skin(n, w, h, color); };
const stat = (n, x, y, k) => { // 칼 옆이 공격력, 하트 안이 HP
  box(n, x, y, 158 * k, 50 * k, '#FFF3D6');
  box(n + '/Bg', 0, 0, 150 * k, 42 * k, NIGHT);
  sp(n + '/Sword', -50 * k, 0, 38 * k, 35 * k, { image_ruid: R.swords });
  tx(n + '/Atk', '1', -12 * k, 0, 54 * k, 46 * k, 34 * k, { color: '#FFE34D', bold: true });
  sp(n + '/Heart', 44 * k, 2 * k, 62 * k, 50 * k, { image_ruid: R.heart });
  tx(n + '/Hp', '1', 44 * k, 4 * k, 60 * k, 46 * k, 31 * k, { bold: true, ...outl });
};
const card = (n, k) => { // 200 x 280 카드의 속. Frame 색은 등급이다
  box(n + '/Edge', 0, 0, 200 * k, 280 * k, EDGE);
  box(n + '/Frame', 0, 0, 192 * k, 272 * k, '#8C7A66');
  box(n + '/Shine', 0, 66 * k, 186 * k, 134 * k, W, 0.16);
  box(n + '/PaperEdge', 0, -12 * k, 176 * k, 238 * k, EDGE, 0.55);
  box(n + '/Paper', 0, -12 * k, 170 * k, 232 * k, PAPER);
  box(n + '/Window', 0, 52 * k, 170 * k, 104 * k, EDGE);
  box(n + '/Sky', 0, 52 * k, 162 * k, 96 * k, '#AEE3F7');
  box(n + '/Grass', 0, 14 * k, 162 * k, 20 * k, '#86C940');
  box(n + '/Skill', 0, 52 * k, 162 * k, 96 * k, '#4A3B73');
  mon(n + '/Art', 0, 52 * k, 146 * k, 90 * k, { image_ruid: R.orb });
  tx(n + '/Name', '이름', 18 * k, 120 * k, 146 * k, 30 * k, 21 * k, { bold: true, bestfit: true, min_size: 12, max_size: 21 * k, ...outl });
  tx(n + '/Text', '설명', 0, -43 * k, 160 * k, 80 * k, 17 * k, { color: INK, bestfit: true, min_size: 10, max_size: 17 * k });
  box(n + '/CostEdge', -80 * k, 118 * k, 50 * k, 50 * k, EDGE);
  box(n + '/CostBg', -80 * k, 118 * k, 42 * k, 42 * k, BLUE);
  box(n + '/CostShine', -80 * k, 127 * k, 36 * k, 18 * k, W, 0.28);
  tx(n + '/Cost', '1', -80 * k, 119 * k, 48 * k, 46 * k, 31 * k, { bold: true, ...outl });
  stat(n + '/Stat', 0, -112 * k, 0.9 * k);
};

// 로비
b.empty('Lobby', { rect_size: [1920, 1080] });
sp('Lobby/Bg', 0, 0, 2400, 1350, { image_ruid: R.bg, raycast: true });
sp('Lobby/Bush1', -780, 470, 408, 138, { image_ruid: R.bush1 });
sp('Lobby/Bush2', 760, 470, 516, 144, { image_ruid: R.bush2 });
box('Lobby/TrayBack', 0, -430, 2400, 300, NIGHT);
sp('Lobby/Tray', 0, -430, 2400, 300, { image_ruid: R.wood, sprite_type: 2 });
sp('Lobby/TrayTop', 0, -275, 2400, 30, { image_ruid: R.plank, sprite_type: 2 });
sign('Lobby/Board', 0, 415, 760, 170, WOOD);
tx('Lobby/Title', '몬스터 카드 대전', 0, 438, 740, 90, 70, { bold: true, ...outl });
tx('Lobby/Sub', '덱을 고르고 AI와 한 판 붙어 보세요', 0, 368, 740, 44, 30, outl);
for (let i = 1; i <= 5; i++) {
  const n = 'Lobby/D' + i;
  btn(n, (i - 3) * 372, 40, 350, 460, clear);
  box(n + '/On', 0, 0, 370, 480, GOLD);
  box(n + '/Edge', 0, 0, 350, 460, EDGE);
  box(n + '/Frame', 0, 0, 342, 452, WOOD);
  box(n + '/Shine', 0, 112, 334, 220, W, 0.15);
  tx(n + '/Name', '덱', 0, 188, 310, 50, 36, { bold: true, ...outl });
  box(n + '/Window', 0, 48, 318, 224, EDGE);
  box(n + '/Sky', 0, 48, 310, 216, '#AEE3F7');
  box(n + '/Grass', 0, -38, 310, 44, '#86C940');
  mon(n + '/Mon', 0, -30, 100, 100, { image_ruid: R.orb });
  box(n + '/PaperEdge', 0, -142, 318, 132, EDGE);
  box(n + '/Paper', 0, -142, 310, 124, PAPER);
  tx(n + '/Info', '설명', 0, -142, 296, 112, 27, { color: INK });
}
push('Lobby/Easy', -470, -400, 220, 96, '쉬움', 34, '#8B6A4A', BLUE);
push('Lobby/Normal', -230, -400, 220, 96, '보통', 34, '#8B6A4A', BLUE);
push('Lobby/Start', 230, -400, 460, 130, '시작하기', 50, GREEN);

// 전투
b.empty('Battle', { rect_size: [1920, 1080], enable: false });
btn('Battle/Field', 0, 0, 2400, 1350, { image_ruid: R.bg, bg_color: W });
sp('Battle/Bush1', -780, 470, 408, 138, { image_ruid: R.bush1 });
sp('Battle/Bush2', 760, 470, 516, 144, { image_ruid: R.bush2 });
sp('Battle/Grass1', -820, 40, 408, 132, { image_ruid: R.grass });
sp('Battle/Grass2', 820, 70, 408, 132, { image_ruid: R.grass });
sp('Battle/Bush3', 860, -190, 408, 138, { image_ruid: R.bush1 });
sp('Battle/Path', 0, 66, 2400, 22, { image_ruid: R.plank, sprite_type: 2 });
box('Battle/TrayBack', 0, -410, 2400, 280, NIGHT);
sp('Battle/Tray', 0, -410, 2400, 280, { image_ruid: R.wood, sprite_type: 2, raycast: true });
sp('Battle/TrayTop', 0, -265, 2400, 30, { image_ruid: R.plank, sprite_type: 2 });
for (let i = 1; i <= 10; i++) sp('Battle/FB' + i, 0, 512, 52, 86, { image_ruid: R.back, enable: false });
for (const [n, x, y, ruid, w, h, flip] of [['HeroF', 810, 200, NPC.foe, 88, 167, false], ['HeroM', -810, -140, NPC.me, 122, 151, true]]) {
  const p = 'Battle/' + n;
  btn(p, x, y, 220, 270, clear); fade(p);
  box(p + '/Ring', 0, 0, 220, 270, '#FF5940', 0.32, { enable: false });
  sp(p + '/Pad', 0, -78, 190, 98, { image_ruid: R.pad });
  mon(p + '/Mon', 0, -70, w, h, { image_ruid: ruid }, { FlipX: flip });
  sp(p + '/Heart', 78, -92, 96, 76, { image_ruid: R.heart });
  tx(p + '/Note', '', 0, 118, 240, 70, 24, { color: GOLD, bold: true, ...outl });
  tx(p + '/Hp', '30', 78, -88, 96, 60, 40, { bold: true, ...outl });
}
sp('Battle/Gap', 0, -190, 156, 81, { image_ruid: R.pad, enable: false });
for (const s of ['F', 'M']) for (let i = 1; i <= 7; i++) {
  const p = `Battle/${s}${i}`;
  btn(p, (i - 4) * 178, s == 'F' ? 215 : -120, 172, 230, { ...clear, enable: false }); fade(p); hover(p);
  sp(p + '/Wall', 0, 28, 206, 212, { image_ruid: X.shield, enable: false });
  box(p + '/Ring', 0, -96, 134, 52, '#59FF4D', 1, { enable: false }); // 공격력과 HP 판을 두르는 빛
  sp(p + '/Glow', 0, -64, 206, 88, { image_ruid: X.ring, enable: false }); // 발판을 두르는 빛
  sp(p + '/Pad', 0, -70, 156, 81, { image_ruid: R.pad });
  mon(p + '/Mon', 0, -62, 100, 100, { image_ruid: R.orb });
  mon(p + '/Front', 0, 0, 100, 100, { image_ruid: R.orb, enable: false });
  tx(p + '/Lv', '', 0, 0, 60, 24, 17, { color: '#C8FF3D', bold: true, enable: false });
  mon(p + '/Cloud', 0, 0, 185, 140, { image_ruid: R.orb, enable: false, alpha: 0.8 }, { PreserveSprite: 2 });
  sp(p + '/Ice', 0, 10, 190, 150, { image_ruid: X.ice, enable: false, alpha: 0.72 });
  mon(p + '/Bubble', 0, 0, 108, 108, { image_ruid: 'ec0acf34d59043f695f43c55222a7b0e', color: '#FFE45C', enable: false }, { PreserveSprite: 2 });
  tx(p + '/Note', '봉인', 0, 60, 172, 40, 28, { color: '#D9B3FF', bold: true, enable: false, bestfit: true, min_size: 16, max_size: 28, ...outl });
  stat(p + '/Stat', 0, -96, 0.76);
}
for (const [i, x] of [[1, 550], [2, 556], [3, 562]]) sp('Battle/BackF' + i, x + 84, 494 + i * 3, 48, 80, { image_ruid: R.back });
sign('Battle/DeckBoxF', 640, 442, 84, 32, WOOD);
tx('Battle/DeckF', '덱', 640, 443, 80, 30, 18, { bold: true, ...outl });
sign('Battle/HandBoxF', 0, 460, 84, 30, WOOD);
tx('Battle/HandF', '손패', 0, 461, 80, 28, 17, { bold: true, ...outl });
sign('Battle/TurnBox', 840, 66, 150, 44, WOOD);
tx('Battle/Turn', '내 턴', 840, 67, 144, 40, 24, { bold: true, ...outl });
push('Battle/Quit', 850, 385, 104, 42, '나가기', 18, '#8B6A4A');
push('Battle/Mute', 740, 385, 104, 42, '소리 끄기', 18, '#8B6A4A');
// 전투 기록
sign('Battle/Log', -828, 214, 236, 262, WOOD);
tx('Battle/Log/Title', '전투 기록', -38, 111, 140, 30, 19, { bold: true, ...outl });
push('Battle/LogUp', -768, 325, 40, 30, '▲', 14, '#8B6A4A');
push('Battle/LogDown', -728, 325, 40, 30, '▼', 14, '#8B6A4A');
box('Battle/Log/Paper', 0, -15, 224, 222, NIGHT, 0.88);
for (let i = 1; i <= 10; i++) {
  const p = 'Battle/Log/L' + i;
  btn(p, 0, 106 - i * 21.8, 220, 21, clear); hover(p);
  tx(p + '/Text', '', 0, 0, 212, 21, 16, { alignment: 'left', bestfit: true, min_size: 11, max_size: 16 });
}
// 손패 줄
sign('Battle/MpBox', -790, -350, 310, 100, WOOD);
tx('Battle/Mp', 'MP', -790, -324, 290, 40, 30, { bold: true, ...outl });
box('Battle/MpBg', -790, -368, 290, 42, NIGHT);
for (let i = 1; i <= 10; i++) {
  box('Battle/Pip' + i, -790 + (i - 5.5) * 28, -368, 25, 32, '#3FB8FF');
  box(`Battle/Pip${i}/Shine`, 0, 7, 19, 12, W, 0.4);
}
for (const [i, x] of [[1, -880], [2, -874], [3, -868]]) sp('Battle/BackM' + i, x, -476 + i * 3, 60, 100, { image_ruid: R.back });
sign('Battle/DeckBoxM', -764, -470, 120, 50, WOOD);
tx('Battle/DeckM', '덱', -764, -469, 114, 44, 26, { bold: true, ...outl });
push('Battle/End', 820, -400, 216, 96, '턴 종료', 34, GREEN);
for (let i = 1; i <= 10; i++) {
  const p = 'Battle/H' + i;
  btn(p, 0, -398, 200, 280, { ...clear, enable: false }); hover(p);
  box(p + '/Ring', 0, 0, 212, 284, GOLD, 1, { enable: false });
  card(p, 1);
  box(p + '/Dim', 0, 0, 200, 280, '#000000', 0.42, { enable: false });
}
b.empty('Battle/Play', { pos: [0, 0], rect_size: [200, 280], enable: false });
card('Battle/Play', 1);
for (let i = 1; i <= 16; i++) sp('Battle/L' + i, 0, 0, 44, 58, { image_ruid: X.link, enable: false });
sp('Battle/Aim', 0, 0, 170, 170, { image_ruid: X.aim, color: '#FF7A5C', enable: false });
sp('Battle/Head', 0, 0, 104, 62, { image_ruid: X.head, enable: false });
// 이펙트. 원래 크기로 그리고(NativeSize) 한 번만 돈다(Onetime)
for (let i = 1; i <= 16; i++) { mon('Battle/X' + i, 0, 0, 200, 200, { image_ruid: R.orb, enable: false }, { PreserveSprite: 2, AnimClipPlayType: 0 }); }
for (let i = 1; i <= 14; i++) tx('Battle/N' + i, '', 0, 0, 260, 80, 54, { bold: true, enable: false, ...outl });
b.empty('Battle/Detail', { pos: [0, 120], rect_size: [340, 700], enable: false });
card('Battle/Detail', 1.6);
box('Battle/Detail/KindEdge', 0, 252, 328, 48, EDGE);
box('Battle/Detail/KindBg', 0, 252, 320, 40, WOOD);
tx('Battle/Detail/Kind', '', 0, 253, 310, 40, 23, outl);
box('Battle/Detail/HelpEdge', 0, -292, 428, 134, '#FFF3D6');
box('Battle/Detail/HelpBg', 0, -292, 420, 126, NIGHT);
tx('Battle/Detail/Help', '', 0, -292, 400, 114, 20, { bestfit: true, min_size: 13, max_size: 20 });

// 손패 교체
b.empty('Mull', { rect_size: [1920, 1080], enable: false });
box('Mull/Dim', 0, 0, 2400, 1350, '#000000', 0.7, { raycast: true });
sign('Mull/Board', 0, 330, 760, 110, WOOD);
tx('Mull/Title', '바꿀 카드를 눌러 주세요', 0, 333, 740, 80, 48, { bold: true, ...outl });
for (let i = 1; i <= 4; i++) {
  const p = 'Mull/G' + i;
  btn(p, (i - 2.5) * 300, 10, 270, 378, clear);
  card(p, 1.35);
  box(p + '/Swap', 0, 0, 270, 378, '#000000', 0.6, { enable: false });
  tx(p + '/Swap/Label', '바꾸기', 0, 0, 270, 80, 48, { bold: true, color: GOLD, ...outl });
}
push('Mull/Ok', 0, -330, 340, 116, '확인', 44, GREEN);

// 결과
b.empty('Result', { rect_size: [1920, 1080], enable: false });
box('Result/Dim', 0, 0, 2400, 1350, '#000000', 0.65, { raycast: true });
sign('Result/Board', 0, 40, 1000, 560, WOOD);
box('Result/Paper', 0, 90, 940, 380, PAPER);
tx('Result/Title', '승리!', 0, 160, 900, 170, 120, { bold: true, color: GOLD, ...outl });
tx('Result/Info', '', 0, 10, 900, 60, 36, { color: INK });
push('Result/Again', -210, -170, 360, 110, '다시 하기', 40, GREEN);
push('Result/Lobby', 210, -170, 360, 110, '덱 고르기', 40, BLUE);

box('Toast', 0, 40, 780, 66, '#FFF3D6', 1, { enable: false });
box('Toast/Bg', 0, 0, 770, 56, NIGHT);
tx('Toast/Text', '', 0, 0, 750, 56, 32, { bold: true });

b.write(path.join(OUT, 'ui/CardGame.ui'), {
  lint_verbose: process.argv.includes('-v'),
  bind: { mlua: path.join(OUT, 'RootDesk/MyDesk/CardGame/CardBattleUI.mlua'), props: { root: '/' } },
});
