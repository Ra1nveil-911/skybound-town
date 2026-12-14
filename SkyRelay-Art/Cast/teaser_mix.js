// Sound edit at 48 kHz. Inputs are original game loops and the 96 BPM trailer cue.
const fs=require('node:fs')
const path=require('node:path')
const {execFileSync}=require('node:child_process')
const root=path.resolve(__dirname,'../..')
const work=path.join(root,'tmp/cloud')
const rate=48000, frames=60*rate
const samples=new Map()
const L=new Float32Array(frames),R=new Float32Array(frames)
function read(key) {
 if(samples.has(key))return samples.get(key)
 const file=path.join(key==='promo'?work:path.join(root,'SkyRelay/assets/audio'),key+'.wav')
 const raw=execFileSync('ffmpeg',['-v','error','-i',file,'-f','f32le','-ar',String(rate),'-ac','1','-'],{maxBuffer:20*1024*1024})
 const data=new Float32Array(raw.buffer.slice(raw.byteOffset,raw.byteOffset+raw.byteLength))
 let energy=0
 for(const x of data)energy+=x*x
 const clip={data,level:Math.sqrt(energy/data.length)}
 samples.set(key,clip)
 return clip
}
function layer(key,at,length,volume,fadeIn=.25,fadeOut=.3,pan=0,drift=0,pitch=1,change=0,offset=0) {
 const {data,level}=read(key)
 const gain=10**(volume/20)/level
 const count=Math.round(length*rate)
 let t=offset*rate
 for(let j=0;j<count;j++) {
  const i=Math.round(at*rate)+j, x=j/count
  if(i>=frames)break
  if(t>=data.length)t-=data.length
  const q=Math.floor(t),value=data[q]+(data[(q+1)%data.length]-data[q])*(t-q)
  const envelope=Math.sin(Math.PI*.5*Math.min(1,j/(rate*fadeIn),(count-1-j)/(rate*fadeOut)))**2
  const balance=pan+drift*x
  L[i]+=gain*envelope*value*Math.sqrt(1-balance)
  R[i]+=gain*envelope*value*Math.sqrt(1+balance)
  t+=pitch+change*x
 }
}
layer('promo',0,60,-17.5,.4,.15)
layer('birds',.1,8.7,-33,.6,1,.45,-.3)
layer('stamp',1.04,.95,-29,.005,.1,-.25)
layer('town',3.82,6.76,-32,1.42,.8,-.54,.48)
layer('motor',9.58,7.93,-28.8,.77,1.2,.46,-.86,.94,.68)
layer('propeller',9.97,7.5,-32,.35,1.05,.3,-.4,.99,.41)
layer('wind',12.46,6.22,-32,.8,.72,-.62,.57,1.25)
layer('brook',17.12,4.38,-30,.58,1.,.55,-.34)
layer('birds',19.7,5.78,-34,.94,.73,-.46,.51,1.02,0,7.6)
layer('wind',23.95,6.46,-27,.8,.78,.28,-.51,1.41,-.47)
layer('stamp',25.57,.96,-30,.009,.4,.12,.18,.82)
layer('bell1',32.44,1.63,-31,.02,.33,-.34,.23)
layer('wind',34.,6.5,-30,.99,.61,.53,-.4,1.12,.16,2.1)
layer('brook',34.5,6.21,-30,.82,.85,-.31,.63,.85,.14,1.)
layer('motor',34.88,5.16,-31,.33,.51,.29,-.21,.71,.09)
for(const i of [0,1,2])layer('bell0',36.69+i*.625,1.18,-32,.002,.58,.3,-.28,.64)
layer('bell2',40.,1.65,-31,.02,.44,.21)
layer('bell0',42.8,1.6,-31,.008,.6,-.39,.22)
layer('bell1',43.42,1.6,-32,.008,.43,.44,-.22)
layer('town',44.24,3.83,-34,.85,.66,.18)
layer('propeller',47.22,2.98,-29,.44,.67,-.34,.63,1.13,.12)
layer('firelight',49.91,10.09,-27,.48,1.52,-.06,.08,1,0,49.91)
let peak=0
for(let j=0;j<frames;j++)peak=Math.max(peak,Math.abs(L[j]),Math.abs(R[j]))
const sample=x=>Math.round(31000*Math.tanh(x*1.12))
const pcm=Buffer.alloc(frames*4)
for(let i=0;i<frames;i++){
 pcm.writeInt16LE(sample(L[i]),i*4)
 pcm.writeInt16LE(sample(R[i]),i*4+2)
}
execFileSync('ffmpeg',['-y','-v','error','-f','s16le','-ar',String(rate),'-ac','2','-i','-','-c:a','pcm_s16le',path.join(work,'promo-mix.wav')],{input:pcm})
console.log('Audio',frames/rate,'seconds stereo, premix peak',peak.toFixed(3))
