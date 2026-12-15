const {readFileSync}=require('node:fs');
const vm=require('node:vm');
const assert=require('node:assert/strict');
const source=readFileSync(process.argv[2]??__dirname+'/index.html','utf8').split('<script>')[1];
const cut=(from,to)=>source.slice(source.indexOf(from),source.indexOf(to));
function element() {
  const children=[],selectors=new Map(),attrs={};
  return {dataset:{},children,attrs,textContent:'',append(el){children.push(el)},
    querySelector(sel){
      if(!selectors.has(sel))selectors.set(sel,element());
      return selectors.get(sel);
    },
    setAttribute(k,v){attrs[k]=v},
  };
}
const nodes=new Map(), all=[];
const $=id=>{if(!nodes.has(id))nodes.set(id,element());return nodes.get(id)};
const document={
 createElement(tag){const el=element();if(tag==='button')all.push(el);return el},
 querySelectorAll(){return all},
};
vm.runInNewContext(cut('const tracks=','const $=')+cut('function updateCount','let ac,master'),{$,document,draw(){}});
const clue=id=>all.find(n=>n.dataset.evidence===id);
const card=id=>$('tracks').children.find(n=>n.dataset.track===id).querySelector('.clue-status');
const count=n=>assert.equal($('count').textContent,'证据 '+n+' / 3');
['gate-horn','latch','engine'].forEach((id,i)=>{clue(id).onclick();count(i+1)});
clue('shutter').onclick();count(3);
assert.equal($('result').textContent,'');
assert.match(card('office').textContent,/已选满三条/);
assert.equal(clue('shutter').attrs['aria-pressed'],'false');
clue('boat-horn').onclick();count(3);
assert.equal(card('office').textContent,'');
assert.match(card('boat').textContent,/已选满三条/);
clue('gate-horn').onclick();count(2);
assert.equal(card('boat').textContent,'');
clue('shutter').onclick();count(3);
assert.equal(clue('gate-horn').attrs['aria-pressed'],'false');
assert.equal(clue('shutter').attrs['aria-pressed'],'true');
assert.equal(card('office').textContent,'');
console.log('Evidence cap, warning placement, cross-card clearing and replacement passed');
