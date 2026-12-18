'use strict';
const assert=require('node:assert/strict');
const fs=require('node:fs'), vm=require('node:vm');
const {pathToFileURL}=require('node:url');
const code=fs.readFileSync(__dirname+'/maintenance.html','utf8').split('<script>')[1].split('</script>')[0];
new vm.Script(code);
const foley=vm.runInNewContext(code.slice(0,code.indexOf('const $='))+';makeFoley');
for(const kind of ['knock','mimic','boots','wrong','send','pump','b2','seal','exit']){
  const {stereo:[l,r],seconds}=foley(kind);
  assert.equal(l.length,Math.round(seconds*24000));assert.equal(l.length,r.length);
  let peak=0,total=0,diff=0;
  for(let i=0;i<l.length;i++){
    assert(Number.isFinite(l[i])&&Number.isFinite(r[i]));
    peak=Math.max(peak,Math.abs(l[i]),Math.abs(r[i]));total+=l[i]**2+r[i]**2;diff+=Math.abs(l[i]-r[i]);
  }
  assert(peak>.028&&peak<.73);assert(total>1);assert(diff>1);
  assert.equal(l[0],0);assert(Math.abs(l.at(-1))<.001);
  console.log(kind,seconds+'s','peak',peak.toFixed(3),'rms',Math.sqrt(total/(l.length*2)).toFixed(4));
}
if(process.env.CHROMIUM_PATH)(async()=>{
  const {chromium}=require('playwright');
  const browser=await chromium.launch({executablePath:process.env.CHROMIUM_PATH,args:['--no-sandbox']});
  try{
    for(const cfg of [{viewport:{width:375,height:812},hasTouch:true,isMobile:true},{viewport:{width:1150,height:850}}]){
      const p=await browser.newPage(cfg);const errors=[];
      p.on('pageerror',e=>errors.push(e.message));
      await p.addInitScript(()=>{
        const AC=window.AudioContext;
        window.__audioBuffers=[];window.__audioStarts=0;
        const orig=AC.prototype.createBuffer;
        AC.prototype.createBuffer=function(...a){window.__audioBuffers.push(a);return orig.apply(this,a);};
        const launch=AudioBufferSourceNode.prototype.start;
        AudioBufferSourceNode.prototype.start=function(...a){window.__audioStarts++;return launch.apply(this,a);};
      });
      const click=s=>cfg.hasTouch?p.locator(s).tap():p.locator(s).click();
      const has=async(s,t)=>{await p.waitForFunction(([q,needle])=>document.querySelector(q).textContent.includes(needle),[s,t]);};
      const url=process.env.PREVIEW_URL??pathToFileURL(__dirname+'/maintenance.html').href;
      await p.goto(url);
      assert(await p.locator('#boot').isVisible());assert(await p.locator('#game').isHidden());
      assert(await p.evaluate(()=>document.documentElement.scrollWidth<=innerWidth));
      if(cfg.hasTouch)await p.screenshot({path:'/tmp/night-shift-rebuild-375.png'});
      await click(cfg.hasTouch?'#silent':'#start');
      assert(await p.locator('#transmit').isDisabled());
      await click('[data-clip=knock]');await click('#listen');
      if(cfg.hasTouch){await has('#caption','锁舌');assert.equal(await p.evaluate(()=>window.__audioStarts),0);}
      else{await p.waitForFunction(()=>window.__audioStarts===1);}
      await click('#stop');assert(await p.locator('#stop').isDisabled());
      await click('[data-route=pump]');await click('#transmit');await has('#feedback','空响');
      await click('[data-clip=mimic]');await click('#transmit');await has('#feedback','还在原地');
      await click('[data-clip=boots]');await click('[data-route=b2]');await click('#transmit');await has('#feedback','门把手');
      await click('[data-route=pump]');await click('#transmit');
      assert(await p.locator('#verify').isVisible());assert(await p.locator('#open').isDisabled());
      await click('[data-scan=pump]');await click('[data-scan=b2]');await has('#readB2','滴水');
      assert(await p.locator('#open').isDisabled());assert(!(await p.locator('#readPump').textContent()).includes('折返'));
      await click('[data-scan=pump]');await has('#readPump','折返');
      await click('#open');await has('#verifyState','折回来了');assert(await p.locator('#end').isHidden());
      await click('#isolate');assert(await p.locator('#open').isDisabled());await has('#verifyState','锁闭');
      await click('#open');await has('#endTitle','她上来了');
      if(cfg.hasTouch){assert.equal(await p.evaluate(()=>window.__audioStarts),0);}
      else{
        assert(await p.evaluate(()=>window.__audioStarts)>=9);
        assert(await p.evaluate(()=>window.__audioBuffers.every(([ch,,hz])=>ch===2&&hz===24000)));
      }
      await click('#replay');assert(await p.locator('#end').isHidden());assert(await p.locator('#transmit').isDisabled());
      assert.deepEqual(errors,[]);assert(await p.evaluate(()=>document.documentElement.scrollWidth<=innerWidth));
      await p.close();console.log(cfg.viewport.width+'px', 'main path, failures, reset, audio mode passed');
    }
  }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
