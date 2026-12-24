"""Skin Caldeira do Moltres (146): ave a vapor de latão, cobre e aço. Desenha 4 poses (asas no meio, em cima, embaixo e ataque)
em 5 direções na grade nativa; o resto é espelho. Monta Idle, Walk, Shoot e Charge achando em cada quadro da folha original a pose
e o deslocamento, então a geometria é a de data/sprites_meta.json. Grava assets/pokemon/146/caldeira/ (a brilhante em s/) e a
prévia em docs/skins-moltres/caldeira/. Plano: docs/plans/2026-12-23-skin-caldeira-moltres.md.

    python3 tools/paint_moltres_caldeira.py
"""
import math, os
from PIL import Image
ROOT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..')
DEX=os.path.join(ROOT,'assets/pokemon/146')
W,H,CX=80,96,39
PAD=24 # folga em volta do quadro: a pose de ataque passa dos 80 px
def rgb(h): h=h.lstrip('#'); return tuple(int(h[i:i+2],16) for i in (0,2,4))+(255,)
class G:
    def __init__(s): s.p={}
    def put(s,x,y,c):
        if c and -PAD<=x<W+PAD and -PAD<=y<H+PAD: s.p[(int(x),int(y))]=c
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
        im=Image.new('RGBA',(W+2*PAD,H+2*PAD))
        for (x,y),c in s.p.items(): im.putpixel((x+PAD,y+PAD),rgb(c))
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
L='#170f12'
BR=['#4a2612','#8a521e','#c8882c','#f2c254','#fff2b8']; CP=['#4c1814','#8e3420','#cc6034','#f4985a','#ffd8a4']
ST=['#232a3a','#44546a','#7990a6','#b6ccd8','#f4fbfb']; FI=['#fffbe0','#ffe25c','#ffa226','#ee5818','#ac2814']; GL=['#0e5464','#38c8dc','#dcffff']; RD=['#6c1020','#c4283a','#ff7a72']
PAL={'#':L,'g':GL[0],'G':GL[1],'W':GL[2],'r':RD[0],'R':RD[1],'P':RD[2]}
for i in range(5): PAL['12345'[i]]=BR[i]; PAL['abcde'[i]]=CP[i]; PAL['vwxyz'[i]]=ST[i]; PAL['mnopq'[i]]=FI[i]
def A(g,x,y,rows): g.art(x,y,rows,PAL)
def D(a): return math.cos(math.radians(a)),math.sin(math.radians(a))
def rod(a,b,hw,col,edge=L):
    """Peça reta a-b; col(t,s,d): s=-1 no lado da luz (cima/esquerda), 1 no lado da sombra."""
    g=G(); dx,dy=b[0]-a[0],b[1]-a[1]; ln=math.hypot(dx,dy) or 1; dx/=ln; dy/=ln; px,py=dy,-dx
    if px*-.45+py*-1<0: px,py=-px,-py
    m=9
    for x in range(int(min(a[0],b[0]))-m,int(max(a[0],b[0]))+m+1):
        for y in range(int(min(a[1],b[1]))-m,int(max(a[1],b[1]))+m+1):
            d=(x-a[0])*dx+(y-a[1])*dy; s=-((x-a[0])*px+(y-a[1])*py)
            if -.5<=d<=ln+.5:
                w=hw(max(0,min(1,d/ln)))
                if abs(s)<=w: g.put(x,y,col(max(0,min(1,d/ln)),s/w,d))
    return g.outline(edge) if edge else g
def tube(M,band=0,off=0):
    def c(t,s,d):
        if band and (d+off)%band<1: return M[0]
        return M[4] if -.62<s<-.18 else M[3] if s<-.18 else M[2] if s<.35 else M[1]
    return c
def mid(M):
    return lambda t,s,d:M[4] if abs(s)<.28 else M[3] if abs(s)<.6 else M[2] if abs(s)<.86 else M[1]
def flame(p,a,n,w=2.0):
    ux,uy=D(a); return rod(p,(p[0]+ux*n,p[1]+uy*n),lambda t:w*(1-t)**.8+.35,lambda t,s,d:FI[min(4,int(t*3.6+abs(s)*1.3))],None)
