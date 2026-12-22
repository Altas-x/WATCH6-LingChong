// Run with Node 24. This exercises the ArkTS controllers using simulated device APIs.
const assert = require('node:assert/strict')
const fs = require('node:fs')
const ts = require('node:module').stripTypeScriptTypes
const root = require('node:path').resolve(__dirname, '../entry/src/main/')
const read = name => fs.readFileSync(root+'/ets/pages/'+name+'.ets','utf8')
  .replaceAll('export ','').replace(/^import .*$/gm,'')
const page = read('Index')
const body = page.split('@Builder')[0].split('struct Index {')[1]
  .replaceAll('@State ','').replace(/@(Storage(Link|Prop)|Watch)\('[^']+'\) /g,'')
let t=5000, timerId=0, clock=new Map(), active=false, misses=1, registrations=0, mutedHardware=false
let watchers=new Set(), selected=[], loaded=0, playing=0, releases=0, files=new Set(), plays=[], audioMap=new Map(), delayed=[], slow=false
function allocate(fn,ms){const id=++timerId;clock.set(id,{fn,t:t+ms});return id}
function advance(ms){
 const until=t+ms
 for(;;){
   const next=[...clock].filter(a=>a[1].t<=until).sort((a,b)=>a[1].t-b[1].t)[0]
   if(!next)break
   clock.delete(next[0]);t=next[1].t;next[1].fn()
 }
 t=until
}
class Result{constructor(consumed){this.consumed=consumed}}
class None{}
class Click{constructor(node){this.id=node.id}}
class Slide extends Click{constructor(node,n){super(node);this.n=n}}
const api={
 enableSmartTapAndSlideGestures(on){active=on;if(on)registrations++},
 registerMonitor(fn){watchers.add(fn)},unregisterMonitor(fn){watchers.delete(fn)},
 requestSelected(id){selected.push(id)},clearSelected(){}
}
const owner={
 getRawFdSync(file){
  assert(!files.has(file));files.add(file)
  const fd=++loaded;audioMap.set(fd,file)
  return {fd,offset:0,length:fs.statSync(root+'/resources/rawfile/'+file).size}
 },
 closeRawFdSync(file){assert(files.delete(file))}
}
const media={createSoundPool:async max=>{
 assert.equal(max,1)
 let callback
 return {on(kind,fn){callback=fn},
  async load(fd){if(slow)delayed.push(()=>callback(fd));else callback(fd);return fd},
  async play(id,p){assert.equal(p.loop,0);assert.equal(playing,0);plays.push(audioMap.get(id));playing=id;return id},
  async stop(id){if(playing===id)playing=0},async unload(id){audioMap.delete(id)},async release(){releases++}}
}}
const context={animateTo:(opts,fn)=>fn(), getHostContext:()=>({resourceManager:owner}),
 getSmartGestureController(){if(misses-->0)throw Error('simulated late stage');return api},
 getFrameNodeById(id){return {id}}}
const inputs={setTimeout:allocate,clearTimeout:id=>clock.delete(id),Date:{now:()=>t},context,
 Curve:{},GestureHandlingResolution:Result,NoneActionProposal:None,ClickActionProposal:Click,
 PageSwitchActionProposal:Slide,OperateIntention:{SLIDE_FORWARD:1,TAP:0,BACK_PRESS:2},
 TouchType:{Down:0,Up:1,Move:2,Cancel:3},SmartGestureAction:{CLICK:1,SELECT:2,PAGE_FORWARD:3,SCROLL_FORWARD:4,BACK_PRESS:5},
 media,audio:{StreamUsage:{STREAM_USAGE_MUSIC:0}},vibrator:{startVibration:async()=>{}},
 canIUse:key=>!mutedHardware||!key.includes('SoundPool')}
const code=[read('Friends'),read('Voice'),page.split('@Entry')[0],
 'class Index {getUIContext(){return context;}\n'+body+'\n}'].join('\n')
const p=new Function(...Object.keys(inputs),ts(code)+';return new Index()')(...Object.values(inputs))
const ready=()=>new Promise(resolve=>setImmediate(resolve))
function air(i,action){assert.equal(watchers.size,1);return [...watchers][0]({operateIntention:i,action})}
function touch(type,x=115,y=110){p.touch({type,touches:[{x,y}],changedTouches:[{x,y}]})}
function hold(y=110){touch(0,115,y);advance(580);touch(1,115,y);p.clickControl()}
function tap(){touch(0);advance(40);touch(1);p.clickControl()}
function exists(name){assert(fs.statSync(root+'/resources/rawfile/'+name).size>0,name)}
async function test(){
 p.aboutToAppear();p.onPageShow();p.screenReady();advance(1100);await ready()
 assert(active);assert.equal(watchers.size,1);assert(registrations>0);assert.equal(selected.at(-1),'wrist_card_0')
 const prior=registrations;p.onStageFocus();advance(250);assert(registrations>prior);assert.equal(watchers.size,1)
 assert.equal(p.cards.length,9)
 let count=0
 for(let i=0;i<9;i++){
   const pet=p.cards[i]
   assert.equal(p.pos,i);assert.equal(p.action,0)
   exists('pets/still_'+i+'.webp');exists('sky_'+i+'.svg')
   for(let j=0;j<pet.clips.length;j++){
     const c=pet.clips[j];count++
     const webp=fs.readFileSync(root+'/resources/rawfile/pets/'+c.file+'.webp')
     assert.equal(webp.toString('ascii',8,12),'WEBP')
     assert(c.ms>=100)
     if(!j)continue
     exists('voices/'+c.sound+'.wav')
     const before=plays.length
     assert(air(0).selectedProposal instanceof Click)
     if(j%2===0)p.clickControl()
     advance(170);p.clickControl();air(0)
     await ready()
     assert.equal(p.action,j);assert.equal(plays.length,before+1)
     assert.equal(plays.at(-1),'voices/'+c.sound+'.wav')
     advance(c.ms+80);await ready()
     assert.equal(p.action,0);assert(!playing);assert.equal(files.size,0)
   }
   tap();await ready();assert.equal(p.action,1);assert(playing)
   hold();await ready();assert(!p.soundOn&&!playing)
   hold();await ready();assert(p.soundOn&&playing)
   advance(400)
   const answer=air(1);assert(answer.consumed)
   if(i<8){assert(answer.selectedProposal instanceof Slide);if(i%2===0)p.nativePage(i+1)}
   advance(350);await ready();assert.equal(p.pos,(i+1)%9);assert.equal(p.savedPos,p.pos);assert.equal(p.action,0)
   assert(!playing);advance(330)
 }
 assert.equal(count,214)
 p.crown({degree:-16,stopPropagation(){}});assert.equal(p.pos,8)
 touch(0);touch(2,115,40);touch(1,115,40);advance(600);assert.equal(p.pos,0)
 touch(0,140);touch(2,85);touch(1,85);advance(480);assert.equal(p.pos,1)
 touch(0,60);touch(2,170);touch(1,170);p.nativePage(0);advance(500);assert.equal(p.pos,0)
 hold(20);advance(220);assert(p.inTest)
 const before=p.tapCount;air(0);advance(300);air(1);assert.equal(p.tapCount,before+1);assert.equal(p.pos,0)
 tap();advance(450);assert(!p.inTest)
 slow=true;tap();await ready();assert(delayed.length>0)
 p.turn(1);await ready();delayed.splice(0).forEach(fn=>fn());await ready();assert(!playing)
 slow=false;advance(450);tap();await ready();assert(playing)
 p.onPageHide();await ready();assert(!active&&!playing&&!files.size&&!watchers.size&&!clock.size)
 mutedHardware=true;p.onPageShow();advance(980);air(0);advance(180);await ready()
 assert(p.action>0&&!playing)
 p.aboutToDisappear();await ready();assert(!files.size&&!clock.size)
 console.log('PASS | 9 pets | '+count+' catalog entries | '+plays.length+' plays | tap/slide, fallback+dedupe, wrap, crown, touch, mute, diagnostic, late/no audio, cleanup')
}
test().catch(err=>{console.error(err);process.exitCode=1})

