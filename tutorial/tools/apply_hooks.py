"""기존 파일에 넣어야 하는 연결 지점. python3 tools/apply_hooks.py <CardGame 폴더>   그 폴더의 CardBattle.mlua, CardBattleUI.mlua 를 고친다
이미 들어간 것은 건너뛰고, 넣을 자리를 못 찾으면 아무 파일도 쓰지 않고 멈춘다"""
import os, sys
HOOKS = [
    ('CardBattle.mlua', '상대의 수: 정해 둔 것이 있으면 AI 대신 쓴다',
     '		local act = A:Decide(E, g.s, 2, g.level, function(n) return _UtilLogic:RandomIntegerRange(1, n) end)\n',
     '		local act = nil\n		if g.decide ~= nil then\n			act = g.decide(g.s)\n		else\n			act = A:Decide(E, g.s, 2, g.level, function(n) return _UtilLogic:RandomIntegerRange(1, n) end)\n		end\n'),
    ('CardBattleUI.mlua', 'StartGame: 연습 판이면 서버에 다른 판을 부탁한다',
     '		_CardBattle:RequestStart(self.deck, self.level)\n',
     '		if _CardTutorial:Deal() then\n			return\n		end\n		_CardBattle:RequestStart(self.deck, self.level)\n'),
    ('CardBattleUI.mlua', 'Acts: 연습 판에서는 지금 배울 행동만 남긴다',
     'if a.type == kind and a.uid == uid then',
     'if a.type == kind and a.uid == uid and _CardTutorial:Allows(a) then'),
    ('CardBattleUI.mlua', 'Refuse: 안내와 다른 카드를 눌렀을 때',
     '		-- 이 카드를 왜 못 내는지 알려 준다\n',
     '		-- 이 카드를 왜 못 내는지 알려 준다\n		if _CardTutorial:Refuse() then\n			return\n		end\n'),
    ('CardBattleUI.mlua', 'OnEnd: 턴 종료를 배우기 전에 누르면 막는다',
     '			if a.type == "end" then\n				self:Send(i)\n				return\n			end\n		end\n',
     '			if a.type == "end" and _CardTutorial:Allows(a) then\n				self:Send(i)\n				return\n			end\n		end\n		_CardTutorial:Refuse()\n'),
]
def apply(folder):
    text = {}
    for name, note, old, new in HOOKS:
        t = text.get(name) or open(os.path.join(folder, name)).read()
        if new not in t:
            assert t.count(old) == 1, f'{name}: 넣을 자리를 찾지 못했어요 ({note})'
            t = t.replace(old, new)
        text[name] = t
    for name, t in text.items(): open(os.path.join(folder, name), 'w').write(t)
if __name__ == '__main__':
    apply(sys.argv[1]); print('연결 지점', len(HOOKS), '곳을 넣었어요')
