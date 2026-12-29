"""Original non-musical procedural Foley: contact noise, resonant floor and short room reflections.
No recordings, musical material, or network inputs. Run with Python, NumPy and SciPy.
"""
from pathlib import Path
import wave
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve

DIR = Path(__file__).resolve().parents[1] / "assets"
SR = 24000

def band(rng, n, lo, hi):
    x = sosfilt(butter(2, (lo,hi), fs=SR, btype="bandpass", output="sos"), rng.standard_normal(n))
    return x/(np.std(x)+1e-9)

def envelop(t, at, rise, decay):
    d=np.maximum(t-at,0)
    return (t>=at)*(1-np.exp(-d/rise))*np.exp(-d/decay)

def dust(rng,n,t,at,width,amp=1):
    # Irregular individual grit impacts; not a continuous synthesizer tone.
    env=np.exp(-.5*((t-at)/width)**2)
    return amp*band(rng,n,1600,7300)*env

def hall(x, rng, wet=.25):
    # Short reflection clusters and decaying diffuse tail of a tiled corridor.
    n=len(x)
    rir=np.zeros(n)
    rir[0]=1
    for sec,amp in [(0.012,.16),(.025,-.14),(.041,.10),(.068,.085),(.096,-.052),(.131,.043),(.177,.026)]:
        i=int(sec*SR)
        if i<n:rir[i]+=amp
    s=np.arange(n)/SR
    r=band(rng,n,180,4000)*np.exp(-s/.085)
    r[:int(.045*SR)]=0
    rir+=r*wet*.008
    return fftconvolve(x,rir)[:n]

def finish(name,x,peak,fade=.025):
    x=np.asarray(x,dtype=np.float64);x-=np.mean(x)
    f=int(fade*SR)
    x[:f]*=np.linspace(0,1,f)
    x[-f:]*=np.linspace(1,0,f)
    x=x*peak/max(abs(x).max(),1e-8)
    with wave.open(str(DIR/(name+'.wav')),'wb') as w:
        w.setnchannels(1);w.setsampwidth(2);w.setframerate(SR)
        w.writeframes(np.round(np.clip(x,-.98,.98)*32767).astype('<i2').tobytes())

def foot(i):
    rng=np.random.default_rng(7294+i)
    n=int(SR*.54);t=np.arange(n)/SR
    strike=.015+rng.uniform(0,.012);toe=strike+rng.uniform(.062,.100)
    thud = .51*band(rng,n,47,205)*envelop(t,strike,.003,.068)
    crack=.25*band(rng,n,450,3300)*envelop(t,strike,.0015,.030)
    # Damped floor modes, slight variation, no sustained pitch.
    d=np.maximum(t-strike,0)
    reson=.16*np.sin(2*np.pi*rng.uniform(68,96)*d)*envelop(t,strike,.002,.056)
    roll=.30*band(rng,n,110,780)*envelop(t,toe,.010,.061)
    drag=.16*band(rng,n,440,2600)*np.exp(-.5*((t-(toe+.067))/.040)**2)
    grains=sum(dust(rng,n,t,toe+rng.uniform(.035,.14),rng.uniform(.0015,.006),rng.uniform(.015,.07)) for _ in range(13))
    finish(f'enemy{i}',hall(thud+crack+reson+roll+drag+grains,rng),.68+rng.uniform(-.035,.025),.010)
for i in range(5):foot(i)

rng=np.random.default_rng(4344)
n=int(1.08*SR);t=np.arange(n)/SR
# Search: sole pivots, then a long scratch followed by a shorter scrape. The sound ends
# before the creature moves, leaving silence as an actual gameplay signal.
pivot=.26*band(rng,n,100,440)*envelop(t,.045,.005,.050)
long_scrape=.13*band(rng,n,650,3700)*np.exp(-.5*((t-.28)/.105)**2)
scrape_hiss=.12*band(rng,n,2300,7900)*np.exp(-.5*((t-.32)/.072)**2)
second=.22*band(rng,n,290,1700)*envelop(t,.56,.013,.068)
grains=sum(dust(rng,n,t,rng.uniform(.17,.63),rng.uniform(.001,.004),rng.uniform(.02,.09)) for _ in range(26))
finish('search',hall(pivot+long_scrape+scrape_hiss+second+grains,rng),.56,.018)

rng=np.random.default_rng(4345)
n=int(.87*SR);t=np.arange(n)/SR
# Detection cue: abrupt dry intake, old fabric/scrape and low body pressure.
intake=.34*band(rng,n,250,1800)*envelop(t,.035,.014,.19)
rattle=.10*band(rng,n,1600,6500)*envelop(t,.055,.005,.08)
cloth=.17*band(rng,n,500,3400)*np.exp(-.5*((t-.27)/.078)**2)
body=.21*band(rng,n,58,200)*envelop(t,.19,.018,.11)
finish('alert',hall(intake+rattle+cloth+body,rng,.13),.67,.013)

rng=np.random.default_rng(4346)
n=int(1.72*SR);t=np.arange(n)/SR
# Close breath; fade at loop edges so it can be cycled quietly without clicks.
inhale=(.15*band(rng,n,380,1500)+.08*band(rng,n,2200,6200))*np.exp(-.5*((t-.43)/.21)**2)
exhale=(.18*band(rng,n,160,940)+.06*band(rng,n,1000,2700))*np.exp(-.5*((t-1.10)/.25)**2)
finish('breath',inhale+exhale,.40,.10)
