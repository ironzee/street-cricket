import numpy as np, wave, sys
SR=22050
rng=np.random.default_rng(7)
def save(name,x,peak=0.85):
    x=x/ (np.max(np.abs(x))+1e-9)*peak
    w=wave.open('sounds/%s.wav'%name,'wb');w.setnchannels(1);w.setsampwidth(2);w.setframerate(SR)
    w.writeframes((x*32767).astype('<i2').tobytes());w.close()
def t(d): return np.arange(int(SR*d))/SR
def noise(n): return rng.standard_normal(n)
def lp(x,a):  # one-pole lowpass
    y=np.zeros_like(x);s=0.0
    for i,v in enumerate(x):
        s+=a*(v-s);y[i]=s
    return y
def hp(x,a): return x-lp(x,a)
def env(n,att,dec):
    e=np.minimum(np.arange(n)/max(att*SR,1),1)*np.exp(-np.arange(n)/(dec*SR));return e
# soft tap: short mid click
n=int(SR*0.12);x=hp(noise(n),0.5)*env(n,0.001,0.018)+np.sin(2*np.pi*900*t(0.12))*env(n,0.001,0.02)*0.5;save('bat_soft',x)
# full thwack: loud crack + low body
n=int(SR*0.35);tt=t(0.35)
x=noise(n)*env(n,0.0005,0.012)*1.0+np.sin(2*np.pi*(180-120*tt)*tt*1)*env(n,0.001,0.09)*1.4+hp(noise(n),0.6)*env(n,0.0005,0.03);save('bat_full',x)
# edge tick: thin high click
n=int(SR*0.09);x=hp(noise(n),0.8)*env(n,0.0003,0.008)+np.sin(2*np.pi*2600*t(0.09))*env(n,0.0003,0.01)*0.4;save('bat_tick',x)
# defend thud: low short
n=int(SR*0.2);tt=t(0.2);x=np.sin(2*np.pi*(140-60*tt/0.2)*tt)*env(n,0.001,0.04)+lp(noise(n),0.15)*env(n,0.001,0.02)*0.6;save('defend_thud',x)
# ground skid: filtered noise rolling, slight decay
n=int(SR*0.5);tt=t(0.5);x=lp(noise(n),0.25)*(0.3+0.7*np.exp(-tt*5))*np.minimum(tt*30,1)*(1+0.5*np.sin(2*np.pi*22*tt));save('skid',x,0.5)
# loft whoosh: rising band noise
n=int(SR*0.55);tt=t(0.55);b=noise(n);y=lp(b,0.08)-lp(b,0.02);x=y*np.sin(np.pi*tt/0.55)**2*(1+2*tt);save('loft_whoosh',x,0.55)
# leave whoosh: quiet soft swish
n=int(SR*0.4);tt=t(0.4);b=noise(n);y=lp(b,0.1)-lp(b,0.03);x=y*np.sin(np.pi*tt/0.4)**1.5;save('leave_whoosh',x,0.4)
# rope hit: thump plus rattle
n=int(SR*0.45);tt=t(0.45);x=np.sin(2*np.pi*95*tt)*env(n,0.001,0.05)+lp(noise(n),0.3)*env(n,0.002,0.03)*0.7
for k,d in enumerate([0.07,0.12,0.19]): 
    i=int(d*SR);m_=n-i;x[i:]+=hp(noise(m_),0.7)*env(m_,0.0005,0.01)*0.25
save('rope',x,0.7)
# stumps rattle: several wood clicks
n=int(SR*0.7);x=np.zeros(n)
for d,a in [(0,1.0),(0.05,0.8),(0.1,0.7),(0.17,0.6),(0.24,0.45),(0.33,0.3)]:
    i=int(d*SR);m_=n-i;f=700+rng.integers(0,500);tt=np.arange(m_)/SR
    x[i:]+=(np.sin(2*np.pi*f*tt)*0.6+hp(noise(m_),0.6)*0.6)*env(m_,0.0004,0.02)*a
save('stumps_rattle',x,0.85)
# crowd swell: band noise with slow swell and a few vowel-ish peaks
n=int(SR*1.8);tt=t(1.8);b=noise(n);y=lp(b,0.22)-lp(b,0.03)
sw=np.minimum(tt/0.5,1)*np.exp(-np.maximum(tt-0.8,0)*1.8)
x=y*sw*(1+0.3*np.sin(2*np.pi*7*tt));save('swell',x,0.7)
# PERFECT crack: baseball-style. Sharp transient, bright snap, short ring, bass thump.
def crack(dur,ring_hz,ring_dec,thump,brt):
    n=int(SR*dur);tt=np.arange(n)/SR
    snap=hp(noise(n),0.7)*env(n,0.0002,0.004)*brt          # bright snap
    click=hp(noise(n),0.4)*env(n,0.0001,0.0015)*1.5        # transient
    ring=(np.sin(2*np.pi*ring_hz*tt)+0.5*np.sin(2*np.pi*ring_hz*1.52*tt))*env(n,0.0003,ring_dec)*0.5  # short ring
    th=np.sin(2*np.pi*(120-50*np.minimum(tt/0.1,1))*tt)*env(n,0.001,0.045)*thump  # bass thump
    return snap+click+ring+th
save('bat_crack',crack(0.5,3100,0.05,1.1,1.0),0.95)
save('bat_full',crack(0.5,2300,0.06,1.4,0.8),0.95)
