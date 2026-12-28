// ---------- 튜토리얼 ----------
// build_ui.cjs 에서 Toast 바로 앞에 넣는다. 그 파일의 sp, box, tx, btn, push, mon, fade 를 쓴다
// 부모인 Tutorial 은 늘 켜져 있고, 안쪽 조각을 CardTutorial.mlua 가 켜고 끈다
const TUT = { roger: '818d35b9ad034b0c807cbb48b646697d', hand: '3930c5d2e85b4bff8467aada64fda7f5', grab: '1ea1b81aa7a24f8c8d251ce809a7b723', title: '#C2410C' };
const board = (n, x, y, w, h, o = {}) => { // 나무 테두리에 종이를 붙인 판. 뒤쪽 누르기를 막는다
  box(n, x, y, w, h, EDGE, 1, { raycast: true, ...o });
  box(n + '/Wood', 0, 0, w - 8, h - 8, WOOD);
  box(n + '/PaperEdge', 0, 0, w - 24, h - 24, EDGE);
  box(n + '/Paper', 0, 0, w - 32, h - 32, PAPER);
};
const roger = (n, x, y, k) => { // 로저가 든 액자. 그림은 56 x 72 이고 기준점은 발밑이다
  box(n + 'Edge', x, y, 60 * k + 16, 72 * k + 16, EDGE);
  box(n + 'Sky', x, y, 60 * k + 8, 72 * k + 8, '#AEE3F7');
  mon(n, x - 2 * k, y - 36 * k, 56 * k, 72 * k, { image_ruid: TUT.roger });
};
b.empty('Tutorial', { rect_size: [1920, 1080] });
btn('Tutorial/Veil', 0, 0, 3200, 1800, { ...clear, enable: false }); // 읽는 동안 어디를 눌러도 넘어간다
b.empty('Tutorial/Dim', { rect_size: [1920, 1080], enable: false });
for (const s of 'TBLR') box('Tutorial/Dim/' + s, 0, 0, 100, 100, '#000000', 0.55);
for (const f of ['F1', 'F2']) {
  b.empty('Tutorial/' + f, { rect_size: [100, 100], enable: false }); fade('Tutorial/' + f);
  for (const [part, color] of [['Edge', EDGE], ['Line', GOLD]]) for (const s of 'TBLR') box(`Tutorial/${f}/${part}${s}`, 0, 0, 100, 8, color);
}
board('Tutorial/Bubble', 0, 0, 800, 230, { enable: false });
roger('Tutorial/Bubble/Roger', -308, 14, 2);
tx('Tutorial/Bubble/RogerName', '로저', -308, -84, 140, 32, 22, { bold: true, ...outl });
tx('Tutorial/Bubble/Title', '', 70, 72, 560, 46, 34, { color: TUT.title, bold: true, alignment: 'left' });
tx('Tutorial/Bubble/Text', '', 70, -8, 560, 112, 28, { color: INK, alignment: 'left' });
tx('Tutorial/Bubble/Page', '', -168, -83, 84, 30, 20, { color: '#8B6A4A', alignment: 'left' });
tx('Tutorial/Bubble/Tap', '화면을 누르면 다음으로', 40, -83, 300, 32, 22, { color: '#1D6FC2', bold: true });
push('Tutorial/Bubble/Skip', 290, -72, 150, 40, '건너뛰기', 20, '#8B6A4A');
sp('Tutorial/Hand', 0, 0, 72, 84, { image_ruid: TUT.hand, enable: false });
sp('Tutorial/Grab', 0, 0, 78, 72, { image_ruid: TUT.grab, enable: false });
// 처음 온 사람에게 묻는 창
b.empty('Tutorial/Ask', { rect_size: [1920, 1080], enable: false });
box('Tutorial/Ask/Dim', 0, 0, 3200, 1800, '#000000', 0.65, { raycast: true });
board('Tutorial/Ask/Board', 0, 0, 900, 420);
roger('Tutorial/Ask/Roger', -310, 40, 3);
tx('Tutorial/Ask/Title', '처음 오셨나요?', 120, 130, 580, 70, 50, { color: TUT.title, bold: true });
tx('Tutorial/Ask/Text', '3분짜리 연습 판으로\n카드 내는 법부터 차근차근 알려 드릴게요.\n로비의 연습 판에서 언제든 다시 볼 수 있어요.', 120, 30, 580, 130, 28, { color: INK });
push('Tutorial/Ask/Yes', 0, -120, 330, 90, '연습해 보기', 36, GREEN);
push('Tutorial/Ask/No', 290, -120, 210, 90, '건너뛰기', 30, '#8B6A4A');
// 마치는 화면
b.empty('Tutorial/Finish', { rect_size: [1920, 1080], enable: false });
box('Tutorial/Finish/Dim', 0, 0, 3200, 1800, '#000000', 0.75, { raycast: true });
board('Tutorial/Finish/Board', 0, 0, 1200, 760);
tx('Tutorial/Finish/Title', '연습 끝, 첫 승리예요!', 0, 290, 1100, 90, 60, { color: TUT.title, bold: true });
roger('Tutorial/Finish/Roger', -450, 70, 3);
tx('Tutorial/Finish/RogerName', '로저', -450, -70, 180, 40, 28, { bold: true, ...outl });
[['MP', '내 턴마다 최대치가 1씩 늘고 다시 가득 차요'], ['등장', '손에서 낼 때 발동해요'], ['드롭', '쓰러질 때 발동해요'],
  ['파티', '같은 종족의 다른 내 몬스터가 있으면 발동해요'], ['길막기', '이 몬스터부터 공격해야 해요'], ['보호막', '처음 받는 피해를 한 번 막아요'],
  ['신속', '나온 턴에 적 몬스터를 바로 공격해요']].forEach(([k, v], i) => {
  const y = 190 - i * 58, p = 'Tutorial/Finish/K' + (i + 1);
  box(p, -240, y, 130, 46, EDGE); box(p + '/Body', 0, 0, 122, 38, WOOD);
  tx(p + '/Label', k, 0, 1, 122, 38, 25, { bold: true, ...outl });
  tx('Tutorial/Finish/V' + (i + 1), v, 190, y, 680, 46, 28, { color: INK, alignment: 'left' });
});
push('Tutorial/Finish/Again', -200, -280, 340, 100, '다시 보기', 38, BLUE);
push('Tutorial/Finish/Go', 200, -280, 340, 100, '대전하러 가기', 38, GREEN);

