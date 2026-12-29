# 튜토리얼(연습 판) 붙이기

새 파일은 `src/CardTutorial.mlua`(서버와 화면이 함께 든 Logic) 하나예요. 화면 조각은 `ui/CardGame.ui`의 `Tutorial` 아래에 들어가요.

## 넣는 순서
1. `src/CardTutorial.mlua`를 `RootDesk/MyDesk/CardGame/`에 둬요. root 속성은 없어서 이을 것이 없어요.
2. `src/ui_part.cjs`의 내용을 `maker/tools/build_ui.cjs`에서 `box('Toast', ...` 바로 앞에 넣고 화면을 다시 만들어요. 다른 새 화면보다 뒤에 두어야 위에 보여요.
3. 기존 파일의 다섯 곳을 고쳐요. `python3 tutorial/tools/apply_hooks.py <CardBattle.mlua 가 있는 폴더>`가 대신 넣어 줘요. 이미 들어간 곳은 건너뛰고, 자리를 못 찾으면 아무것도 쓰지 않고 멈춰요.
4. 로비의 `Lobby/Mode2`(연습 판)는 `_CardTutorial:Start()`를 불러요.

## 고치는 곳
| 파일 | 자리 | 하는 일 |
|---|---|---|
| CardBattle | `AiStep` | 판에 `g.decide`가 있으면 AI 대신 `g.decide(g.s)`가 상대의 수를 정해요. 모험 모드도 쓸 수 있어요 |
| CardBattleUI | `StartGame`의 `RequestStart` 앞 | `if _CardTutorial:Deal() then return end` |
| CardBattleUI | `Acts`의 조건 | `and _CardTutorial:Allows(a)` |
| CardBattleUI | `Refuse`의 맨 앞 | `if _CardTutorial:Refuse() then return end` |
| CardBattleUI | `OnEnd` | 턴 종료에도 `Allows`를 묻고, 막혔으면 `Refuse`로 알려요 |

## 알아 둘 것
- 연습 판은 `games[userId].mode == "tutorial"`이에요. 전적, 보상, 상대 대사에서는 이 판을 빼 주세요. 마치면 결과 화면 위를 `Tutorial/Finish`가 덮어요.
- `StartGame`에 덱 검사 같은 것을 더하면 `Deal` 호출을 그보다 앞에 둬 주세요. 연습 판은 고른 덱과 상관이 없어요.
- 저장: UserDataStorage(ProfileCode)의 `Tutorial` 키에 `"1"`. 이 값이 없는 사람에게만 로비에서 한 번 물어봐요.
- 강조할 곳은 화면 조각에서 바로 재요. 쓰는 이름은 `Battle/HeroF, HeroM, MpBox, End, H1~H10, M1, Detail`과 `Mull/G1~G3`, 그리고 `CardBattleUI.slots`예요. 이름을 바꾸면 `CardTutorial`의 `Path`, `Spot`, `Settle`을 고쳐 주세요. 가운데 기준(AlignmentOption Center)이 아닌 조각은 자리를 잘못 재요.
- 대본의 카드는 스포아 5, 뿔버섯 10, 파란버섯 42, 플레임 오브 35, 달팽이 1, 스텀프 4, 와일드보어 11이에요. 이 카드들의 능력이나 수치를 바꾸면 시험을 다시 돌려 주세요.

## 시험
`python3 tutorial/tests/play.py [out 폴더]` (lupa 필요, 약 10초). 기존 파일은 임시 폴더에 복사해서 고치므로 원본은 그대로예요. 메이커에서는 아직 돌려 보지 못했어요.

## 화면 모양
헤네시스 그림책(design/B안) 모양이에요. 둥근 모서리는 크기가 조금씩 다른 기본 판을 겹쳐서 만들어요. 파일에 적은 `UIScale`은 실제 메이커에서 먹지 않았어요. `Bubble/Dot1~18`은 단계 수와 같아야 하니, 단계를 늘리면 `ui_part.cjs`의 점도 늘려 주세요.

## 키워드 책
`Tutorial/Book`이에요. 말과 뜻은 `CardTutorial`의 `Pages`에 있고, 한 갈래에 여덟 줄까지 들어가요. 뜻은 카드 설명 창의 말(`CardData`의 `Helps`)과 같게 두세요. 갈래를 늘리려면 `ui_part.cjs`의 갈래 단추도 늘려야 해요.
`_CardTutorial:Start()`는 이제 바로 시작하지 않고 연습 판과 키워드 책 가운데 고르는 창을 띄워요. 바로 시작하는 것은 `Play()`예요. 부르는 쪽은 고칠 것이 없어요.