def plate(p,a,n,M,w,jet,fr=0):
    """Pena de metal: chapa chanfrada, junta, rebite, bocal e jato."""
    ux,uy=D(a); e=(p[0]+ux*n,p[1]+uy*n); g=flame((e[0]+ux*1.5,e[1]+uy*1.5),a,jet,w*.72)
    def c(t,s,d):
        r=n-d
        if r<1.6: return ST[3] if s<-.2 else ST[1]                # bocal
        if r<2.7: return L
        if n>9 and abs(d-n*.6)<.5: return M[0]                    # junta das duas chapas
        return M[4] if s<-.55 and d>n*.6 else M[3] if s<-.1 else M[2] if s<.55 else M[1]
    b=rod(p,e,lambda t:w*(.8+.2*min(1,t*2.4)) if t<.93 else w*.8,c)
    return g.over(b)
def gear(c,R,rot):
    g=G(); cx,cy=c
    for x in range(int(cx-R-3),int(cx+R+4)):
        for y in range(int(cy-R-3),int(cy+R+4)):
            dx,dy=x-cx,y-cy; d=math.hypot(dx,dy); a=(math.degrees(math.atan2(dy,dx))+rot)%45; li=-(dx*.5+dy)/max(R,1)
            if d<=R-.4 or(d<=R+1.25 and a<24):
                if d<1: k=ST[4]
                elif d<1.9: k=L
                elif d>R-.4: k=BR[3] if li>0 else BR[1]
                elif d>R-1.5: k=BR[4] if li>.45 else BR[3] if li>0 else BR[2]
                else: k=BR[2] if li>0 else BR[1]
                g.put(x,y,k)
    return g.outline(L)
def lerp(a,b,t): return(a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t)
def wing(S,E,T,a0,a1,l0,lm,l1,fr,n=6,jet=4,far=False,w=2.7,u0=.13):
    g=G(); la,lb=math.dist(S,E),math.dist(E,T); at=lambda u:lerp(S,E,u*(la+lb)/la) if u*(la+lb)<=la else lerp(E,T,(u*(la+lb)-la)/lb)
    us=[u0+(.98-u0)*i/(n-1) for i in range(n)]
    for i,u in enumerate(us):                                    # remiges: cobre e aço alternados
        k=i/(n-1); a=a0+(a1-a0)*k; ln=(l0+(lm-l0)*math.sin(k*math.pi/1.3)) if k<.65 else lm+(l1-lm)*((k-.65)/.35)
        g.over(plate(at(u),a,ln,CP if i%2==0 else ST,w,jet+((i*3+fr*2)%3)-1,fr))
    g.over(rod(E,T,lambda t:2.0-.6*t,tube(BR,7,3))); g.over(rod(S,E,lambda t:2.3,tube(BR,7)))
    ux,uy=(T[0]-E[0])/lb,(T[1]-E[1])/lb
    g.over(rod(T,(T[0]+ux*2.6,T[1]+uy*2.6),lambda t:1.5*(1-t)+.35,lambda t,s,d:RD[2] if s<-.1 else RD[1]))   # ponteira esmaltada
    if far:
        for _ in range(2): g.p={k:SH.get(v,v) for k,v in g.p.items()}
    else: g.over(gear(E,3.4,fr*22.5))
    return g
AN=[ST[0],ST[1],ST[2],ST[2],ST[3]] # aro da fornalha, sem brilho estourado
SH={}
for M in(BR,CP,ST,RD): 
    for i in range(len(M)-1,0,-1): SH[M[i]]=M[i-1]
def sphere(c,rx,ry,M,ang=0,lx=-.25,ly=-1.0):
    g=G(); ca,sa=D(ang); cx,cy=c
    for x in range(int(cx-rx-3),int(cx+rx+4)):
        for y in range(int(cy-rx-3),int(cy+rx+4)):
            dx,dy=x-cx,y-cy; u=(dx*ca+dy*sa)/rx; v=(-dx*sa+dy*ca)/ry
            if u*u+v*v<=1:
                q=(dx*lx+dy*ly)/ry; g.put(x,y,M[4] if q>.62 and u*u+v*v<.8 else M[3] if q>.18 else M[2] if q>-.35 else M[1] if q>-.75 else M[0])
    return g.outline(L)
