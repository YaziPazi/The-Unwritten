import numpy as np, subprocess
from scipy.io import wavfile
from scipy.signal import resample
sr,x=wavfile.read('/mnt/user-data/uploads/28dff47d-763000__newlocknew__dsgnvocl_weird-whispering-spells.wav')
x=x.astype(np.float32); x=x.mean(1) if x.ndim>1 else x; x/=np.abs(x).max()+1e-9
win=int(0.02*sr); env=np.sqrt(np.convolve(x**2,np.ones(win)/win,'same'))
# pick loud, well separated moments as blip centres
seg=int(0.11*sr); picks=[]
order=np.argsort(env)[::-1]
for i in order:
    if env[i]<0.15: break
    if all(abs(i-p)>int(0.6*sr) for p in picks) and seg<i<len(x)-seg: picks.append(i)
    if len(picks)==6: break
picks.sort(); print([round(p/sr,2) for p in picks])
for n,c in enumerate(picks,1):
    s=x[c-seg//2:c+seg//2].copy()
    s=resample(s,int(len(s)*1.3))          # slower and lower: big, ancient voice
    f=int(0.012*sr); s[:f]*=np.linspace(0,1,f); s[-f*2:]*=np.linspace(1,0,f*2)
    s=s/np.abs(s).max()*0.8
    wavfile.write(f'lib_{n}.wav',sr,(s*32767).astype(np.int16))
    subprocess.run(['ffmpeg','-y','-loglevel','error','-i',f'lib_{n}.wav','-ac','1','-c:a','libvorbis','-q:a','5',f'librarian_blip_{n:02d}.ogg'])
# a short demo: blips played like text typing out
demo=[]
rng=np.random.default_rng(1)
for k in range(24):
    s=wavfile.read(f'lib_{rng.integers(1,len(picks)+1)}.wav')[1].astype(np.float32)/32767
    p=rng.uniform(0.92,1.08); s=resample(s,int(len(s)/p))
    gap=np.zeros(int(sr*(0.07 if k%6 else 0.25)))
    demo.append(s*0.9); demo.append(gap)
d=np.concatenate(demo); wavfile.write('demo.wav',sr,(d/np.abs(d).max()*0.8*32767).astype(np.int16))
subprocess.run(['ffmpeg','-y','-loglevel','error','-i','demo.wav','-ac','1','-c:a','libvorbis','-q:a','5','librarian_talk_demo.ogg'])
