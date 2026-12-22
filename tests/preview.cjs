const fs=require('node:fs'), vm=require('node:vm'), assert=require('node:assert/strict'), path=require('node:path')
const root=path.resolve(__dirname,'..')
const src=fs.readFileSync(path.join(root,'灵宠图鉴.html'),'utf8').split('<script>')[1].split('</script>')[0]
const resources=new Set()
function exists(f){assert(fs.existsSync(path.join(root,f)),f);resources.add(f)}
let plays=0
class El{
 constructor(){this.children=[];this.style={setProperty(){}}}
 set src(f){exists(f)}
 setAttribute(){}
 appendChild(b){this.children.push(b)}
 replaceChildren(...b){this.children=b}
 append(...b){this.children.push(...b)}
 setPointerCapture(){}
}
class Audio extends El{
 pause(){}
 async play(){plays++}
}
const ids={}
const ctx={Image:El,Option:class{constructor(n,i){this.n=n;this.i=i}},Audio,document:{createElement(){return new El()},getElementById(id){return ids[id]??=new El()},body:new El(),documentElement:new El(),addEventListener(){}},setTimeout(){return 1},clearTimeout(){}}
vm.runInNewContext(src,ctx)
assert.equal(ids.list.children.length,9)
let count=0
for(let i=0;i<9;i++){
 ids.list.children[i].onclick();assert(ids.title.textContent)
 for(const opt of ids.pick.children){ids.pick.value=String(opt.i);ids.pick.onchange();count++}
}
assert.equal(count,214);assert.equal(plays,205)
ids.audio.onclick();ids.action.onclick();assert.equal(plays,205)
ids.audio.onclick();assert.equal(plays,206)
ctx.document.onkeydown({key:'ArrowRight'});assert.equal(ids.title.textContent,'蓝毛小女仆')
console.log('PASS | gallery, 9 pets, 214 clips, 205 sound triggers, mute and navigation | resources',resources.size)
