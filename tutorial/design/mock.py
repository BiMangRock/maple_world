H='''<meta charset=utf8><style>@font-face{font-family:J;src:url(f/package/files/jua-korean-400-normal.woff2)}@font-face{font-family:K;src:url(f/package/files/jua-latin-400-normal.woff2)}
body{margin:0;width:1600px;height:1240px;position:relative;overflow:hidden;font-family:K,J;background:#2b1b12}
.s{position:absolute;left:0;width:1600px;overflow:hidden;background:url(d/bg.png) center/1600px auto}.k{position:absolute;inset:0;background:#0009}
.a{position:absolute;box-sizing:border-box}img{position:absolute;image-rendering:pixelated}
.o{color:#fff;-webkit-text-stroke:7px #3A2112;paint-order:stroke fill}.c{display:flex;align-items:center;justify-content:center;text-align:center}
.b{border-radius:16px;border:5px solid #3A2112;box-shadow:inset 0 -10px 0 #0003,inset 0 30px 0 #fff3}</style>'''
def el(x,y,w,h,st='',t='',c=''): return f'<div class="a {c}" style="left:{x}px;top:{y}px;width:{w}px;height:{h}px;{st}"><div>{t}</div></div>'
def im(n,x,y,w,h,st=''): return f'<img src="d/{n}.png" style="left:{x}px;top:{y}px;width:{w}px;height:{h}px;{st}">'
def btn(x,y,w,h,t,col,fs): return el(x,y,w,h,f'background:{col};font-size:{fs}px',t,'b c o')
def key(s,col): return f'<span style="color:{col}">{s}</span>'
INK='#3A2112'
ASK='난 로저야! 딱 3분만 주면<br>카드 고수로 만들어 줄게.<br>바쁘면 나중에 와도 돼.<br>연습 판에서 기다릴게!'
T1,Y,N='어, 처음 보는 얼굴인데?','좋아, 해 볼래!','나중에'
BT='앗, 길막기다!'
def bt(c): return f'방패 든 저 나무토막 보여? 저게 {key("길막기",c)}야.<br>저 녀석이 버티고 있으면 할아버지는 못 때려.<br>쟤부터 치워야 해!'
def scene(a,b): return H+f'<div class=s style="top:0;height:800px"><div class=k></div>{a}</div><div class=s style="top:810px;height:430px">{b}</div>'
def dots(x,y,on,off,n=18,k=11): return ''.join(el(x+i*17,y,11,11,f'border-radius:6px;background:{on if i<k else off}') for i in range(n))
# A 나무 표지판
def sign(x,y,w,h):
    s=el(x,y,w,h,f'background:{INK};border-radius:26px;box-shadow:0 12px 0 #0005')+el(x+7,y+7,w-14,h-14,'background:#A5652B;border-radius:20px;box-shadow:inset 0 8px 0 #fff3,inset 0 -10px 0 #0003')
    for q in range(1,4): s+=el(x+14,y+h*q//4,w-28,4,'background:#0002')
    s+=el(x+34,y+34,w-68,h-68,f'background:#FBEBC8;border:5px solid {INK};border-radius:14px;box-shadow:inset 0 0 0 5px #EBCF94')
    for cx,cy in((x+13,y+13),(x+w-29,y+13),(x+13,y+h-29),(x+w-29,y+h-29)): s+=el(cx,cy,16,16,f'background:#FFD23F;border:3px solid {INK};border-radius:9px')
    return s
def ribbon(x,y,w,t,fs,h=0):
    h=h or 92
    return im('ribbon',x-20,y,w+40,h,'image-rendering:auto;')+el(x,y-6,w,h-10,f'font-size:{fs}px',t,'c o')
a=''.join(im('rope',x,y,32,56) for x in(480,1088) for y in(-8,40,88))
a+=sign(280,130,1040,560)
a+=ribbon(480,96,660,T1,46,110)
a+=im('leaf',256,106,84,84,'transform:rotate(-18deg)')+im('leaf',1262,632,84,84,'transform:rotate(14deg)')+im('gleaf',1250,116,72,64)
a+=im('grass',300,560,380,123)+im('roger',340,250,280,360)+im('flower',326,540,72,102)
a+=el(640,232,600,225,f'font-size:34px;line-height:1.5;color:{INK}',ASK.replace('딱 3분',key('딱 3분','#C2410C')),'c')
a+=btn(640,480,370,112,Y,'#6DB32B',44)+btn(1030,496,210,96,N,'#8B6A4A',34)
b=sign(330,70,980,290)+im('roger',200,86,196,252)+im('grass',180,300,250,81)+el(214,350,170,46,f'background:#A5652B;border:4px solid {INK};border-radius:12px;font-size:26px','로저','c o')
b+=ribbon(430,34,390,BT,34,74)+el(430,124,820,150,f'font-size:31px;line-height:1.5;color:{INK};justify-content:flex-start;text-align:left',bt('#C2410C'),'c')+dots(430,290,'#E0901A','#DCC38E')
b+=el(800,280,250,40,'font-size:24px;color:#1D6FC2','아무 데나 눌러 봐!','c')+btn(1096,274,150,48,'건너뛰기','#8B6A4A',22)+im('leaf',1262,330,62,62)
open('m_A.html','w').write(scene(a,b))
# B 그림책
def frame(x,y,w,h,col,edge,inner): return el(x,y,w,h,f'background:{edge};border-radius:34px;box-shadow:0 12px 0 #0005')+el(x+7,y+7,w-14,h-14,f'background:{col};border-radius:28px')+el(x+19,y+19,w-38,h-38,f'background:{inner};border-radius:18px')
a=frame(280,60,1040,690,'#FFFFFF',INK,'#8FD8F0')
for x,y,w in((350,110,170),(390,88,90),(1090,130,150),(1120,108,80)): a+=el(x,y,w,44,'background:#fff;border-radius:22px;opacity:.85')
a+=im('village',640,88,640,341,'image-rendering:auto')+el(299,424,1002,60,'background:#86C940')+el(299,424,1002,10,'background:#A9E05A')
a+=im('roger',376,182,216,278)+im('shroom',610,366,96,90)+im('slime',1180,384,95,73)+im('flower',312,350,72,102)
a+=el(299,470,1002,261,'background:#FFF6DF;border-radius:0 0 18px 18px')+el(299,466,1002,6,f'background:{INK}')
a+=el(500,436,600,76,f'background:#FF8A3D;border:5px solid {INK};border-radius:38px;box-shadow:inset 0 26px 0 #fff3;font-size:40px',T1,'c o')
a+=el(330,524,940,84,f'font-size:30px;line-height:1.4;color:{INK}','난 로저야! '+key('딱 3분','#E0561A')+'만 주면 카드 고수로 만들어 줄게.<br>바쁘면 나중에 와도 돼. 연습 판에서 기다릴게!','c')
a+=btn(480,622,390,96,Y,'#6DB32B',42)+btn(892,622,230,96,N,'#B79A72',34)
b=frame(400,60,920,300,'#FFFFFF',INK,'#FFF6DF')
b+=''.join(el(388-i*9,190+i*3,14,40-i*6,f'background:{INK if i==9 else "#fff"}') for i in range(0))
b+=f'<svg class=a style="left:352px;top:170px" width=70 height=90><path d="M66 6 L6 46 L66 80Z" fill="#fff" stroke="{INK}" stroke-width="7" stroke-linejoin="round"/><rect x="57" y="0" width="13" height="90" fill="#fff"/></svg>'
b+=el(160,108,210,248,f'background:{INK};border-radius:28px')+el(167,115,196,234,'background:#fff;border-radius:22px')+el(176,124,178,216,'background:#8FD8F0;border-radius:15px')+el(176,300,178,40,'background:#86C940;border-radius:0 0 15px 15px')+im('roger',188,128,154,198)
b+=el(195,334,140,44,f'background:#FF8A3D;border:4px solid {INK};border-radius:22px;font-size:25px','로저','c o')
b+=el(450,34,300,60,f'background:#FF8A3D;border:5px solid {INK};border-radius:30px;box-shadow:inset 0 20px 0 #fff3;font-size:32px',BT,'c o')
b+=el(450,110,830,160,f'font-size:32px;line-height:1.5;color:{INK};justify-content:flex-start;text-align:left',bt('#E0561A'),'c')+dots(450,304,'#FF8A3D','#E8D9B5')+el(800,290,250,40,'font-size:24px;color:#1D6FC2','아무 데나 눌러 봐!','c')+btn(1116,286,150,48,'건너뛰기','#B79A72',22)
open('m_B.html','w').write(scene(a,b))
# C 카드와 한 벌
G='#3DB23A'; D='#231B33'
def cardf(x,y,w,h): return el(x,y,w,h,'background:#191424;border-radius:30px;box-shadow:0 12px 0 #0005')+el(x+7,y+7,w-14,h-14,f'background:{G};border-radius:24px;box-shadow:inset 0 8px 0 #fff4')+el(x+20,y+20,w-40,h-40,f'background:{D};border-radius:14px')
a=cardf(280,80,1040,640)
a+=el(300,176,440,524,"background:url(d/b1.png) center/auto 100%;border-radius:0 0 0 14px")+el(736,176,6,524,f'background:{G}')
a+=el(300,100,1000,76,'background:#17641C;border-radius:14px 14px 0 0;box-shadow:inset 0 28px 0 #fff1;font-size:44px',T1,'c o')+el(300,172,1000,6,f'background:{G}')
a+=im('roger',380,260,308,396)+el(420,664,220,60,f'background:{G};border:6px solid #191424;border-radius:22px;box-shadow:inset 0 20px 0 #fff3;font-size:32px','로저','c o')
a+=el(236,52,110,110,'background:#2F86DB;border:7px solid #191424;border-radius:24px;box-shadow:inset 0 44px 0 #fff3;font-size:46px;line-height:.9','3분','c o')
a+=el(760,206,530,250,'font-size:33px;line-height:1.55;color:#fff','난 로저야! '+key('딱 3분','#FFD95A')+'만 주면<br>카드 고수로 만들어 줄게.<br>바쁘면 나중에 와도 돼.<br>연습 판에서 기다릴게!','c')
a+=btn(790,476,470,110,Y,'#6DB32B',46)+btn(890,602,270,76,N,'#5B5470',30)
b=cardf(240,60,1080,310)+el(260,80,240,270,"background:url(d/b1.png) center/auto 100%;border-radius:14px 0 0 14px")+el(498,80,6,270,f'background:{G}')+im('roger',280,98,196,252)
b+=el(300,340,160,50,f'background:{G};border:5px solid #191424;border-radius:20px;box-shadow:inset 0 16px 0 #fff3;font-size:27px','로저','c o')
b+=el(504,80,796,62,'background:#17641C;border-radius:0 14px 0 0;box-shadow:inset 0 24px 0 #fff1;font-size:34px',BT,'c o')+el(504,140,796,5,f'background:{G}')
b+=el(530,148,760,150,'font-size:31px;line-height:1.5;color:#fff;justify-content:flex-start;text-align:left',bt('#FFD95A'),'c')+dots(530,316,'#FFD95A','#4A405F')+el(858,302,250,40,'font-size:24px;color:#8CCBFF','아무 데나 눌러 봐!','c')+btn(1130,298,150,46,'건너뛰기','#5B5470',22)
open('m_C.html','w').write(scene(a,b))
