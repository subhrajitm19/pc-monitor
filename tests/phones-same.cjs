/* Phones look as in an earlier version: every screen is drawn by both, with the same data and a clock that stands still, and
   the pictures are compared pixel by pixel, at the top and further down.
     node tests/phones-same.cjs OLD/app/assets/index.html [NEW/index.html]
   Texts that were changed on purpose are in MEANT and are given to the old version too. DIFF=folder saves pictures that differ.
   The browser rounds the edge of a corner differently from one run to the next, also when a version is compared with itself.
   A difference of 1 or 2 of 255, or up to 8 in at most three pixels, is therefore counted, not reported. */
const {chromium}=require('playwright'),fs=require('node:fs'),path=require('node:path'),{open,still,SCREENS}=require('./tablet-page.cjs');
const [OLD,NEW]=process.argv.slice(2),SIZES=[[320,640],[360,800],[392,850],[430,932],[740,360],[850,392],[915,412]],MEANT=[['Loading processes…','Loading programs…']];
if(!OLD)throw new Error('Give the index.html of the earlier version');
const compare=async l=>{const [a,b]=await Promise.all(l.map(async s=>{const i=new Image();i.src='data:image/png;base64,'+s;await i.decode();const c=document.createElement('canvas');c.width=i.width;c.height=i.height;const g=c.getContext('2d');g.drawImage(i,0,0);return g.getImageData(0,0,c.width,c.height)}));if(a.width!==b.width||a.height!==b.height)return 255;let m=0,over=new Set();for(let i=0;i<a.data.length;i++){const d=Math.abs(a.data[i]-b.data[i]);if(d>m)m=d;if(d>2)over.add(i>>2)}return m<=8&&over.size<=3?0:m};
async function pictures(b,app,w,h,name,to,bad){const p=await open(b,{w,h,...(app?{app:path.resolve(app)}:{}),paired:name!=='Not paired'});await to(p);await still(p);
 await p.evaluate(m=>{for(const e of document.querySelectorAll('body *'))for(const t of e.childNodes)if(t.nodeType===3)for(const [a,z] of m)if(t.data.includes(a))t.data=t.data.replace(a,z)},MEANT);
 const l=[await p.screenshot()];for(const box of ['#main','#sheet']){const max=await p.evaluate(s=>{const e=document.querySelector(s);return e.id==='sheet'&&!e.classList.contains('in')?0:e.scrollHeight-e.clientHeight},box);
  for(let y=h*.6;y<max+h*.6&&max>0;y+=h*.6){await p.evaluate(([s,y])=>{document.querySelector(s).scrollTop=y},[box,y]);await p.waitForTimeout(20);l.push(await p.screenshot())}}
 if(p.errors.length)bad.push(`${name} ${w}: ${p.errors[0]}`);await p.close();return l}
(async()=>{const b=await chromium.launch({headless:true,executablePath:process.env.CHROMIUM_PATH||undefined,args:['--no-sandbox']}),calc=await b.newPage(),bad=[];let n=0,exact=0,near=0,again=0;
 for(const [name,to] of [...SCREENS,['Not paired',async()=>{}]])await Promise.all(SIZES.map(async([w,h])=>{let found;
  // Under load the browser now and then draws an edge otherwise. A real difference is there every time, so both are drawn again.
  for(let turn=0;turn<3;turn++){const [x,y]=await Promise.all([OLD,NEW].map(a=>pictures(b,a,w,h,name,to,bad)));found={list:[],n:x.length,exact:0,near:0};
   if(x.length!==y.length){found.list=[`${name} ${w}x${h}: ${x.length} and ${y.length} pictures long`];continue}
   for(let i=0;i<x.length;i++){if(x[i].equals(y[i])){found.exact++;continue}const m=await calc.evaluate(compare,[x[i],y[i]].map(s=>s.toString('base64')));if(!m){found.near++;continue}
    found.list.push(`${name} ${w}x${h}, picture ${i+1} of ${x.length}, by ${m} of 255`);if(process.env.DIFF){fs.mkdirSync(process.env.DIFF,{recursive:true});[[x,'old'],[y,'new']].forEach(([l,t])=>fs.writeFileSync(path.join(process.env.DIFF,`${name} ${w} ${i+1} ${t}.png`),l[i]))}}
   if(!found.list.length)break;again++}
  n+=found.n;exact+=found.exact;near+=found.near;bad.push(...found.list)}));
 await b.close();console.log(`${n} pictures at ${SIZES.length} sizes: ${exact} equal to the last bit, ${near} within rounding, ${bad.length} different. Screens drawn again: ${again}`);bad.forEach(x=>console.log('  '+x));if(bad.length)process.exitCode=1})().catch(e=>{console.error(e);process.exit(1)});