def pipe(a,b,hw,M,band=True,eixo=False):
    """Chaminé de a (base) até b (boca), com lábio largo e faixa esmaltada."""
    n=math.dist(a,b)
    def c(t,s,d):
        r=n-d
        if r<1.4: return M[4] if s<-.1 else M[3]
        if r<2.4: return L
        if eixo: return (RD[2] if abs(s)<.4 else RD[1]) if band and 3.6<r<5.6 else mid(M)(t,s,d)
        if band and 3.6<r<5.6: return RD[2] if s<-.35 else RD[1] if s<.4 else RD[0]
        return M[4] if -.7<s<-.2 else M[3] if s<0 else M[2] if s<.5 else M[1]
    return rod(a,b,lambda t:hw+(.9 if (1-t)*n<1.8 else 0),c)
SM=['#fbf6ec','#d8d2d0','#a49ea8']
def puff(x,y,r):
    g=G()
    for i in range(int(x-r-1),int(x+r+2)):
        for j in range(int(y-r-1),int(y+r+2)):
            if (i-x)**2+(j-y)**2<=r*r+.3: q=(i-x)*.4+(j-y); g.put(i,j,SM[0] if q<-.1*r else SM[1] if q<.6*r else SM[2])
    return g
def rivets(g,pts):
    for x,y in pts: g.put(x,y,BR[0]); g.put(x,y-1,BR[4])
# ------------------------------------------------------------------ frente
FW=[((33.5,29),(22,22),(11,14),92,190,12,16,7),((34,30.5),(27,20),(21.5,9),112,236,11,16,5),None,((33,29),(22.5,32.5),(13,42),84,112,11,16,12)]
FW[2]=FW[0]; HY=[0,2,0,-1,6]; JT=[3,2,3,4,6]
FW.append(((33.5,32),(20,26),(7,21),84,188,11,17,8))
def legs(g,y,back=False):
    A(g,30,y,["..####.",".#2443#",".#1332#","..#11#.","..#yx#.","..#yx#.",".#3441#","#34#43#","#4#3#4#","#e#e#e#",".#.#.#."] if not back else ["..####.",".#2443#",".#1332#","..#11#.","..#yx#.","..#yx#.",".#3441#",".#3432#","#4##4#4","#e#.#e#",".#...#."])
def smoke_v(fr,xs,y):
    g=G()
    for k,(x,r0) in enumerate(xs):
        for q in range(2):
            t=((fr+(k==1)*2)%4)/4+q
            if t<1.6: yy=y[k]-1.5-t*4.0; g.over(puff(x+(k-1)*t*1.2,max(yy,1.4),min(r0*(.6+.35*t),max(yy,1.2))))
    return g
def front(ps,fr):
    q=int(fr)%4; g=G(); h=HY[ps]; b0=[0,0,0,0,3][ps]
    g.over(flame((39,47+b0),90,9+[0,2,1,3][q],2.6))                # escapamento da cauda
    g.over(rod((39,40+b0),(39,47+b0),lambda t:2+1.6*t,lambda t,s,d:L if 4<d<5 else mid(ST)(t,s,d)))
    g.over(wing(*FW[ps],fr,jet=JT[ps]+(q%2)))
    b=sphere((39,35.5+b0),8,6.9,BR,lx=0); g.over(b)
    for x in range(31,40):                                       # cinta de cobre com rebites
        for y in(40+b0,): 
            if (x,y) in b.p and b.p[(x,y)]!=L: g.put(x,y,CP[2])
            if (x,y+1) in b.p and b.p[(x,y+1)]!=L: g.put(x,y+1,CP[1])
    g.over(sphere((39,35.5+b0),4.9,4.9,AN,lx=0))
    glow=FI[0] if ps==4 else FI[1-q%2]
    A(g,35,32+b0,["..###",".#ppo","#ponm","#####","#onmm","#####","#ppon",".#qpp","..###"])
    for y in(34+b0,36+b0): g.put(39,y,glow); g.put(38,y,glow)
    rivets(g,((33,33+b0),(32,36+b0),(34,39+b0)))
    legs(g,40+b0-(ps==4))
    # chaminés, pescoço e cabeça
    g.over(pipe((35.5,22+h),(31.5,14+h),1.3,ST)); g.over(pipe((39,21+h),(39,10+h),1.6,CP,eixo=True))
    for y in range(28+h,31): g.put(35,y,L); g.put(36,y,BR[1]); g.put(37,y,BR[2])
    A(g,33,19+h,["...####","..#2344",".#23445",".#bcdde",".#a####","#2##G#4","#3#WG#4","#2#gG#d",".#1###d","..#21#d","..##bcd","...#bcd","....#cd","....#bc",".....#c",".....#b","......#"])
    g.mirror()
    return smoke_v(fr,[(31,1.3),(39,2.2),(47,1.3)],[13+h,9+h,13+h]).over(g)
