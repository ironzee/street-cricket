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

# ---- WOODEN BAT on a hard leather ball (overrides the earlier bat sounds) ----
# wood = a few heavily damped low modes (no sustained high ring), a short dull click, a low body thump.
def wood(dur, modes, click=1.0, click_lp=0.175, body=1.0, body_hz=105, body_dec=0.05, leather=0.3):
    n=int(SR*dur); tt=np.arange(n)/SR
    x=np.zeros(n)
    for f,a,d in modes:
        x+=a*np.sin(2*np.pi*f*tt+rng.uniform(0,6.28))*env(n,0.0004,d)
    c=lp(noise(n),click_lp)*env(n,0.0001,0.0035)*click*6      # short dull click, lowpassed
    l=lp(noise(n),0.06)*env(n,0.0003,0.012)*leather*4          # leathery slap
    b=np.sin(2*np.pi*(body_hz*(1+0.5*np.exp(-tt/0.02)))*tt)*env(n,0.0015,body_dec)*body*1.3
    return x+c+l+b
# sweet middle: solid, round "tock" with a short crisp front
M=[(210,0.9,0.040),(430,0.7,0.030),(760,0.45,0.020),(1180,0.25,0.012)]
save('bat_crack', wood(0.35,M,click=1.2,click_lp=0.200,body=1.2,body_hz=110,body_dec=0.06), 0.95)
# full power drive: bigger click, deeper body, slightly longer wood ring
M2=[(180,1.0,0.055),(390,0.8,0.040),(700,0.55,0.026),(1100,0.3,0.015)]
save('bat_full', wood(0.45,M2,click=1.6,click_lp=0.225,body=1.6,body_hz=95,body_dec=0.08,leather=0.45), 0.98)
# normal shot
M3=[(200,0.8,0.035),(410,0.6,0.025),(720,0.35,0.016)]
save('bat_thwack', wood(0.3,M3,click=0.9,click_lp=0.165,body=1.0,body_hz=105,body_dec=0.05), 0.9)
# mistimed: dull, low, muffled
M4=[(150,0.9,0.03),(320,0.5,0.02)]
save('bat_thud', wood(0.25,M4,click=0.35,click_lp=0.075,body=1.2,body_hz=85,body_dec=0.04,leather=0.2), 0.8)
# soft tap
M5=[(230,0.6,0.02),(480,0.35,0.014)]
save('bat_soft', wood(0.18,M5,click=0.5,click_lp=0.125,body=0.5,body_hz=120,body_dec=0.025,leather=0.2), 0.6)
# thick edge: woody, nasal "tok" with a touch of mid, short
M6=[(520,0.9,0.016),(900,0.6,0.011),(1500,0.25,0.008)]
save('bat_tick', wood(0.14,M6,click=0.9,click_lp=0.250,body=0.35,body_hz=140,body_dec=0.02,leather=0.15), 0.8)
# defensive block: soft low wooden knock
M7=[(190,0.7,0.025),(380,0.4,0.016)]
save('defend_thud', wood(0.2,M7,click=0.3,click_lp=0.100,body=0.9,body_hz=100,body_dec=0.035,leather=0.15), 0.7)

# ---- CALM MENU MUSIC: lo-fi electric piano, soft pad and sub bass, slow chords. No noise. ----
def midi(n): return 440.0*2**((n-69)/12.0)
def epiano(f,dur,vel=1.0,rel=0.25):
    n=int(SR*(dur+rel)); tt=np.arange(n)/SR
    e=np.minimum(tt/0.006,1)*np.exp(-tt/0.9)*np.minimum(1,np.maximum(0,(dur+rel-tt)/rel))
    y=np.sin(2*np.pi*f*tt)+0.28*np.sin(2*np.pi*2*f*tt)*np.exp(-tt/0.4)+0.08*np.sin(2*np.pi*3*f*tt)*np.exp(-tt/0.2)
    bell=0.12*np.sin(2*np.pi*4.0*f*tt)*np.exp(-tt/0.07)   # soft tine at the attack only
    return (y+bell)*e*vel
def pad(f,dur):
    n=int(SR*(dur+0.8)); tt=np.arange(n)/SR
    e=np.minimum(tt/0.5,1)*np.minimum(1,np.maximum(0,(dur+0.8-tt)/0.8))
    return (np.sin(2*np.pi*f*tt)+0.5*np.sin(2*np.pi*f*1.003*tt)+0.2*np.sin(2*np.pi*2*f*tt))*e*0.5
def bass(f,dur):
    n=int(SR*(dur+0.2)); tt=np.arange(n)/SR
    e=np.minimum(tt/0.02,1)*np.exp(-tt/1.2)*np.minimum(1,np.maximum(0,(dur+0.2-tt)/0.2))
    return np.sin(2*np.pi*f*tt)*e
BPM=72; beat=60.0/BPM; bar=4*beat
chords=[([60,64,67,71],36,[76,79,83]),([57,60,64,67],33,[72,76,79]),([53,57,60,64],29,[72,69,76]),([55,59,62,64],31,[74,71,67])]
total=8*bar+2.0; N=int(SR*total); mix=np.zeros(N)
def put(sig,t0,gain):
    i=int(t0*SR); j=min(N,i+len(sig)); 
    if j>i: mix[i:j]+=sig[:j-i]*gain
rngm=np.random.default_rng(3)
for ci,(notes,b,mel) in enumerate(chords):
    t0=ci*2*bar
    for nt in notes: put(pad(midi(nt-12),2*bar),t0,0.10)
    put(bass(midi(b),beat*3),t0,0.45); put(bass(midi(b),beat*3),t0+4*beat,0.38); put(bass(midi(b+7),beat*1.5),t0+7*beat,0.20)
    # slow arpeggio, two passes per chord, gentle swing and velocity
    for pas in range(2):
        for k,nt in enumerate(notes):
            tt0=t0+pas*4*beat+k*beat*0.5*1.05
            put(epiano(midi(nt),beat*1.6,0.7+0.1*(k%2)),tt0,0.20)
    # sparse melody, one or two notes per bar
    put(epiano(midi(mel[0]),beat*2.5,0.9),t0+beat*2,0.17)
    put(epiano(midi(mel[1]),beat*1.5,0.8),t0+beat*5.5,0.15)
    if ci%2==1: put(epiano(midi(mel[2]),beat*2.0,0.8),t0+beat*7,0.14)
# seamless loop: fold the tail back over the start
L=int(SR*8*bar); loop=mix[:L].copy(); tail=mix[L:]; loop[:len(tail)]+=tail
# warm tape-like lowpass and soft saturation
loop=lp(loop,0.35); loop=np.tanh(loop*1.3)
# tiny fade at the seam edges guards against clicks
fd=int(SR*0.01); loop[:fd]*=np.linspace(0,1,fd); loop[-fd:]*=np.linspace(1,0,fd)
save('ambient',loop,0.55)
