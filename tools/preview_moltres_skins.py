"""Prévias das skins do Moltres (só o quadro de frente; ainda não entram no jogo). Grava docs/skins-moltres/.
Tudo na grade nativa de 80 x 96, metade esquerda espelhada na coluna 39."""
import math, random
from PIL import Image
import os
ROOT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..')
SRC=os.path.join(ROOT,'assets/pokemon/146/Idle.png')
W,H,CX=80,96,39
KEY={'000000':'#','9f0000':'A','d73f00':'B','a76f00':'C','bf7727':'D','dfb700':'E','ff875f':'F','fff700':'G','ff87bf':'H','ffffff':'I'}
def rgb(h): h=h.lstrip('#'); return tuple(int(h[i:i+2],16) for i in (0,2,4))+(255,)
def base():
    im=Image.open(SRC).convert('RGBA').crop((0,0,W,H)); return {(x,y):KEY['%02x%02x%02x'%im.getpixel((x,y))[:3]] for x in range(W) for y in range(H) if im.getpixel((x,y))[3]}
BASE=base()
class G:
    def __init__(s): s.p={}
    def put(s,x,y,c):
        if c and 0<=x<W and 0<=y<H: s.p[(int(x),int(y))]=c
    def over(s,o): s.p.update(o.p); return s
    def line(s,a,b,c):
        n=max(abs(b[0]-a[0]),abs(b[1]-a[1]),1)
        for i in range(int(n)+1): s.put(round(a[0]+(b[0]-a[0])*i/n),round(a[1]+(b[1]-a[1])*i/n),c)
    def art(s,x,y,rows,pal):
        for j,r in enumerate(rows):
            for i,k in enumerate(r):
                if k in pal: s.put(x+i,y+j,pal[k])
    def outline(s,c,diag=False):
        n=[(1,0),(-1,0),(0,1),(0,-1)]+([(1,1),(1,-1),(-1,1),(-1,-1)] if diag else [])
        for (x,y) in list(s.p):
            for dx,dy in n:
                if (x+dx,y+dy) not in s.p: s.put(x+dx,y+dy,c) if (x+dx,y+dy) not in s.p else None
        return s
    def mirror(s,swap=None):
        for (x,y),c in list(s.p.items()):
            if x<=CX: s.put(2*CX-x,y,(swap or {}).get(c,c))
        for (x,y) in list(s.p):
            if x>CX and (2*CX-x,y) not in s.p: del s.p[(x,y)]
        return s
    def img(s):
        im=Image.new('RGBA',(W,H))
        for (x,y),c in s.p.items(): im.putpixel((x,y),rgb(c))
        return im
def bez(a,b,c,t): return tuple((1-t)**2*a[i]+2*t*(1-t)*b[i]+t*t*c[i] for i in (0,1))
def blade(a,b,c,wid,col,edge=None):
    """Pena/lâmina pela curva a-b-c; wid(t)=meia largura; col(t,s,d)=cor (s=-1..1 atravessando, d=px do começo)."""
    g=G(); N=160; pts=[bez(a,b,c,i/N) for i in range(N+1)]; ln=sum(math.dist(pts[i],pts[i+1]) for i in range(N))
    x0=int(min(p[0] for p in pts))-8;x1=int(max(p[0] for p in pts))+8;y0=int(min(p[1] for p in pts))-8;y1=int(max(p[1] for p in pts))+8
    for x in range(x0,x1+1):
        for y in range(y0,y1+1):
            i=min(range(0,N+1,2),key=lambda k:(pts[k][0]-x)**2+(pts[k][1]-y)**2); t=i/N
            q,r=pts[max(i-1,0)],pts[min(i+1,N)]; dx,dy=r[0]-q[0],r[1]-q[1]; m=math.hypot(dx,dy) or 1
            s=((x-pts[i][0])*dy-(y-pts[i][1])*dx)/m; al=abs((x-pts[i][0])*dx+(y-pts[i][1])*dy)/m
            w=wid(t)
            if abs(s)<=w and al<0.9: g.put(x,y,col(t,s/max(w,.5),t*ln))
    if edge: g.outline(edge)
    return g
