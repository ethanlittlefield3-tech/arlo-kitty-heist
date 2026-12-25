"""Many puffs at once, turned at random and lit as the game lights them: python3 crowd.py out.png [tex folder]"""
import numpy as np, sys
from PIL import Image
from scipy.ndimage import map_coordinates as mc
rng=np.random.default_rng(5); W,H=960,540; T=(sys.argv[2] if len(sys.argv)>2 else 'tex').rstrip('/')+'/'
def load(n): return [np.asarray(Image.open(T+n+s)).astype(np.float32)/255 for s in ('_a.png','_b.png')]
sun=np.array([1.0,.70,.42])*2.6; sky=np.array([.42,.50,.66])*.62; bounce=np.array([.55,.42,.33])*.30; D=np.array([0.62,0.36,-0.70]); D/=np.linalg.norm(D)
def ramp(h):
    k=np.array([0,.18,.38,.58,.78,1.]); c=np.array([[0,0,0],[.35,.03,0],[1.6,.28,.03],[4.2,1.25,.18],[7,3.6,1],[10,8,5]]); return np.stack([np.interp(h,k,c[:,i]) for i in range(3)],-1)
def frame(S,i): r,c=divmod(int(i)%64,8); s=np.s_[r*256:(r+1)*256,c*256:(c+1)*256]; return np.concatenate([S[0][s],S[1][s]],-1)
def puff(img,S,t,cx,cy,size,ang,alb,op=1,wide=1,foot=False):
    f=t-int(t); q=frame(S,int(t))*(1-f)+frame(S,int(t)+1)*f if int(t)+1<64 else frame(S,int(t))
    R=size*0.75*max(wide,1); x0,x1,y0,y1=[int(v) for v in (max(0,cx-R),min(W,cx+R),max(0,cy-R),min(H,cy+R))]
    if x1<=x0 or y1<=y0: return
    yy,xx=np.mgrid[y0:y1,x0:x1].astype(np.float32); dx=xx-cx; dy=-(yy-cy); c,s=np.cos(ang),np.sin(ang); u=(c*dx+s*dy)/(size*wide); v=(-s*dx+c*dy)/size
    p=np.stack([mc(q[...,k],[(0.5-v)*256-.5,(u+0.5)*256-.5],order=1,cval=0) for k in range(8)],-1)
    l=np.array([c*D[0]+s*D[1],-s*D[0]+c*D[1],D[2]]); w=l*l; up=np.array([s,c])  # up in the puff's own axes
    L=w[0]*(p[...,0] if l[0]>0 else p[...,4])+w[1]*(p[...,1] if l[1]>0 else p[...,5])+w[2]*(p[...,2] if l[2]<0 else p[...,6])
    ww=up*up; top=ww[0]*(p[...,0] if up[0]>0 else p[...,4])+ww[1]*(p[...,1] if up[1]>0 else p[...,5]); bot=ww[0]*(p[...,4] if up[0]>0 else p[...,0])+ww[1]*(p[...,5] if up[1]>0 else p[...,1]); amb=(p[...,0]+p[...,4]+p[...,2]+p[...,6])/4
    col=alb*(sun*L[...,None]+sky*(.45*top+.55*amb)[...,None]+bounce*bot[...,None])+ramp(p[...,7]); a=np.clip(p[...,3:4]*op,0,1); img[y0:y1,x0:x1]=img[y0:y1,x0:x1]*(1-a)+col*a
def base():
    t=np.linspace(0,1,H)[:,None,None]; im=np.broadcast_to(np.array([.20,.30,.52])*(1-t)**1.2+np.array([1.5,.85,.42])*t,(H,W,3)).copy(); g=int(H*.80); im[g:]=np.array([.30,.24,.20])
    for x,w,h in ((60,130,300),(720,170,360),(250,90,190)): im[g-h:g,x:x+w]=np.array([.13,.12,.14]); im[g-h:g,x+w-10:x+w]=np.array([.85,.55,.32])
    return im
def tone(x): x=np.maximum(x,0)*.55; return (np.clip((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14),0,1)**(1/2.2)*255).astype(np.uint8)
dust=np.array([.80,.75,.69]); smoke=np.array([.30,.29,.29]); soot=np.array([.16,.15,.15]); out=[]
Du=load('dust_burst'); im=base()
for i in range(70):   # a building coming down: older dust higher and wider
    a=rng.random(); puff(im,Du,3+a*44,480+rng.normal(0,150)*(0.6+a),432-90*a*rng.random()-40-rng.random()*60,110+190*a+60*rng.random(),rng.random()*6.28,dust,0.9)
out.append(im)
sm=load('smoke_loop'); im=base()
for i in range(46):   # a column of smoke from a wreck
    a=1-i/46; puff(im,sm,rng.random()*62,480+a*170+rng.normal(0,10+26*a),420-a*400,50+190*a,rng.random()*6.28,smoke,0.75*(1-a*a*0.75))
fl=load('flame_loop')
for k in range(4): puff(im,fl,rng.random()*62,452+k*20,398-6*(k%2),75+20*(k%2),0,soot,1,0.73)
out.append(im)
fi=load('fireball'); im=base()
for x,y,s,t in ((300,330,230,4),(420,320,250,9),(560,330,260,16),(720,300,300,26)): puff(im,fi,t,x,y,s,rng.random()*0.8-.4,soot)
out.append(im)
wl=load('dust_wall'); im=base()
for i in range(9): puff(im,wl,rng.random()*62,100+i*95+rng.normal(0,18),432-68+12*(i%3),150+20*rng.random(),0,dust,0.95,1.64)
for i in range(16): puff(im,Du,10+rng.random()*30,rng.random()*W,400-70*rng.random(),120+120*rng.random(),rng.random()*6.28,dust,0.6)
out.append(im)
o=[tone(i) for i in out]; Image.fromarray(np.concatenate([np.concatenate(o[:2],1),np.concatenate(o[2:],1)],0)).save(sys.argv[1])
