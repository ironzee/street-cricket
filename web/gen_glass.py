import numpy as np, wave
SR=22050
rng=np.random.default_rng(11)
n=int(SR*1.3); tt=np.arange(n)/SR
x=rng.standard_normal(n)*np.exp(-tt/0.03)*1.2
x-=np.convolve(x,np.ones(8)/8,mode='same')   # remove lows: bright crack
for k in range(70):
    t0=rng.uniform(0,0.55)**1.4; f=rng.uniform(2200,7800); dec=rng.uniform(0.03,0.12); a=rng.uniform(0.15,0.6)
    i=int(t0*SR); m=n-i; q=np.arange(m)/SR
    x[i:]+=np.sin(2*np.pi*f*q)*np.exp(-q/dec)*a*np.minimum(q*4000,1)
x=x/np.max(np.abs(x))*0.85
w=wave.open('sounds/glass.wav','wb');w.setnchannels(1);w.setsampwidth(2);w.setframerate(SR)
w.writeframes((x*32767).astype('<i2').tobytes());w.close()