# ------------------------------------------------------------------ costas
BW=[((33.5,29),(21.5,21.5),(11,15),92,188,12,16,7),((34,30.5),(26.5,20),(20.5,9.5),112,232,11,16,5),None,((33.5,28),(21.5,30.5),(11,38.5),86,116,11,16,12)]
BW[2]=BW[0]; BW.append(((33.5,24),(20,18.5),(7.5,14),86,186,11,17,8))
def backv(ps,fr):
    q=int(fr)%4; g=G(); h=[0,2,0,-2,-3][ps]; b0=[0,0,0,0,-5][ps]
    g.over(wing(*BW[ps],fr,jet=JT[ps]+(q%2)))
    legs(g,41+b0,True)
    b=sphere((39,35+b0),8,7.4,BR,lx=0); g.over(b); rivets(g,((33,32+b0),(32,35+b0),(33,38+b0),(36,29+b0)))
    # leque da cauda, por cima do corpo
    g.over(flame((39,54+b0),90,7+[0,2,1,3][q],2.4))
    g.over(plate((37,40+b0),118,15,ST,2.2,2+q%2)); g.over(plate((38,40+b0),103,17,CP,2.3,2+(q+1)%2))
    g.over(rod((39,39+b0),(39,54+b0),lambda t:1.9+1.3*t*t,lambda t,s,d:L if 11<d<12 or 5<d<6 else mid(BR)(t,s,d)))
    # volante esmaltado
    for x in range(33,40):
        for y in range(28+b0,42+b0):
            Y=y-b0; d=math.hypot(x-39,Y-35)
            if d<=5: g.put(x,y,L if d>4.6 else (RD[2] if Y<33 else RD[1] if Y<38 else RD[0]) if d>3.3 else ST[4] if d<.8 else (RD[1] if d>1.2 else ST[2]) if x==39 or Y==35 else BR[0] if d>1.6 else L)
    g.over(pipe((35.5,22+h),(31.5,14+h),1.3,ST))
    for y in range(26+h,30+b0): g.put(35,y,L); [g.put(x,y,(BR[1] if x==36 else BR[2] if x==37 else BR[3]) if y%2 else BR[0]) for x in range(36,40)]
    A(g,33,18+h,["...####","..#2344",".#23445",".#23445",".#bcdde","#a#bbcc","#2#1233",".#11233",".##1123","..##112","....###"])
    g.over(pipe((39,24+h),(39,10+h),1.6,CP,eixo=True))
    g.mirror()
    return smoke_v(fr,[(31,1.3),(39,2.2),(47,1.3)],[13+h,9+h,13+h]).over(g)
