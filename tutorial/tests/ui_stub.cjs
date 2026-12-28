// 진짜 UIBuilder 대신 쓰는 시험용. build_ui.cjs 에 ui_part.cjs 를 끼워 돌리고, Tutorial 아래에 만든 조각을 JSON 으로 내보낸다
// node tests/ui_stub.cjs <maker/tools/build_ui.cjs> <src/ui_part.cjs>
const fs = require('fs'), path = require('path');
const [, , FILE, PART] = process.argv;
const T = JSON.parse(fs.readFileSync(path.join(__dirname, 'ui_template.json')));
const out = [], find = {}, order = {};
const rgb = (c, a) => typeof c == 'string' ? { r: parseInt(c.slice(1, 3), 16) / 255, g: parseInt(c.slice(3, 5), 16) / 255, b: parseInt(c.slice(5, 7), 16) / 255, a } : c;
class UIBuilder {
  add(kind, n, o) {
    const e = JSON.parse(JSON.stringify(T[kind])), j = e.jsonString, p = '/ui/CardGame/' + n, up = path.posix.dirname(p);
    if (find[n] && n.startsWith('Tutorial')) throw Error('같은 이름 ' + n);
    e.id = 'stub:' + p; e.path = p; j.enable = o.enable !== false; j.displayOrder = order[up] = (order[up] ?? 1000) + 1;
    const C = {}; for (const c of j['@components']) C[c['@type'].split('.').pop()] = c;
    const [x, y] = o.pos || [0, 0], [w, h] = o.rect_size;
    Object.assign(C.UITransformComponent, { RectSize: { x: w, y: h }, anchoredPosition: { x, y } });
    find[n] = { e, C }; out.push(e); return C;
  }
  empty(n, o) { this.add('empty', n, o); }
  paint(C, color, o) { Object.assign(C.SpriteGUIRendererComponent, { Color: rgb(color, o.alpha ?? 1), RaycastTarget: !!o.raycast, PreserveSprite: 0 }, o.image_ruid ? { ImageRUID: { DataId: o.image_ruid } } : {}); }
  sprite(n, o) { this.paint(this.add('sprite', n, o), o.color, o); }
  button(n, t, o) { this.paint(this.add('button', n, o), o.bg_color, { ...o, raycast: true }); }
  text(n, t, o) {
    Object.assign(this.add('text', n, o).TextGUIRendererComponent, { Text: t, FontSize: o.size, FontColor: rgb(o.color, 1), OutlineWidth: o.outline ? o.outline_width : 0, FontStyle: o.bold ? 1 : 0, HorizontalAlignment: o.alignment == 'left' ? 1 : 2, BestFit: !!o.bestfit });
  }
  patchComponent(n, type, o) { if (find[n]) Object.assign(find[n].C[type.split('.').pop()], o); }
  addComponent(n, type, o) { find[n].e.jsonString['@components'].push({ '@type': type, ...o }); }
  upsertComponent() {}
  textInput(n, o) { this.add('text', n, o); }
  write() { process.stdout.write(JSON.stringify(out.filter(e => (e.path + '/').startsWith('/ui/CardGame/Tutorial/')))); }
}
const at = "\nbox('Toast',";
let src = fs.readFileSync(FILE, 'utf8');
if (!src.includes("b.empty('Tutorial'")) {
  if (src.split(at).length != 2) throw Error('build_ui.cjs 에서 Toast 를 찾지 못했어요');
  src = src.replace(at, () => '\n' + fs.readFileSync(PART, 'utf8') + at.slice(1));
}
const need = m => m.includes('msw_ui_builder') ? { UIBuilder } : require(m.startsWith('.') ? path.resolve(path.dirname(FILE), m) : m);
new Function('require', 'process', src)(need, { argv: ['', '', 'stub', 'out'] });
