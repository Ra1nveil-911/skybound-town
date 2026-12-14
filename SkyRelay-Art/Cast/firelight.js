// Two original cues. 4/4 in D at 96 BPM. The final two bars leave room for the bells.
const fs = require('fs'), path = require('path')
const rate=32000, tau=2*Math.PI, beat=.625
const I=[38,57,62,66], V=[33,52,61,64], vi=[35,54,59,62], IV=[31,50,59,62], ii=[40,55,59,64], iii=[42,57,61,66]
const chords=[I,V,vi,IV,I,iii,IV,V,vi,iii,IV,I,ii,vi,IV,V, I,V,vi,IV,ii,V,I,I]
const tune=[[74,76,78,81],[76,73,69,71],[74,78,76,74],[71,69,67,69],[74,78,81,86],[85,81,78,76],[79,83,81,79],[76,73,69,73],
 [71,74,78,83],[78,73,76,81],[79,76,74,71],[69,74,78,81],[76,79,83,86],[85,83,78,74],[79,81,83,86],[88,85,81,73],
 [74,76,78,81],[85,81,76,73],[83,81,78,74],[79,78,74,71],[76,79,83,86],[81,76,73,69],[74,78,81,86],[86,81,78,74]]
function compose(trailer){
 const buf=new Float32Array(rate*60)
 let seed=4266
 function rng(){seed=(Math.imul(1664525,seed)+1013904223)>>>0;return seed/4294967296}
 function add(at,len,sample) {
  const s=Math.round(at*rate)
  for(let i=0;i<Math.round(len*rate)&&s+i<buf.length;i++)if(s+i>=0)buf[s+i]+=sample(i/rate)
 }
 function note(at,n,dur,vol,style){
  const w=440*tau*2**((n-69)/12)
  add(at,dur,t=>{
   const q=t*w
   if(style===0)return vol*(Math.sin(q)+.37*Math.sin(q*2.003)+.19*Math.sin(q*4.012)+.04*Math.sin(q*6.73))*(1-Math.exp(-t*300))*Math.exp(-4.7*t/dur)
   if(style===1)return vol*(.43*Math.sin(q)+.33*Math.sin(q*1.003)+.21*Math.sin(q*.997)+.18*Math.sin(q*2.005)+.09*Math.sin(q*3.005))*(1-Math.exp(-t*6))*Math.min(1,(dur-t)*1.8)*Math.exp(-.31*t)
   return vol*(.7*Math.sin(q)+.24*Math.sin(q*2)+.16*Math.sin(q*3))*(1-Math.exp(-t*70))*Math.exp(-5*t/dur)
  })
 }
 for(let k=0;k<24;k++){
  let start=k*2.5,ch=chords[k],mel=tune[k],power=k<4?.7:k<9?.84:k<16?1:1.16
  for(let j=0;j<4;j++)note(start+.032*j,ch[j],3.27,j===0?.182:.096,1)
  for(let i=0;i<8&&k<23;i++)note(start+i*beat*.5,ch[[1,2,3,2,1,3,2,3][i]]+(i%4===3?12:0),.78,.092*power,2)
  for(let j=0;j<4;j++){
   let t=start+[0,.5,1.5,2.5][j]*beat
   note(t,mel[j],1.8,.118*power,0)
   if(k>3)note(t+.16,mel[j]-12,1.04,.059*power,1)
   if(k>11&&k<23)note(t+.026,mel[j]+12,1.05,.029*power,0)
   if((trailer||k>=12)&&k<23){
    if(!(j%2))add(start+j*beat,.36,s=>Math.sin(tau*(48*s+1.76*(1-Math.exp(-34*s))))*Math.exp(-14*s)*.23)
    let last=0
    add(start+j*beat+beat/2,.1,s=>{let v=rng()-.5,res=(v-last)*Math.exp(-63*s)*.04;last=v;return res})
   }
  }
 }
 if(!trailer){
  const starts=[0,9,17,25,33,41,48,55,60]
  for(let ix=0;ix<8;ix++)for(let k=0;k<Math.ceil((starts[ix+1]-starts[ix])/.78);k++){
   const at=starts[ix]-.25+k*.78
   if(at>58.36)break
   let bass=0, mid=0, energy=.06+.103*rng()
   add(at-.46,.49,s=>Math.sin((500*s+710*s*s)*tau)*Math.sin(s*Math.PI/.49)**2*.009)
   add(at+.093,1.16,s=>{
    let w=rng()-.5
    bass=.986*bass+.014*w
    mid=.87*mid+.13*w
    return energy*(bass*23+mid*2.5+Math.sin(tau*(52*s+.68*(1-Math.exp(-47*s))))*.52)*Math.exp(-s*5.1)*(1-Math.exp(-s*170))})
   for(let i=0;i<15;i++)add(at+.22+.72*rng(),.06,s=>(rng()-.5)*Math.exp(-s*92)*.059)
  }
 }
 for(let i=0;i<buf.length;i++){
   if(i>8765)buf[i]+=.139*buf[i-8765]
   if(i>13266)buf[i]+=.104*buf[i-13266]
 }
 const out=Buffer.alloc(44+buf.length*2)
 out.write("RIFF");out.writeUInt32LE(out.length-8,4);out.write("WAVEfmt ",8);out.writeUInt32LE(16,16);out.writeUInt16LE(1,20);out.writeUInt16LE(1,22);out.writeUInt32LE(rate,24);out.writeUInt32LE(rate*2,28);out.writeUInt16LE(2,32);out.writeUInt16LE(16,34);out.write("data",36);out.writeUInt32LE(out.length-44,40)
 for(let i=0;i<buf.length;i++)out.writeInt16LE(Math.round(29700*Math.tanh(buf[i]*1.65)*Math.min(1,(buf.length-i)/(1.27*rate),i/(.034*rate))),44+i*2)
 fs.writeFileSync(path.resolve(__dirname,'../../',trailer?'tmp/cloud/promo.wav':'SkyRelay/assets/audio/firelight.wav'),out)
}
compose(false)
compose(true)
