"""Original procedural Foley and rough station surface maps; no source recordings."""
from pathlib import Path
import numpy as np, wave
from PIL import Image
import math
P=Path(__file__).resolve().parents[1]/"assets"; P.mkdir(exist_ok=True)
rng=np.random.default_rng(237)
SR=24000
def noise(n,w=5):
    q=rng.uniform(-1,1,n)
    return np.convolve(q,np.ones(w)/w,mode="same")
def out(name,s):
    s=np.asarray(s); s=np.clip(s,-.96,.96)
    with wave.open(str(P/(name+".wav")),"wb") as f:
        f.setnchannels(1);f.setsampwidth(2);f.setframerate(SR);f.writeframes((s*32767).astype("<i2").tobytes())
def stomp(i,enemy=False):
    t=np.arange(int(SR*.38))/SR
    def pulse(at,decay,freq,amp):
        x=np.maximum(t-at,0); env=(1-np.exp(-x*900))*np.exp(-x*decay)*(t>=at)
        return amp*env*(np.sin(2*np.pi*freq*x+18*x*x)+.6*noise(len(t),7))
    heel=pulse(.012,36,96+i*7,.46 if enemy else .32)
    sole=pulse(.075+(i%3)*.01,25,55+i*4,.32 if enemy else .2)
    scrape=noise(len(t),2)*np.exp(-((t-.11)/.052)**2)*(.13 if enemy else .09)
    tail=np.zeros_like(t); mix=heel+sole+scrape
    for lag,gain in [(0.029,.17),(.061,.10),(.113,.08)]:
        k=int(SR*lag);tail[k:]+=mix[:-k]*gain
    return mix+tail
for i in range(5):
    out(f"walk{i}",stomp(i))
    out(f"enemy{i}",stomp(i,True))
t=np.arange(SR*4)/SR
vent=(.018*np.sin(2*np.pi*48*t)+.012*np.sin(2*np.pi*71*t)+.028*noise(len(t),31))
# crossfade ambient seam
for k in range(240):vent[k]*=k/240;vent[-k-1]*=k/240
out("vent",vent)
t=np.arange(int(SR*.34))/SR
out("relay",np.exp(-t*22)*(np.sin(2*np.pi*143*t)*.23+noise(len(t),3)*.33))
t=np.arange(SR//2)/SR
out("alarm",np.exp(-t*7)*(.32*np.sin(2*np.pi*(94*t-27*t*t))+.21*noise(len(t),9)))
# seamless tiled concrete texture with soft aggregate, scratches and irregular grout.
for name,base in [("floor",(93,96,91)),("wall",(142,149,143)),("ceil",(101,108,105))]:
    N=256
    low=Image.fromarray(np.uint8(rng.uniform(0,255,(24,24))),"L").resize((N,N),Image.Resampling.BICUBIC)
    l=(np.asarray(low).astype(float)-128)/13
    s=rng.normal(0,3,(N,N))
    a=np.clip(np.array(base)[None,None,:]+l[:,:,None]+s[:,:,None],0,255)
    a[0:3,:,:]*=.54;a[-2:,:,:]*=.72;a[:,0:3,:]*=.58;a[:,-2:,:]*=.73
    Image.fromarray(a.astype(np.uint8),"RGB").save(P/(name+".png"))