# ------------------------------------------------------------------ lado (olhando para a direita)
SW=[((39,31),(32,22.5),(23.5,15),174,206,11,17,10),((39,31.5),(32.5,20.5),(28.5,10.5),176,226,11,16,9),None,((39.5,33),(41,43.5),(39,54),170,132,12,15,11)]
SF=[((45,30),(43,20.5),(38,12),186,228,7,10,6),((45,30),(43.5,18.5),(41.5,10),190,238,7,9,6),None,((45,35),(47.5,42),(46.5,49),146,110,5,8,6)]
SW[2]=SW[0]; SF[2]=SF[0]; SW.append(((39,32.5),(29,27.5),(18.5,25.5),166,190,11,16,10)); SF.append(((46,31),(49,19.5),(46.5,8),196,236,8,12,7))
def side(ps,fr):
    qf=int(fr)%4; g=G(); h=[0,2,0,-2,7][ps]; hx=[0,0,0,0,2][ps]
    g.over(wing(*SF[ps],fr,n=4,jet=max(2,JT[ps]+(qf%2)-2),far=True,w=2.2))
    # cauda: leque + bocal
    g.over(flame((20,37),176,8+[0,2,1,3][qf],2.4)); g.over(plate((33,40.5),166,13,CP,2.2,2+(qf+1)%2))
    g.over(rod((35,37.5),(21,37),lambda t:2+1.3*t*t,lambda t,s,d:L if 10<d<11 or 5<d<6 else tube(BR)(t,s,d)))
    # pernas recolhidas
    for o,dk in((2.5,True),(0,False)):
        k=G(); k.over(rod((38+o,41-o*.4),(33+o,44-o*.4),lambda t:2.0-.5*t,tube(BR))); k.over(rod((33+o,44-o*.4),(29+o,46.5-o*.4),lambda t:1.0,tube(ST)))
        k.art(int(22+o),int(44-o*.4),["..#####","##5432#","#e#####",".#e432#","#e##33#",".######"],PAL)
        if dk: k.p={q:SH.get(v,v) for q,v in k.p.items()}
        g.over(k)
    # pescoço: mangueira de gomos
    hy=24+h
    g.over(blade((46,32),(50+hx,30+h*.4),(56+hx,hy+1),lambda t:2.7-.6*t,lambda t,s,d:CP[0] if d%2.8<.9 else CP[4] if s>.35 else CP[3] if s>-.3 else CP[1],L))
    # caldeira deitada: casco, cinta de cobre, fornalha no peito
    b=sphere((40.5,36.3),10,6.7,BR,-22)
    ca,sa=D(-22)
    for (x,y),k in list(b.p.items()):
        u=(x-40.5)*ca+(y-36.3)*sa
        if k!=L and -5.6<u<-3.6: b.p[(x,y)]=L if u<-5 else {BR[4]:CP[4],BR[3]:CP[3],BR[2]:CP[2],BR[1]:CP[1],BR[0]:CP[0]}[k]
    g.over(b)
    g.over(sphere((45,36),4.3,4.3,AN))
    A(g,42,33,["..####.",".#ppo##","#ponnn#","#######","#onmmn#","#######",".#qppo#","..####."])
    rivets(g,((40,41),(43,42)))
    g.over(wing(*SW[ps],fr,n=4 if ps==3 else 5,jet=JT[ps]+(qf%2),u0=.40 if ps==3 else .13))
    g.over(sphere((SW[ps][0][0],SW[ps][0][1]),2.7,2.7,BR)); g.put(round(SW[ps][0][0]),round(SW[ps][0][1]),L)
    # chaminés em crista, para trás
    g.over(pipe((57+hx,hy-2),(46.5+hx,hy-7),1.3,ST)); g.over(pipe((61+hx,hy-4),(60+hx,hy-12.5),1.2,ST)); g.over(pipe((58.5+hx,hy-4),(53.5+hx,hy-14),1.6,CP))
    A(g,53+hx,hy-6,["...#####......","..#234554#....",".#23455554#...",".#bccddddde#..","#a#######3#...","#2#gGWG#4###...","#2#gGGW#3dee##.",".#1#ggG#cdddde#",".#11###1#bccddd#","..#1122#.##bbcd#","...####....##bd#","............#b#.",".............#.."])
    s=G()
    for k,(x,y,r0) in enumerate(((46,hy-8,1.2),(53,hy-15,2.1),(60,hy-14,1.2))):
        for q in range(2):
            t=((fr+k*1.5)%4)/4+q
            if t<1.6: s.over(puff(x+hx-1-t*4.5,y-1.5-t*2.6,r0*(.55+.35*t)))
    return s.over(g)


# ------------------------------------------------------------------ diagonais (para a direita)
def dark(g):
    g.p={q:SH.get(v,v) for q,v in g.p.items()}; return g
def smoke_d(fr,pts,dx,dy):
    g=G()
    for k,(x,y,r0) in enumerate(pts):
        for q in range(2):
            t=((fr+(k==0)*2)%4)/4+q
            if t<1.6: g.over(puff(x-t*dx,y-1.5-t*dy,r0*(.6+.35*t)))
    return g
