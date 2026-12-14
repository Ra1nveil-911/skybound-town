// Four letters, for celesta, harp and strings, 16 bars in 6/8.
// Rendered with a fixed seed, so rebuilding the score yields the same WAV.
const fs = require("fs")
const path = require("path")
const rate = 32000
const bar = 3.375, beat = bar/6, duration = bar*16
const size = rate * duration
const left = new Float32Array(size), right = new Float32Array(size)
const TAU = Math.PI*2
let seed = 8405
function rnd(){
  seed = Math.imul(1664525,seed)+1013904223 >>> 0
  return seed/4294967296
}
function voice(t0, note, len, amp, pan, type){
  const freq = TAU*440*Math.pow(2,(note-69)/12)
  const off = Math.round(t0*rate)
  const L = amp*Math.cos((pan+1)*Math.PI*.25)
  const R = amp*Math.sin((pan+1)*Math.PI*.25)
  const n = Math.min(Math.ceil(len*rate),size-off)
  const seedphase = rnd()*TAU
  for(let i=0;i<n;i++){
    const t=i/rate, x=t/len, p=freq*t, z=i+off
    let y=0
    if(type==='bow'){
      const v=.023*Math.sin(t*31+seedphase)
      y=(.64*Math.sin(p+v)+.34*Math.sin(p*1.0031-v*.4)+.27*Math.sin(p*2.0003+v)+.115*Math.sin(3*p)+.05*Math.sin(4*p))
      y*=Math.min(1,t/.66)**1.2 * Math.min(1,(len-t)/.86) **1.65 * (.85+.15*Math.sin(seedphase+t*1.6))
    }
    if(type==='bell'){
      const w = Math.exp(-x*4.0)
      y=(Math.sin(p)+.16*Math.sin(p*1.0021)+w*(.24*Math.sin(p*2.008)+.07*Math.sin(p*4.135)+.055*Math.sin(p*5.4)))*w*(1-Math.exp(-240*t))
    }
    if(type==='harp'){
      const w=Math.exp(-x*5)
      y=(Math.sin(p)+.45*Math.sin(p*2.001)+w*(.23*Math.sin(p*3.003)+.09*Math.sin(p*4.002)))*w*(1-Math.exp(-113*t))
    }
    if(type==='knock'){
      y=(.62*Math.sin(p)+.35*Math.sin(p*1.56)+.4*Math.sin(p*2.56)+.35*(rnd()-.5))*Math.exp(-t*35)*(1-Math.exp(-710*t))
    }
    y*=Math.min(1,(len-t)/.06)
    left[z]+=L*y
    right[z]+=R*y
  }
}
// One phrase per take. The middle eight passes through B minor over the sea.
const chords=[
 [38,50,57,62,66,69],[33,49,57,61,64,69],[35,47,54,59,62,66],[31,50,55,59,62,67],
 [35,47,54,59,62,66],[30,49,54,57,61,66],[31,47,55,59,62,67],[33,52,57,62,64,69],
 [38,50,57,62,66,69],[30,49,57,61,66,69],[31,50,55,59,62,67],[33,49,57,61,64,69],
 [35,47,54,59,62,66],[31,50,55,59,62,67],[33,49,57,61,64,69],[38,50,57,62,66,69]]
const tune=[
 [[1,74],[2,76],[3,78],[4.5,81]],[[.5,76],[1.5,73],[3,69],[4,71],[5,73]],
 [[0,74],[2,73],[3,71],[5,66]],[[0,67],[1,69],[2,71],[3,74],[5,76]],
 [[0,78],[1.5,74],[3,71],[4.5,73]],[[0,69],[1,66],[3,73],[4,69],[5,66]],
 [[0,67],[1,71],[2,74],[3,79],[5,78]],[[0,76],[1,73],[2,69],[4,73],[5,76]],
 [[0,78],[2,81],[3,83],[4,81],[5,78]],[[0,76],[1.5,78],[3,81],[4.5,85]],
 [[0,83],[1,81],[2,79],[3,74],[4.5,71]],[[0,73],[1,76],[2,81],[3,85],[5,81]],
 [[1,83],[2,81],[3,78],[4,74]],[[0,79],[2,76],[3,74],[4,71],[5,67]],
 [[0,69],[1,73],[2,76],[3,81],[4,78],[5,76]],[[0,74],[.23,81],[.46,86]]]
for(let j=0;j<16;j++){
  const t0=j*bar, c=chords[j]
  const strength=[.68,.79,.85,.82,.90,.83,1,.92][j>>1]
  const level=j===15?.67:strength
  c.slice(0,5).forEach((note,k)=>{
    if(k>2&&j<2)return
    voice(t0+k*.035,note,bar+.46,level*[.141,.082,.075,.061,.061][k],[-.12,.48,-.31,.22,-.52][k],'bow')
  })
  const pattern=j===15?[1,2,3,4]:[1,2,4,3,5,4]
  pattern.forEach((idx,k)=>voice(t0+k*beat*(j===15?.19:1)+rnd()*.012,c[idx],2.14,level*(k===0?.117:.067),-.44+.11*k,'harp'))
  tune[j].forEach(([pos,note],i)=>{
    const a=level*(i===0?.216:.161)
    const target=t0+pos*beat+rnd()*.006
    voice(target,note,2.44,a,.18,'bell')
    voice(target+.007,note-12,1.65,a*.4,-.15,'harp')
    if((j>=8&&j<=14)&&pos%3===0)voice(target+.052,note+12,1.94,a*.25,-.41,'bell')
  })
  if(j%4===0)for(let k=0;k<3;k++)voice(t0+.025+k*.216,52+(k===2?5:0),.29,.23,k===2?.23:-.23,'knock')
}
for(let i=0;i<size;i++){
  if(i>4704){left[i]+=.118*right[i-4704]; right[i]+=.135*left[i-4555]}
  if(i>8188){left[i]+=.128*left[i-7623];right[i]+=.114*right[i-8188]}
  if(i>15811){left[i]+=.091*right[i-15050];right[i]+=.084*left[i-15811]}
}
let peak=0
for(let i=0;i<size;i++)peak=Math.max(peak,Math.abs(left[i]),Math.abs(right[i]))
const wav=Buffer.alloc(44+size*4)
wav.write('RIFF');wav.writeUInt32LE(wav.length-8,4);wav.write('WAVEfmt ',8);wav.writeUInt32LE(16,16)
wav.writeUInt16LE(1,20);wav.writeUInt16LE(2,22);wav.writeUInt32LE(rate,24);wav.writeUInt32LE(rate*4,28)
wav.writeUInt16LE(4,32);wav.writeUInt16LE(16,34);wav.write('data',36);wav.writeUInt32LE(wav.length-44,40)
for(let i=0;i<size;i++){
 const gain=32678*Math.min(1,(size-i)/(rate*1.62))**1.6
 wav.writeInt16LE(Math.round(gain*Math.tanh(1.48*left[i]/peak)),44+4*i)
 wav.writeInt16LE(Math.round(gain*Math.tanh(1.48*right[i]/peak)),46+4*i)
}
fs.writeFileSync(path.resolve(__dirname,'../../SkyRelay/assets/audio/letters_reprise.wav'),wav)
console.log(duration,'seconds',wav.length,'bytes')
