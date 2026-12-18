const assert=require('node:assert/strict');
const {readFileSync}=require('node:fs');
const vm=require('node:vm');
const source=readFileSync(__dirname+'/rooftop.html','utf8').split('<script>')[1].split('</script>')[0];
const cut=(a,b)=>source.slice(source.indexOf(a),source.indexOf(b));
vm.runInNewContext(cut('const tracks=','const $=')+cut('function rain','function getBuffer')+`
let possibilities=[], keys=tracks.flatMap(t=>t.events.map(e=>key(t,e)));
assert.equal(keys.length,new Set(keys).size);
for(let roof=-6;roof<=6;roof++)for(let studio=-6;studio<=6;studio++){
 Object.assign(offsets,{roof,studio});
 if(chimesFit())possibilities.push([roof,studio,isAligned(),times(tracks[0],'fall')[0]>times(tracks[2],'slate')[0]]);
}
assert.equal(JSON.stringify(possibilities),JSON.stringify([[-1,-3,false,false],[-1,1,false,false],[3,-3,true,true],[3,1,false,false]]));
for (const track of tracks) {
 let noise=rain(1); for(let i=0;i<168000;i++) assert.ok(Math.abs(sample(track,i/8000,noise()))<1);
 const eventSamples=(type)=>{const isolated={events:track.events.filter(e=>e[1]===type)};const start=isolated.events[0][0];return Array.from({length:4800},(_,i)=>sample(isolated,start+i/8000,0)-sample({events:[]},start+i/8000,0))};
 assert.ok(Math.max(...eventSamples('relay').map(Math.abs))>0.15);
 assert.ok(Math.max(...eventSamples('chime').map(Math.abs))>0.12);
}
`,{assert});
console.log('Second-case alignment alternatives and audio bounds passed');