def hose(a,b,c): return blade(a,b,c,lambda t:2.8-.6*t,lambda t,s,d:CP[0] if d%2.8<.9 else CP[4] if s>.35 else CP[3] if s>-.3 else CP[1],L)
DL=[((37,31),(26,21.5),(14.5,14.5),98,188,12,16,8),((37.5,32),(30,20.5),(24.5,9.5),108,222,11,16,7),None,((37,31),(26.5,35.5),(18,46),86,116,11,15,11),((39,34),(26,28.5),(10,23.5),92,186,11,16,9)]
DR=[((47,30),(56.5,22.5),(66,14.5),82,-8,8,12,6),((47,31),(55,20),(61,9.5),74,-40,8,12,5),None,((47,33),(57,36),(64.5,46),98,70,8,13,11),((51,33),(60.5,27),(71,21),88,2,9,13,7)]
DB=[(0,0),(0,1),(0,0),(0,0),(4,4)]                      # corpo
DH=[(0,0),(1,2),(0,0),(0,-3),(5,8)]                     # cabeça
def diagf(ps,fr):
    q=int(fr)%4; g=G(); bx,by=DB[ps]; hx,hy=DH[ps]
    g.over(dark(wing(*DR[ps],fr,n=5,jet=JT[ps]+q%2-1,w=2.3)))
    # escapamento, atrás e à esquerda
    ex,ey=30+bx,42+by; g.over(flame((ex-1,ey+1),142,7+[0,2,1,3][q],2.4)); g.over(rod((37+bx,37+by),(ex,ey),lambda t:2+1.5*t,lambda t,s,d:L if 4<d<5 else tube(ST)(t,s,d)))
    g.over(wing(*DL[ps],fr,jet=JT[ps]+q%2))
    k=G(); legs(k,40+by); lg=G()
    for (x,y),c in k.p.items(): lg.put(x+13+bx,y-1,c)
    g.over(dark(lg)); lg=G()
    for (x,y),c in k.p.items(): lg.put(x+4+bx,y,c)
    g.over(lg)
    g.over(sphere((41.5+bx,35.5+by),8.6,7.0,BR,-14)); g.over(sphere((44+bx,36+by),4.4,4.7,AN))
    A(g,41+bx,33+by,["..####.",".#ppo##","#ponnn#","#######","#onmmn#","#######",".#qppo#"])
    glow=FI[0] if ps==4 else FI[1-q%2]
    for x in(44,45): g.put(x+bx,37+by,glow)
    rivets(g,((35+bx,35+by),(36+bx,38+by),(39+bx,41+by),(37+bx,32+by)))
    X,Y=44+hx,20+hy
    g.over(hose((42+bx,31+by),(44+hx*.6,29+hy*.5),(48+hx,27+hy)))
    g.over(pipe((X+3,Y+3),(X-4.5,Y-4),1.3,ST)); g.over(pipe((X+8,Y+2),(X+9.5,Y-7),1.2,ST)); g.over(pipe((X+5.5,Y+2),(X+2,Y-9.5),1.6,CP))
    A(g,X,Y,["....#####...","..##3455#...",".#2344555#..",".#bccddddd#.","#a#########.","#2#gWG#WG#..","#2#gGG#gG##.","#1#ggG##dde#",".#1###bccdd#","..#112##bcd#","...###..#bc#",".........#b#","..........#."])
    return smoke_d(fr,((X+1.5,Y-10.5,2.1),(X-5,Y-5,1.2),(X+9.5,Y-8,1.2)),3.2,3.6).over(g)