def taper(m,peak=.35,end=.0):
    return lambda t:(m*(.55+.45*t/peak) if t<peak else m*(end+(1-end)*math.sqrt(max(0,1-((t-peak)/(1-peak))**2)))) +.25
def body(pal,y0=22,y1=46,x0=32,x1=46,skip=''):
    g=G()
    for (x,y),k in BASE.items():
        if x0<=x<=x1 and y0<=y<=y1 and k in pal and k not in skip: g.put(x,y,pal[k])
    return g
ARM=((35,29),(22,23),(3,11))
def feathers(spec,fn):
    g=G()
    for i,(u,tip,bend) in enumerate(spec):
        r=bez(*ARM,u); c=((r[0]+tip[0])/2+bend[0],(r[1]+tip[1])/2+bend[1]); g.over(fn(i,r,c,tip))
    return g
FAN=[(.20,(29,41),(-2,0)),(.36,(22,45),(-2,1)),(.52,(14,43),(-2,1)),(.68,(7,37),(-2,1)),(.84,(2,29),(-2,1)),(.97,(0,19),(-2,1))]

def vitral():
    L='#17121f'; g=G()
    glass=[('#7a0f2e','#c81e3a','#ff5a4e','#ffc0a0'),('#8a2406','#e2541a','#ff9a35','#ffe09a'),('#8f5a04','#e8a81c','#ffdc4a','#fffbd0'),
           ('#0f5a4c','#1fa57c','#66e0a0','#d8ffe0'),('#123a86','#2a72d8','#6cb8ff','#dcf4ff'),('#43207e','#7e3fd0','#b98aff','#efe0ff')]
    def f(i,r,c,t):
        p=glass[i]
        def col(u,s,d):
            if u>.12 and abs((d+s*2.2)%7.5)<1.05: return L          # chumbo atravessado
            if s>.35: return p[0] if u>.75 else p[1]
            if (d*1.0+s*3)%7.5>5.2 and s<.2: return p[3]            # reflexo por placa
            return p[2] if s<.05 else p[1]
        return blade(r,c,t,taper(3.7,.55),col,L)
    # rosácea atrás da cabeça
    ro=G()
    for x in range(CX-15,CX+1):
        for y in range(3,34):
            dx,dy=x-CX,y-18; d=math.hypot(dx,dy); a=(math.degrees(math.atan2(dx,-dy))%360)
            if d<=14.4:
                k=(a+15)%30; sec=int(((a+15)%360)//30)
                if d>13.3: c='#c8901c' if (dx+dy)>-6 else '#ffd95a'
                elif d>12.3: c=L
                elif d>7.6:
                    c=L if min(k,30-k)*math.pi/180*d<.62 or d<8.4 else [glass[4],glass[0]][sec%2][2 if d>10.4 else 1]
                elif d>6.8: c='#f0b936'
                else: c='#1f1644' if d>4.6 else '#33246a'
                ro.put(x,y,c)
    ro.outline(L)
    g.over(ro)
    # cauda: três lancetas
    for tip,c,p in(((25,58),(33,48),glass[5]),((31,67),(35,52),glass[4])):
        g.over(blade((37,39),c,tip,taper(2.9,.72,.15),lambda u,s,d,p=p:L if .2<u and abs(d%10-9)<.6 else(p[3] if s<-.35 and u>.5 else p[2] if s<.15 else p[1]),L))
    g.over(blade((39,39),(39,54),(39,76),taper(3.4,.72,.1),lambda u,s,d:L if abs(d%13-12)<.6 or(abs(s)<.12 and u<.4) else([glass[1],glass[0],glass[0]][min(2,int(d/13))][3 if s<-.5 else 2 if s<.25 else 1]),L))
    g.over(feathers(FAN,f))
    au=('#6e430c','#b87c1a','#f0b936','#fff0a8')
    g.over(blade(*ARM,lambda t:2.3-1.0*t,lambda u,s,d:au[3] if s>.45 else au[2] if s>-.2 else au[1],L))
    for u in(.2,.36,.52,.68,.84): x,y=bez(*ARM,u); g.put(round(x),round(y),'#ffffff'); g.put(round(x),round(y)+1,'#c81e3a')
    g.over(body({'#':L,'A':'#7a0f2e','B':'#c81e3a','C':'#8a5a10','D':'#b87c1a','E':'#f0b936','F':'#ffdc6a','G':'#fff0a8','H':'#fff0a8','I':'#ffffff'}))
    # peito de losangos
    g.art(35,32,["....L","...Lp","..Lpr","..Lrr","...Lr","....L"],{'L':L,'p':'#ffc0a0','r':'#ff5a4e'})
    # crista: arco gótico
    g.art(34,8,["....#g","....#G","...#gr","...#rR","..#grR","..#rRR",".#g#RR",".#Gr#R",".#grr#",".#Grr#","..#grr","..#Ggr","..#EGG","..#EGG"],{'#':L,'g':'#f0b936','G':'#fff0a8','r':'#ff5a4e','R':'#c81e3a','E':'#f0b936'})
    return g.mirror()

def caldeira():
    L='#15100e'; g=G(); br=('#5a3212','#a4682a','#dca24a','#ffe39a'); st=('#2b3440','#56687a','#93a8b6','#e2edf0'); cp=('#5a1e12','#a8431f','#e07a3c','#ffc08a')
    fire=['#fff8c8','#ffd23c','#ff8a1e','#e23a12']
    def f(i,r,c,t):
        p=st if i%2 else cp
        # jato na ponta
        dx,dy=t[0]-c[0],t[1]-c[1]; m=math.hypot(dx,dy); e=(t[0]+dx/m*5.5,t[1]+dy/m*5.5)
        j=blade((t[0]-dx/m*2,t[1]-dy/m*2),t,e,lambda u:2.1*(1-u)+.3,lambda u,s,d:fire[min(3,int(u*2.4+abs(s)*1.7))])
        b=blade(r,c,t,lambda u:2.9 if u<.9 else 2.0,lambda u,s,d:L if .3<u and abs(d%8-7)<.5 else (p[3] if s<-.55 else p[2] if s<.1 else p[1] if s<.65 else p[0]),L)
        x,y=bez(r,c,t,.62); b.put(round(x),round(y),L); b.put(round(x)-1,round(y)-1,p[3])
        return j.over(b)
    fan=[(.22,(29,38),(-1,0)),(.38,(22,41),(-1,1)),(.54,(15,39),(-1,1)),(.70,(9,34),(-1,1)),(.85,(5,27),(-1,1)),(.97,(5,18),(-1,0))]
    g.over(feathers(fan,f))
    # cauda: escapamento em gomos
    g.over(blade((38,38),(36,48),(33,57),lambda u:2.4,lambda u,s,d:L if d%4<1 else(st[3] if s<-.4 else st[2] if s<.2 else st[1]),L))
    g.over(blade((33,58),(32,62),(30,68),lambda u:2.3*(1-u)+.4,lambda u,s,d:fire[min(3,int(u*2.4+abs(s)*1.6))]))
    g.over(blade(*ARM,lambda t:2.5-.9*t,lambda u,s,d:L if abs(d%9-8)<.5 else(br[3] if s>.4 else br[2] if s>-.25 else br[1]),L))
    # engrenagem na articulação
    def gear(cx,cy,R):
        k=G()
        for x in range(cx-R-2,cx+R+3):
            for y in range(cy-R-2,cy+R+3):
                d=math.hypot(x-cx,y-cy); a=math.degrees(math.atan2(y-cy,x-cx))%45
                if d<=R-.6 or(d<=R+1 and 11<a<34):
                    k.put(x,y,L if d<.8 else br[0] if 1.4<d<2.3 else br[3] if(x-cx+y-cy)<-R*.7 else br[2] if x-cx+y-cy<R*.6 else br[1])
        return k.outline(L)
    g.over(gear(20,21,5))
    g.over(body({'#':L,'A':br[0],'B':br[1],'C':br[0],'D':br[1],'E':br[2],'F':cp[2],'G':br[3],'H':br[2],'I':'#fffbe0'}))
    # tronco: caldeira mais larga, com fornalha
    b=G()
    for x in range(31,CX+1):
        for y in range(30,42):
            if ((x-CX)/7.6)**2+((y-35.6)/5.9)**2<=1: b.put(x,y,br[3] if y<32 else br[2] if y<36 else br[1] if y<39 else br[0])
    b.outline(L); g.over(b)
    for x,y in((33,34),(33,37),(36,40),(36,31)): g.put(x,y,L)
    g.art(35,33,["..###",".#oyY","#####","#oyYW","#####",".#ryy","..###"],{'#':L,'o':'#ff8a1e','y':'#ffd23c','Y':'#fff8c8','W':'#ffffff','r':'#e23a12'})
    # óculos e placa da cabeça
    g.art(35,23,["#bBBb","#kkBb","kcCkb","kccke","#kk#e"],{'#':L,'k':L,'b':br[2],'B':br[3],'c':'#5fe0e8','C':'#e8ffff','e':br[2]})
    g.art(36,28,["##oO",".#oO",".#oO","..#o","...#"],{'#':L,'o':cp[2],'O':cp[3]})
    # crista: três chaminés e fumaça
    pipe=["#####","#sSn#",".#Sn#",".#Sn#",".#Sn#",".#Sn#",".#Sn#"]
    P={'#':L,'s':st[3],'S':st[2],'n':st[1]}
    g.art(37,9,["###","#sS","###",".#S",".#S",".#S",".#S",".#S",".#S",".#S",".#S",".#S","###","#bB"],{**P,'b':br[2],'B':br[3]})
    g.art(31,14,["####.","#sSn#","####.",".#Sn#",".#Sn#","..#S#","..#Sn","...#S","....#"],P)
    sm={'w':'#f2eee6','l':'#cfc9c4','d':'#9a949a'}
    g.art(36,2,[".ww.","wwwl","wlll",".ldd","..dd"],sm); g.art(29,6,[".ww.","wwwl","wlld",".dd."],sm); g.art(26,2,["ww","ld"],sm)
    g=g.mirror()
    return g

def fossil():
    L='#161226'; g=G(); bo=('#6b5a4c','#ad9a7e','#e2d6b4','#fffbe8'); sp=['#f0fff4','#86ffdc','#26d0c0','#1c7ab0','#3a3a92']
    rnd=random.Random(4)
    # membrana de fogo espectral entre os dedos
    HAND=bez(*ARM,.62)
    tips=[(28,41),(20,46),(11,44),(3,36),(0,24),(2,9)]
    roots=[bez(*ARM,.22),bez(*ARM,.42),HAND,HAND,HAND,HAND]
    m=G()
    for k in range(5):
        for q in range(9):
            v=q/8; r=tuple(roots[k][i]*(1-v)+roots[k+1][i]*v for i in(0,1)); t=tuple(tips[k][i]*(1-v)+tips[k+1][i]*v for i in(0,1))
            L1=(.60 if k<2 else .74)+.24*abs(2*v-1)+(.13 if q%2 else -.05); e=tuple(r[i]+(t[i]-r[i])*L1 for i in(0,1)); mid=((r[0]+e[0])/2-1.5,(r[1]+e[1])/2+1)
            m.over(blade(r,mid,e,lambda u,k=k:(1.9 if k<2 else 1.5)*(1-u*.8)+.35,lambda u,s,d,k=k:sp[min(4,int(u*4.0+(.9 if k<2 else .2)))]))
    g.over(m)
    for x,y,c in((8,49,2),(16,50,1),(25,46,3),(1,40,2),(4,43,3),(0,14,2),(31,46,2)): g.put(x,y,sp[c]); g.put(x,y+1,sp[min(4,c+1)])
    def bone(a,b,c,w,n):
        def wid(u):
            z=min(abs(u-k/n) for k in range(n+1))*n; return w+(.75 if z<.16 else 0)
        return blade(a,b,c,wid,lambda u,s,d:bo[3] if s<-.2 else bo[2] if s<.45 else bo[1],L)
    for r,t in list(zip(roots,tips))[2:]: g.over(bone(r,((r[0]+t[0])/2-1.5,(r[1]+t[1])/2+1),t,.75,3))
    a,b,c=ARM; 
    g.over(bone(HAND,((HAND[0]+27)/2,HAND[1]+3.4),(27,26),.6,1)); g.over(bone((27,25),(22,20),HAND,1.0,1)); g.over(bone((35,29),(31,30),(27,25),1.3,1))
    # cauda de vértebras com chama no fim
    for i,(x,y) in enumerate(((39,41),(39,45),(39,49),(39,53),(39,56),(39,59))):
        w=[3,3,2,2,1,1][i]
        for dx in range(-w,1): g.put(x+dx,y,bo[3] if dx>-w else bo[2]); g.put(x+dx,y+1,bo[1])
        g.put(x-w-1,y,L);g.put(x-w-1,y+1,L)
        for dx in range(-w,1): g.put(x+dx,y+2,L)
        for q in(2,3): g.put(x,y+q,bo[1]); g.put(x-1,y+q,L)
    g.over(blade((39,61),(39,66),(38.6,74),lambda u:2.4*(1-u)+.5,lambda u,s,d:sp[min(4,int(u*3.6+abs(s)*1.2))]))
    # caixa torácica com brasa dentro
    for x in range(33,CX+1):
        for y in range(30,41):
            if((x-CX)/6.4)**2+((y-35)/5.6)**2<=1:
                d=math.hypot((x-CX)*1.0,y-35.5); g.put(x,y,sp[0] if d<1.6 else sp[1] if d<2.9 else sp[2] if d<4.1 else L)
    for j,y in enumerate((30,33,36,39)):
        for x in range(33+(j==3)*2,CX+1):
            yy=y-round(1.6*((CX-x)/6)**2)+1; g.put(x,yy,bo[3] if x>35 else bo[2]); g.put(x,yy+1,L) if x<37 else None
    for y in range(29,41): g.put(CX,y,bo[2] if y%3 else bo[3])
    for y in range(31,39): g.put(32 if 32<y<38 else 33,y,L)
    # pernas
    g.art(32,39,["...#Bb",".#bB#.",".#B#..","#bB#..","#Bb#..","B#b#B.","b#B#b.","#.#.#."],{'#':L,'B':bo[3],'b':bo[1]})
    # pescoço e crânio
    g.art(36,26,["#bBB","##bB","#bBB",".#bB"],{'#':L,'B':bo[3],'b':bo[1]})
    g.art(33,15,["....###","..##BBB",".#BBBBB",".#BBBBB","#bB##BB","#b#ts#B","#b#ST#B",".#b##bB","..#bbB#","..##bB#","...#bBB","...##bB","....#bB",".....#b",".....##"],{'#':L,'B':bo[3],'b':bo[1],'t':sp[1],'s':sp[2],'S':sp[1],'T':sp[0]})
    # crista: chifres de osso com chama entre eles
    g.over(blade((36.4,17),(31,14),(30,5),lambda u:1.5*(1-u)+.3,lambda u,s,d:L if d%4<.8 and u>.2 else(bo[3] if s>0 else bo[1]),L))
    for a,b,c,w in(((38,16),(35.5,11),(36,5),1.6),((39,16),(39,9),(39,0),2.0)):
        g.over(blade(a,b,c,lambda u,w=w:w*(1-u)+.35,lambda u,s,d:sp[min(4,int(u*4))]))
    return g.mirror()

def saojoao():
    L='#1f1320'; g=G()
    cl=[('#a8123a','#f0344e','#ff8a8a'),('#0f5fa8','#2f9cf0','#a0dcff'),('#b87a08','#ffc820','#fff09a'),('#137a4a','#2fc46e','#a8f5b0'),('#7a2a9c','#c05ae0','#eeb0ff'),('#b84410','#ff7c22','#ffc080'),('#c0b8b0','#fffaf0','#ffffff')]
    def flag(x,y,w,h,c,sk):
        k=G()
        for j in range(h):
            for i in range(w):
                cut=j-(h-1)+min(i,w-1-i)      # rabo de andorinha
                if cut>0 and j>h-1-w//2 and cut>0: 
                    if cut>0 and (min(i,w-1-i)>(h-1-j)): continue
                k.put(x+i+round(sk*j),y+j,c[2] if i==0 or j==0 else c[0] if i==w-1 or j==1 and i==0 else c[1])
        k.outline(L); return k
    # três cordas de bandeirinhas, da de trás para a da frente
    ropes=[((33,31),(20,42),(2,31),7,3),((34,30),(18,34),(0,21),8,0),((35,28),(20,23),(2,10),8,5)]
    for a,b,c,n,o in ropes:
        for q in range(n):
            u=(q+.55)/n; x,y=bez(a,b,c,u); g.over(flag(round(x)-2,round(y)+1,5,8,cl[(q*2+o)%7],-.12-.12*u))
        g.over(blade(a,b,c,lambda t:.6,lambda u,s,d:'#fff3c8' if int(d)%3 else '#c89a4a'))
    # mastro da asa: madeira com fogo na ponta
    wd=('#5e3214','#9a5a26','#d08c48')
    g.over(blade(*ARM,lambda t:1.5-.4*t,lambda u,s,d:wd[2] if s>.1 else wd[1] if d%6>1 else wd[0],L))
    fl=['#fffbd0','#ffdc3c','#ff8c1c','#e03414']
    g.over(blade((4,12),(1.5,8),(3.5,1),lambda u:2.9*math.sin(math.pi*min(1,.28+u*.72))+.2,lambda u,s,d:fl[min(3,int(u*2.6+abs(s)*1.5))]))
    # corpo: balão junino de gomos
    b=G(); 
    for x in range(29,CX+1):
        for y in range(28,50):
            v=(y-28)/21; w=9.4*math.sin(math.pi*min(1,.18+v*.68))**.8 if v<=1 else 0
            if abs(x-CX)<=w:
                g_=abs(x-CX)/max(w,1); k=0 if g_<.34 else 1 if g_<.74 else 2
                c=[cl[2],cl[0],cl[1]][k] if y<35 or y>41 else [cl[0],cl[6],cl[3]][k]
                edge=abs(g_-.34)*w<.5 or abs(g_-.74)*w<.5
                b.put(x,y,L if y in(35,41) else c[0] if edge else c[2] if y<32 or(k==0 and 36<y<40) else c[1])
    b.outline(L); g.over(b)
    g.art(35,49,["#####","#wWWW","#####","..oyY","..royY"[:5],"...oy","....o"],{'#':L,'w':wd[1],'W':wd[2],'o':'#ff8c1c','y':'#ffdc3c','Y':'#fffbd0','r':'#e03414'})
    # fitas da cauda
    for (e,c) in(((27,62),cl[0]),((31,67),cl[3]),((23,56),cl[4])):
        g.p={**blade((34,48),((34+e[0])/2+3,54),e,lambda u:1.2,lambda u,s,d,c=c:c[2] if int(d/2.5)%2 else c[1],L).p,**g.p}
    # pernas
    g.art(30,45,["..#Ff",".#Ff#","#F#F#","#.#.#"],{'#':L,'F':'#ffb040','f':'#c86a14'})
    # cabeça do Moltres
    g.over(body({'#':L,'A':'#7a2010','B':'#e06020','C':'#a86a10','D':'#c88420','E':'#ffc030','F':'#ff9a40','G':'#fff080','H':'#ffc030','I':'#ffffff'},20,32,34,44))
    g.art(35,22,['#EGGG','#EGGG'],{'#':L,'E':'#ffc030','G':'#fff080'})
    # lenço xadrez
    g.art(33,31,["#rwrw#w","##wrwrw","..##wrw","....##r","......#"],{'#':L,'r':'#f0344e','w':'#fff6e8'})
    g.art(37,24,["...","...","..."],{})
    # chapéu de palha desfiado, com a crista de fogo por cima
    s=('#8a5a18','#d49a34','#f6cf68','#fff2b0')
    for a,bb,c,w in(((37,14),(32.5,11),(34,5),1.7),((38,14),(36,8),(37,2),1.8),((39,14),(39,7),(39,-1),2.0)):
        g.over(blade(a,bb,c,lambda u,w=w:w*(1-u)+.4,lambda u,s_,d:fl[min(3,int(u*3.2+abs(s_)*.9))]))
    g.art(26,13,["........######","........#HhsHh","........#hsHhs","........#rrRrr",".#..#####rRrrR","#s##hHhsHhsHhs",".#hHsHhHsHhHsH","#sh#HhsHhhsHhH","..#.##shHhshHh",".....#.#######"],{'#':L,'s':s[1],'h':s[2],'H':s[3],'r':'#f0344e','R':'#a8123a'})
    return g.mirror()

def peixeleao():
    L='#1c0a1c'; g=G(); cr=('#c79a86','#f3d9bd','#fffaf0'); mr=('#4a0c22','#8c1a2e','#cc3a34'); mb=('#6a1f5c','#b8407a','#f0789a','#ffb8b0')
    tips=[(29,46),(23,51),(15,51),(8,47),(2,40),(0,31),(0,21),(3,11),(9,4)]; us=[.10,.18,.26,.34,.42,.5,.58,.66,.74]
    rs=[bez(*ARM,u*1.05) for u in us]
    ctr=lambda r,t:((r[0]+t[0])/2-(2.2 if t[1]>25 else -.6),(r[1]+t[1])/2+(-1.2 if t[1]>25 else 3))
    m=G()
    # membrana entre os raios, em recorte côncavo
    for k in range(8):
        for q in range(13):
            v=q/12; r=tuple(rs[k][i]*(1-v)+rs[k+1][i]*v for i in(0,1)); t=tuple(tips[k][i]*(1-v)+tips[k+1][i]*v for i in(0,1)); c=ctr(r,t)
            e=bez(r,c,t,.50+.34*(2*v-1)**2); mid=bez(r,c,t,.28)
            m.over(blade(r,mid,e,lambda u:1.0,lambda u,s,d,v=v:mb[3] if u>.93 else mb[0] if int(d+v*2)%7==0 else mb[2] if u>.6 else mb[1]))
    m.outline(L); g.over(m)
    # raios listrados com ponta solta
    for r,t in zip(rs,tips):
        g.over(blade(r,ctr(r,t),t,lambda u:1.15*(1-u)+.35,lambda u,s,d:(mr[1] if s>0 else mr[2]) if int(d/4.6)%2 else(cr[2] if s<.2 else cr[1]),L if t[1]>48 or t[1]<12 else None))
    # cauda: leque
    for t in((30,66),(34,70)): g.over(blade((39,42),(36,54),t,taper(2.6,.75,.3),lambda u,s,d:mb[1] if s>.45 else (mr[2] if int(d/5)%2 else cr[2]) if u<.62 else mb[3] if u>.93 else mb[2],L))
    g.over(blade((39,42),(39,56),(39,72),taper(2.6,.75,.3),lambda u,s,d:(mr[2] if int(d/5)%2 else cr[2]) if u<.62 else mb[3] if abs(s)<.3 or u>.93 else mb[2],L))
    # braço listrado
    g.over(blade(*(ARM[0],(27,25),(16,19)),lambda t:2.6-1.2*t,lambda u,s,d:(mr[2] if s>0 else mr[1]) if int(d/2.6)%2 else(cr[2] if s>-.1 else cr[0]),L))
    # corpo com listras do peixe-leão
    P={'#':L,'A':mr[0],'B':mr[1],'C':cr[0],'D':cr[0],'E':cr[1],'F':mb[2],'G':cr[2],'H':cr[1],'I':'#ffffff'}
    g.over(body(P))
    for (x,y),k in BASE.items():
        if 32<=x<=CX and 29<=y<=41 and k in'CDEGF':
            q=y+round(abs(CX-x)*.55)
            if q%6<2: g.put(x,y,mr[2] if k in'GE' else mr[1])
    # espinhos dorsais
    for r,c,t in(((36,23),(29,20),(26,12)),((37,21),(33,14),(32.4,4)),((39,20),(39,10),(39,-1))):
        g.over(blade(r,c,t,lambda u:1.25*(1-u)+.4,lambda u,s,d:mr[2] if int(d/4.2)%2 else cr[2],L))
    # membrana baixa da crista + rosto
    g.art(33,14,["....#mM","...#mMM","...#mMM","..#mMMM","..#mMMp","...#mMp","...#mpp"],{'m':mb[1],'M':mb[2],'p':mb[3],'#':L})
    g.art(34,21,[".#CCCC","#CCCCC","#rrrCC","#yKrCC","#rrCco",".#CcoO","..##oO","...#oO","...#oO","....#o",".....#"],{'#':L,'K':L,'r':mr[1],'C':cr[2],'c':cr[1],'y':'#ffe45a','o':'#d8702c','O':'#ffb45a'})
    # tentáculos sobre os olhos
    g.over(blade((36,23),(32,24),(31,29),lambda u:.7,lambda u,s,d:mb[2] if u<.75 else mb[3],L))
    return g.mirror()

ALL=[('VITRAL',vitral),('CALDEIRA',caldeira),('FÓSSIL',fossil),('SÃO JOÃO',saojoao),('PEIXE-LEÃO',peixeleao)]
def sheet():
    from PIL import ImageDraw,ImageFont
    import random
    out=os.path.join(ROOT,'docs','skins-moltres'); os.makedirs(out,exist_ok=True)
    f=lambda n,b=True:ImageFont.truetype(os.path.join(ROOT,'assets/fonts','Silkscreen-%s.ttf'%('Bold' if b else 'Regular')),n)
    info=[('ORIGINAL','para comparar'),('VITRAL','asas de vidro e chumbo, rosácea'),('CALDEIRA','fornalha, engrenagens e jatos'),('FÓSSIL','ossos e fogo espectral'),('SÃO JOÃO','bandeirinhas, balão e chapéu'),('PEIXE-LEÃO','a chama virou nadadeira')]
    ims=[Image.open(SRC).convert('RGBA').crop((0,0,W,H))]+[fn().img() for _,fn in ALL]
    K,PW,PH=6,520,600; sh=Image.new('RGBA',(PW*3,PH*2),(24,22,34,255)); d=ImageDraw.Draw(sh); d.fontmode='1'
    for i,(im,(n,t)) in enumerate(zip(ims,info)):
        x,y=i%3*PW,i//3*PH; d.rectangle((x+8,y+8,x+PW-9,y+PH-9),fill=(74,86,92,255))
        rnd=random.Random(i)
        for _ in range(70):
            a,b=rnd.randrange(2,80),rnd.randrange(2,82); d.rectangle((x+8+a*K,y+8+b*K,x+7+(a+rnd.choice((1,2,3)))*K,y+7+(b+1)*K),fill=(82,95,100,255))
        d.rectangle((x+8,y+508,x+PW-9,y+PH-9),fill=(24,22,34,255))
        sh.alpha_composite(im.resize((W*K,H*K),0),(x+20,y+30-(0)) )
        d.text((x+22,y+514),n,font=f(32),fill=(255,224,138,255)); d.text((x+22,y+556),t,font=f(16,False),fill=(214,214,226,255))
        if i: im.save(os.path.join(out,['','vitral','caldeira','fossil','sao-joao','peixe-leao'][i]+'.png'))
    sh.convert('RGB').save(os.path.join(out,'previa.png'))
if __name__=='__main__': sheet()
