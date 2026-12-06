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