KL=[((37,30),(29,20),(20.5,12),100,192,11,16,8),((37.5,31),(31,19),(24.5,8.5),108,222,11,16,7),None,((38,30),(29,31.5),(19.5,36.5),100,150,9,12,9),((38,25),(29,17.5),(17,11),98,190,11,16,8)]
KR=[((46,31),(56,26),(65.5,21),84,2,10,14,7),((46,31),(56,23.5),(64,15),76,-32,10,14,6),None,((46,31),(55,37),(60,48),112,84,10,13,11),((46,26),(58,22.5),(70,21),94,4,10,15,8)]
KB=[(0,0),(0,1),(0,0),(0,0),(1,-5)]; KH=[(0,-1),(0,2),(0,-1),(1,-2),(5,-1)]
def diagb(ps,fr):
    q=int(fr)%4; g=G(); bx,by=KB[ps]; hx,hy=KH[ps]
    X,Y=42+hx,14+hy                                     # a cabeça fica do outro lado do corpo
    h=G(); h.over(hose((43+bx,31+by),(45+hx*.5,28+by*.6),(47+hx,24+hy)))
    h.over(pipe((X+8,Y+3),(X+10,Y-5),1.2,ST))
    A(h,X,Y,["...#####.....",".##34554#....","#2344555#....","#2344554#....","#bccddddd##..","aabbccdd#GG#.","#1122334#gG##","#1112233##dde",".#112233#bcd#","..##112##.#b#","....###....#."])
    h.over(pipe((X+2,Y+4),(X-4,Y-4),1.3,ST)); h.over(pipe((X+5,Y+2),(X+3.5,Y-8),1.6,CP))
    g.over(h)
    g.over(wing(*KR[ps],fr,jet=JT[ps]+q%2)); g.over(wing(*KL[ps],fr,jet=JT[ps]+q%2))
    k=G(); legs(k,40+by,True)
    for ox,oy,d in((7,1,True),(0,0,False)):
        lg=G()
        for (x,y),c in k.p.items(): lg.put(x+ox+bx,y+oy,c)
        g.over(dark(lg) if d else lg)
    g.over(sphere((41.5+bx,35+by),8.4,7.3,BR,-14)); rivets(g,((47+bx,33+by),(48+bx,36+by),(46+bx,39+by),(38+bx,30+by)))
    # leque da cauda, para trás e à esquerda
    cx,cy=37+bx,39+by; ax,ay=D(146); tx,ty=cx+ax*13,cy+ay*13
    g.over(plate((cx+1,cy+1),124,13,ST,2.1,2+q%2)); g.over(plate((cx,cy-1),166,13,CP,2.2,2+(q+1)%2))
    g.over(flame((tx,ty),146,7+[0,2,1,3][q],2.4)); g.over(rod((cx,cy),(tx,ty),lambda t:1.9+1.3*t*t,lambda t,s,d:L if 10<d<11 or 5<d<6 else tube(BR)(t,s,d)))
    # volante esmaltado, de viés
    for x in range(32,48):
        for y in range(26,44):
            u,v=(x-40)/.86,y-35; d=math.hypot(u,v)
            if d<=5.1: g.put(x+bx,y+by,L if d>4.5 else (RD[2] if v<-2 else RD[1] if v<3 else RD[0]) if d>3.2 else ST[4] if d<.8 else (RD[1] if d>1.2 else ST[2]) if x==40 or y==35 else BR[0] if d>1.6 else L)
    return smoke_d(fr,((X+3,Y-8.5,2.1),(X-4.5,Y-5,1.2),(X+10,Y-6,1.2)),1.6,3.8).over(g)

# ------------------------------------------------------------------ folhas
VIEWS=(front,diagf,side,diagb,backv)                    # linhas 0..4; 5, 6 e 7 espelham 3, 2 e 1
SHEETS={'Idle':(80,96,4),'Walk':(80,96,4),'Shoot':(96,96,16),'Charge':(96,104,10)}
BS=['#0e1018','#262b3a','#474f66','#7f89a4','#dfe6f4']; CS=['#170f3c','#30307c','#5464c4','#8fa4f4','#dce6ff']
FS=['#f6ffff','#a4f2ff','#3cc4ff','#1f74ec','#2036a4']; GS=['#6c3008','#ffa226','#fff2c0']; RS=['#6a4410','#dca030','#ffec98']
SHINY=dict(zip(BR+CP+FI+GL+RD,BS+CS+FS+GS+RS))          # aço negro, esmalte índigo, frisos de ouro e fogo azul
def cell(im,w,h,r,c): return im.crop((c*w,r*h,c*w+w,r*h+h))
def poses(src):
    """Para cada folha e quadro: (pose, dx, dy) em relação ao quadro 80 x 96 da pose; a silhueta original é a chave."""
    key={}; out={}
    for r in range(8):
        for c in(0,1,3):
            q=cell(src['Idle'],80,96,r,c); b=q.getbbox(); key[(r,q.crop(b).tobytes())]=(c,b[0],b[1])
    atk={r:cell(src['Shoot'],96,96,r,6).getbbox() for r in range(8)}
    for n,(w,h,N) in SHEETS.items():
        for r in range(8):
            for c in range(N):
                q=cell(src[n],w,h,r,c); b=q.getbbox(); k=key.get((r,q.crop(b).tobytes()))
                if k: out[n,r,c]=(k[0],b[0]-k[1],b[1]-k[2])
                else: a=atk[r]; out[n,r,c]=(4,b[0]-a[0]+8,b[1]-a[1])   # Shoot tem 8 px a mais de cada lado
    return out
