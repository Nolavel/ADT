# sketch_smog.py folder/name folder/out [density] [radius] : lays the smog over a clean picture by the height of what every ray passes
import sys,numpy as np; from PIL import Image; from scipy.ndimage import map_coordinates
G=''; n,out=sys.argv[1:3]; WD=float(sys.argv[3]) if len(sys.argv)>3 else 1.0; NIGHT=False; RAD=float(sys.argv[4]) if len(sys.argv)>4 else 3400.0
im=np.asarray(Image.open(G+n+'.png').convert('RGB')).astype(np.float32)/255; H,W=im.shape[:2]; pos=np.load(G+n+'_pos.npy'); c=np.load(G+n+'_cam.npz'); M=c['m']; lens=float(c['lens']); o=M[:3,3]
u=(np.arange(W)+.5)/W-.5; v=.5-(np.arange(H)+.5)/H; k=36/lens; d=np.stack([np.broadcast_to(u[None,:]*k,(H,W)),np.broadcast_to(v[:,None]*k*H/W,(H,W)),-np.ones((H,W))],-1)@M[:3,:3].T; d/=np.linalg.norm(d,axis=-1,keepdims=True)
far=np.linalg.norm(pos-o,axis=-1); sky=(np.abs(pos).sum(-1)<1e-3)|(far>50000); far=np.where(sky,45000,far)
R=np.random.default_rng(3); base=R.random((32,32,32)).astype(np.float32)
def noise(p,s): return map_coordinates(base,[(p[...,i]*s)%32 for i in range(3)],order=1,mode='grid-wrap')
def fbm(p,s): return .5*noise(p,s)+.27*noise(p+91,s*2.1)+.15*noise(p+17,s*4.3)+.08*noise(p+53,s*9)
def layer(im,z0,z1,sig,col,sc,thr):
    # where the ray is between the two heights
    dz=np.where(np.abs(d[...,2])<1e-5,1e-5,d[...,2]); a=(z0-o[2])/dz; b=(z1-o[2])/dz; t0=np.clip(np.minimum(a,b),0,far); t1=np.clip(np.maximum(a,b),0,far); N=28; tau=np.zeros((H,W),np.float32); L=t1-t0
    j=R.random((H,W))
    for i in range(N):
        t=t0+L*((i+.5)/N); p=o+d*t[...,None]; h=(p[...,2]-z0)/(z1-z0); prof=np.clip(np.sin(np.pi*np.clip(h,0,1)),0,1)**.7; q=fbm(p*np.array([1,1,2.2]),sc); q=np.clip((q-thr)/.20,0,1); rr=np.hypot(p[...,0],p[...,1]); tau+=np.exp(-(rr/RAD)**4)*sig*prof*(.18+1.0*q*q*(3-2*q))*np.minimum(L,9000)/N
    T=np.exp(-tau)[...,None]; return im*T+np.array(col)*(1-T)
hz=np.array([.74,.78,.82]) if not NIGHT else np.array([.07,.08,.12]); f=(1-np.exp(-(np.where(sky,0,far)/15000)**1.4))[...,None]; im=im*(1-f*.8)+hz*f*.8
brown=[.46,.37,.28] if not NIGHT else [.22,.12,.05]; white=[.87,.89,.92] if not NIGHT else [.20,.21,.27]
im=layer(im,820,1080,.0022*WD**.5,brown,.0062,.46)
im=layer(im,2330,2650,.0026*WD,white,.0058,.47)
Image.fromarray((np.clip(im,0,1)*255).astype(np.uint8)).save(G+out+'.png')
