const fs=require('node:fs');
const vm=require('node:vm');
const assert=require('node:assert/strict');
const source=fs.readFileSync(__dirname+'/index.html','utf8').split('<script>')[1].split('</script>')[0];
new vm.Script(source);
const behavior=source.slice(0,source.indexOf('const $='));
const sound=source.slice(source.indexOf('function rain('),source.indexOf('function getBuffer('));
const context=vm.createContext({assert});
vm.runInContext(behavior+sound+`
assert.equal(verdict('before'),'align');
const keys=tracks.flatMap(t=>t.events.map(e=>key(t,e)));
assert.equal(new Set(keys).size,keys.length);
offsets.gate=3;offsets.office=-3;
assert.equal(isAligned(),true);
assert.equal(verdict('before'),'count');
for(const k of ['latch','engine','boat-horn'])picked.add(k);
assert.equal(verdict('before'),'evidence');
picked.delete('boat-horn');picked.add('shutter');
assert.equal(verdict(undefined),'choice');
assert.equal(verdict('after'),'wrong');
assert.equal(verdict('before'),'win');
const moments=tracks.flatMap(t=>t.events.map(e=>[e[1],e[0]+offsets[t.id]]));
assert.deepEqual(moments.filter(e=>e[0]==='horn').map(e=>e[1]),[7,7,7]);
assert.equal(moments.find(e=>e[0]==='latch')[1],9);
assert.equal(moments.find(e=>e[0]==='engine')[1],12);
assert.equal(moments.find(e=>e[0]==='shutter')[1],14);
for(const t of tracks){
 let min=1,max=-1,n=rain(42);
 for(let i=0;i<21*8000;i++){let v=sample(t,i/8000,n());assert.ok(Number.isFinite(v));min=Math.min(min,v);max=Math.max(max,v)}
 assert.ok(min>-.98&&max<.98&&max-min>.2);
}
`,context);
console.log('Time alignment, evidence, verdict and audio checks passed');

const playback=source.slice(source.indexOf('let ac,master'),source.indexOf("$('mix').onclick"));
const shiftFn=source.slice(source.indexOf('function shift('),source.indexOf('function updateCount('));
const nodes=new Map(), sounds=[];
const node=id=>{if(!nodes.has(id))nodes.set(id,{textContent:'',style:{}});return nodes.get(id)};
class FakeAudio {
 constructor(){this.state='running';this.currentTime=10;this.sampleRate=10}
 async resume(){}
 createGain(){return {gain:{value:1,cancelScheduledValues(){},setValueAtTime(v){this.value=v}},connect(){}}}
 createBuffer(){return {getChannelData:()=>new Float32Array(210)}}
 createBufferSource(){const s={stopped:false,connect(){},disconnect(){},stop(){this.stopped=true},start(when){this.when=when}};sounds.push(s);return s}
}
const playbackContext=vm.createContext({assert,sounds,$:node,window:{AudioContext:FakeAudio},performance:{now:()=>0},
 document:{querySelector:node,querySelectorAll:()=>[]},requestAnimationFrame:()=>1,cancelAnimationFrame:()=>{}});
vm.runInContext(behavior+'\nconst clamp=(n,a,b)=>Math.max(a,Math.min(b,n)); const draw=()=>{}; const idHash=()=>42;\n'+shiftFn+playback+`
(async function(){
 const gate=tracks[0];
 await startPlay();
 assert.equal(sounds.length,3);
 shift(gate,0);
 assert.equal(sounds.filter(s=>s.stopped).length,0);
 shift(gate,1);
 assert.equal(offsets.gate,1);
 assert.equal(sounds.filter(s=>s.stopped).length,3);
 assert.match($('playStatus').textContent,/重新试听/);
 await startPlay();
 assert.equal(sounds.length,6);
 assert.ok(Math.abs(sounds[3].when-sounds[4].when-1)<1e-6);
 await startPlay(gate);
 assert.equal(sounds.length,7);
 shift(gate,2);
 assert.equal(sounds[6].stopped,false);
 assert.equal(offsets.gate,2);
})()
`,playbackContext).then(()=>console.log('Playback adjustment regressions passed'),e=>{console.error(e);process.exitCode=1});