def solid(im):
    sm={rgb(c) for c in SM}; return sum(1 for a in im.getdata() if a[3] and a not in sm)   # a fumaça pode sair do quadro
def build():
    from PIL import ImageOps
    src={n:Image.open(os.path.join(DEX,n+'.png')).convert('RGBA') for n in SHEETS}; at=poses(src); memo={}; clip={}
    def draw(r,ps,fr,lit):
        v=r if r<5 else 8-r; k=(v,ps,fr)
        if k not in memo: memo[k]=VIEWS[v](ps,fr)
        g=memo[k]
        if lit: o=G(); o.p={q:SHINY.get(c,c) for q,c in g.p.items()}; g=o
        im=g.img(); return ImageOps.mirror(im) if r>4 else im
    for lit in(False,True):
        out=os.path.join(DEX,'caldeira','s' if lit else ''); os.makedirs(out,exist_ok=True)
        for n,(w,h,N) in SHEETS.items():
            sh=Image.new('RGBA',(w*N,h*8))
            for r in range(8):
                for c in range(N):
                    ps,dx,dy=at[n,r,c]; im=draw(r,ps,round(c*4/N,2),lit); q=Image.new('RGBA',(w,h)); q.paste(im,(dx-PAD,dy-PAD)); sh.paste(q,(c*w,r*h))
                    cut=solid(im)-solid(q)
                    if cut and not lit: clip[n,r,ps]=max(cut,clip.get((n,r,ps),0))
            sh.save(os.path.join(out,n+'.png'))
    return clip
def preview():
    """Pranchas e GIF: idle nas 8 direções e ataque, normal e brilhante."""
    from PIL import ImageDraw,ImageFont
    out=os.path.join(ROOT,'docs/skins-moltres/caldeira'); os.makedirs(out,exist_ok=True); BG,BAR=(74,86,92,255),(24,22,34,255); K=3
    F=ImageFont.truetype(os.path.join(ROOT,'assets/fonts/Silkscreen-Bold.ttf'),24); D8=(0,1,2,3,4,5,6,7)
    rows=(('PARADO','Idle',0,''),('ASAS EM CIMA','Walk',1,''),('ASAS EMBAIXO','Walk',3,''),('ATAQUE','Shoot',8,''),('BRILHANTE','Idle',0,'s'),('BRILHANTE, ATAQUE','Shoot',8,'s'))
    sh=Image.new('RGBA',(8*(96*K+8)+8,len(rows)*(70*K+40)+8),BAR); d=ImageDraw.Draw(sh); d.fontmode='1'
    for j,(t,n,c,sub) in enumerate(rows):
        w,h,N=SHEETS[n]; im=Image.open(os.path.join(DEX,'caldeira',sub,n+'.png')); y=j*(70*K+40)+36; d.text((10,y-30),t,font=F,fill=(255,224,138,255))
        for i,r in enumerate(D8):
            x=8+i*(96*K+8); d.rectangle((x,y,x+96*K-1,y+70*K-1),fill=BG); sh.alpha_composite(im.crop((c*w,r*h,c*w+w,r*h+70)).resize((w*K,70*K),0),(x+(96-w)//2*K,y))
    sh.convert('RGB').save(os.path.join(out,'previa.png'))
    tl=[('Idle',c,ms) for _ in range(2) for c,ms in enumerate((130,200,130,200))]+[('Shoot',c,50) for c in range(16)]+[('Charge',c,50) for c in range(10)]; gf=[]; K=4
    for n,c,_ in tl:
        fr=Image.new('RGBA',(96*K*4,80*K*2),BG); w,h,N=SHEETS[n]
        for v,sub in enumerate(('','s')):
            im=Image.open(os.path.join(DEX,'caldeira',sub,n+'.png')); oy=4 if n=='Charge' else 0
            for i,r in enumerate((0,1,2,3)): fr.alpha_composite(im.crop((c*w,r*h+oy,c*w+w,r*h+oy+80)).resize((w*K,80*K),0),(i*96*K+(96-w)//2*K,v*80*K))
        gf.append(fr.convert('RGB').quantize(200,dither=0))
    gf[0].save(os.path.join(out,'animacao.gif'),save_all=True,append_images=gf[1:],duration=[t[2] for t in tl],loop=0,disposal=1)
def main():
    clip=build(); print('pixels fora do quadro (folha, linha, pose):',clip); preview()
if __name__=='__main__': main()
