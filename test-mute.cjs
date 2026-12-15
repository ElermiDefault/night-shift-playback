const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');
const code=fs.readFileSync(process.argv[2]??(__dirname+'/index.html'),'utf8').split('<script>')[1].split('</script>')[0];
const cut=(a,b)=>code.slice(code.indexOf(a),code.indexOf(b));
const entry=cut('let ac,master',"$('loop').onclick");
async function check(mode,{mutedAtStart=false,unavailable=false,loop=false,aligned=false}={}){
 const sounds=[],nodes=new Map();
 const state={now:0,callback:null,resumes:0};
 const gain={value:1,cancelScheduledValues(){},setValueAtTime(v){this.value=v},setTargetAtTime(v,_,period){assert.ok(period>0);this.value=v}};
 const node=id=>{if(!nodes.has(id))nodes.set(id,{textContent:'',style:{},setAttribute(k,v){this[k]=v}});return nodes.get(id)};
 class FakeAudio{
  constructor(){this.state='suspended';this.sampleRate=10}
  get currentTime(){return 10+state.now/1000}
  async resume(){state.resumes++;if(!unavailable)this.state='running'}
  createGain(){return {gain,connect(){}}}
  createBuffer(){return {getChannelData:()=>new Float32Array(210)}}
  createBufferSource(){const s={stopped:false,connect(){},disconnect(){},stop(){this.stopped=true},start(){}};sounds.push(s);return s}
 }
 const ctx=vm.createContext({assert,sounds,state,gain,node,$:node,window:{AudioContext:FakeAudio},
  document:{querySelector:node,querySelectorAll:()=>[]},performance:{now:()=>state.now},
  requestAnimationFrame:fn=>{state.callback=fn;return 1},cancelAnimationFrame:()=>{state.callback=null},
  mode,n:mode==='mix'?3:1,mutedAtStart,unavailable,loop,aligned});
 await vm.runInContext(cut('const tracks=','const $=')+
 'const clamp=(n,a,b)=>Math.max(a,Math.min(b,n)); const idHash=()=>42;\n'+code.match(/const px=[^;]+;/)[0]+entry+`
 (async()=>{
  if(mutedAtStart)node('mute').onclick();
  const only=n===1?tracks.find(t=>t.id===mode):undefined;
  if(aligned)Object.assign(offsets,{gate:3,office:-3});
  await startPlay(only);
  if(aligned&&!only){
   state.callback(state.now=1000);
   assert.match(node('playStatus').textContent,/-2[.]0 秒/);
  }
  const when=aligned?(only?only.horn:10)*1000:7000;
  state.callback(state.now=when);
  assert.match(node('playStatus').textContent,/工作台 7[.]0 秒/);
  for(const t of only?[only]:tracks)
   assert.equal(node('[data-track='+t.id+'] .head').style.left,'50%');
  if(unavailable){
   assert.equal(sounds.length,0);
   node('mute').onclick();
   assert.equal(active,null);
   assert.match(node('playStatus').textContent,/重试听音/);
   return;
  }
  assert.equal(sounds.length,n);
  node('mute').onclick();
  await Promise.resolve();
  state.callback(state.now=when+100);
  assert.match(node('playStatus').textContent,/7\.1 秒/);
  assert.equal(sounds.filter(s=>s.stopped).length,0);
  assert.equal(gain.value,mutedAtStart?1/n:0);
  node('mute').onclick(); node('mute').onclick(); node('mute').onclick();
  assert.equal(sounds.length,n);
  assert.equal(gain.value,mutedAtStart?0:1/n);
  if(loop){
   repeat=true;
   state.callback(state.now=22000);
   await Promise.resolve();
   assert.equal(sounds.length,2*n);
   assert.ok(sounds.slice(0,n).every(s=>s.stopped));
   assert.equal(gain.value,1/n);
  }
 })()`,ctx);
}
(async()=>{
 for(const mode of ['mix','gate','boat','office']) await check(mode,{aligned:true});
 await check('mix',{loop:true}); await check('gate');
 await check('mix',{mutedAtStart:true}); await check('gate',{mutedAtStart:true});
 await check('mix',{unavailable:true});
 console.log('Mute continuity, loop, audio fallback and workbench-clock / horn-marker checks passed');
})().catch(e=>{console.error(e);process.exitCode=1});
