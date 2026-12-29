function num(v){const m=String(v).replace(',','.').match(/-?\d+(\.\d+)?/);if(!m)return null;let n=+m[0];
 if(/KB\/s/i.test(v))n*=1024;else if(/MB\/s/i.test(v))n*=1048576;else if(/GB\/s/i.test(v))n*=1073741824;return n}
function parse(j){const out=[];
 const walk=(node,path)=>{const k=node.Children||[];
  if(k.length){k.forEach(c=>walk(c,path.concat(node.Text)));return}
  if(node.Value===undefined||node.Value===''||path.length<2)return;
  const type=text(node.Type||path[path.length-1]),id=text(node.SensorId)||path.map(text).join('/')+'/'+text(node.Text);
  out.push({id,dev:id.replace(/\/[^/]+\/[^/]+$/,''),hw:text(path[0]),type,name:text(node.Text),value:text(node.Value),min:text(node.Min)||'–',max:text(node.Max)||'–',n:num(node.Value)})};
 (j.Children||[]).forEach(pc=>(pc.Children||[]).forEach(h=>walk(h,[])));return out}
function level(s){if(!s||s.n===null)return'';if(/temp/i.test(s.type)&&!/warning|critical|limit|resolution|sensor (low|high)/i.test(s.name)){const x=/hot ?spot/i.test(s.name)?10:0;return s.n>=+cfg.hot+x?'hot':s.n>=+cfg.warn+x?'warn':''}
 if(/load/i.test(s.type)&&(/^\/(v?ram)/.test(s.dev)||/used space/i.test(s.name)))return s.n>=95?'hot':s.n>=85?'warn':'';return''}
function kind(list){const id=list[0].dev,has=r=>list.some(s=>r.test(s.name));
 if(/^\/(amd|intel)cpu/.test(id))return'cpu';if(/^\/gpu/.test(id))return'gpu';if(/^\/vram/.test(id))return'vram';if(/^\/ram/.test(id))return'ram';
 if(/^\/nic/.test(id)||has(/download speed/i))return'net';if(/^\/(nvme|ssd|hdd|ata|storage|scsi)/.test(id)||has(/used space/i))return'disk';return'other'}
function devices(){const m=new Map();sensors.forEach(s=>{(m.get(s.dev)||m.set(s.dev,[]).get(s.dev)).push(s)});return[...m.values()].map(l=>({list:l,kind:kind(l),name:l[0].hw}))}
const find=(l,type,name)=>l.find(s=>new RegExp('^('+type+')$','i').test(s.type)&&new RegExp(name,'i').test(s.name));

// Keeps long readings inside their tiles: 3484.0 MB becomes 3.4 GB, 2563.0 MHz becomes 2563 MHz.
const short=v=>String(v).replace(/^([\d.,]+) MB$/,(m,n)=>num(n)>=1024?(num(n)/1024).toFixed(1)+' GB':Math.round(num(n))+' MB').replace(/^([\d.,]+) MHz$/,(m,n)=>Math.round(num(n))+' MHz');
function stat(label,s){return s?`<div class="stat" data-id="${esc(s.id)}"><small>${esc(label)}</small><b class="${level(s)}">${esc(short(s.value))}</b></div>`:''}
function ring(s){if(!s)return'';const valid=Number.isFinite(s.n),f=valid?Math.max(0,Math.min(1,s.n/100)):0,r=50,len=2*Math.PI*r*.75,c=/^\/(v?ram)/.test(s.dev)?level(s):'',col=c==='hot'?'var(--hot)':c==='warn'?'var(--warn)':'var(--pri)';
 return `<svg class="ring" data-id="${esc(s.id)}" viewBox="0 0 120 112"><g transform="rotate(135 60 60)" fill="none" stroke-width="11" stroke-linecap="round"><circle cx="60" cy="60" r="${r}" stroke="var(--line)" stroke-dasharray="${len} 999"/>${f>0?`<circle cx="60" cy="60" r="${r}" stroke="${col}" stroke-dasharray="${len*f} 999"/>`:''}</g><text x="60" y="66" text-anchor="middle" class="${c}">${valid?Math.round(s.n)+'%':'—'}</text><text class="u" x="60" y="84" text-anchor="middle">${valid?'in use':'Unavailable'}</text></svg>`}
const spark=s=>s?`<div class="spark" data-id="${esc(s.id)}"><canvas data-g="${esc(s.id)}"></canvas></div>`:'';
const head=(title,sub,temp)=>`<div class="ch"><div><b>${title}</b><small>${esc(sub)}</small></div>${temp?`<b class="${level(temp)}" data-id="${esc(temp.id)}">${esc(temp.value)}</b>`:''}</div>`;
function cpuCard(d){const l=d.list,tot=find(l,'load','total'),temp=find(l,'temperature','tctl|tdie|package')||find(l,'temperature','.');
 const cores=l.filter(s=>/^load$/i.test(s.type)&&/core/i.test(s.name)&&!/max|total/i.test(s.name));
 const clocks=l.filter(s=>/^clock$/i.test(s.type)&&/core/i.test(s.name)&&!/effective|average/i.test(s.name)&&s.n!==null).sort((a,b)=>b.n-a.n);
 return `<section class="card">${head('Processor',d.name,temp)}<div class="hero">${ring(tot)}${spark(tot)}</div><div class="stats">${stat('Power',find(l,'power','package'))}${stat('Top clock',clocks[0])}${stat('Voltage',find(l,'voltage','.'))}${stat('Busiest core',find(l,'load','core max'))}${stat('CCD temp',find(l,'temperature','ccd'))}${stat('Bus clock',find(l,'clock','bus'))}</div>`+
 (cores.length?`<button class="link" data-act="cores">${showCores?'Hide':'Show'} ${cores.length} core loads</button>`+(showCores?`<div class="cores">${cores.map(s=>`<div data-id="${esc(s.id)}"><small><span>${esc(s.name.replace('CPU ',''))}</span><span>${esc(s.value)}</span></small><div class="bar"><i style="width:${Math.min(100,s.n)}%"></i></div></div>`).join('')}</div>`:''):'')+'</section>'}
function gpuCard(d){const l=d.list,ld=find(l,'load','gpu core')||find(l,'load','d3d 3d'),temp=find(l,'temperature','gpu core');
 return `<section class="card">${head('Graphics',d.name,temp)}<div class="hero">${ring(ld)}${spark(ld)}</div><div class="stats">${stat('Memory used',find(l,'smalldata|data','gpu memory used')||find(l,'smalldata|data','dedicated memory used'))}${stat('Memory total',find(l,'smalldata|data','gpu memory total'))}${stat('Hot spot',find(l,'temperature','hot ?spot'))}${stat('Power',find(l,'power','.'))}${stat('Core clock',find(l,'clock','gpu core'))}${stat('Memory clock',find(l,'clock','gpu memory'))}${stat('Fan',find(l,'fan','.'))}${stat('Voltage',find(l,'voltage','.'))}${stat('Memory temp',find(l,'temperature','memory'))}</div></section>`}
function ramCard(d){const l=d.list,ld=find(l,'load','^memory$')||find(l,'load','virtual');return `<section class="card">${head(d.kind==='vram'?'Virtual memory':'Memory',d.name)}<div class="hero">${ring(ld)}${spark(ld)}</div><div class="stats">${l.filter(s=>/^data$/i.test(s.type)).map(s=>stat(s.name.replace('Memory ',''),s)).join('')}</div></section>`}
function diskCard(d){const l=d.list,u=find(l,'load','used space');return `<section class="card">${head('Drive',d.name,find(l,'temperature','.'))}${u?`<div data-id="${esc(u.id)}"><div class="bar"><i style="width:${Math.min(100,u.n)}%"></i></div><small style="color:var(--dim)">${esc(u.value)} used</small></div>`:''}<div class="stats">${stat('Read',find(l,'throughput','read'))}${stat('Write',find(l,'throughput','write'))}${stat('Activity',find(l,'load','total activity'))}${stat('Free space',find(l,'data','free space'))}${stat('Life left',find(l,'level','life|remaining'))}${stat('Data written',find(l,'data','data written'))}</div></section>`}
function netCard(d){const l=d.list,dn=find(l,'throughput','download'),up=find(l,'throughput','upload');return `<section class="card">${head('Network',d.name)}<div class="hero">${spark(dn)}${spark(up)}</div><div class="stats">${stat('Download',dn)}${stat('Upload',up)}${stat('Usage',find(l,'load','network'))}${stat('Downloaded',find(l,'data','downloaded'))}${stat('Uploaded',find(l,'data','uploaded'))}</div></section>`}
function otherCard(d){const l=d.list.filter(s=>/fan|temperature|control/i.test(s.type));if(!l.length)return'';return `<section class="card">${head('Board and cooling',d.name)}${l.map(row).join('')}</section>`}
const row=s=>`<div class="row" role="button" tabindex="0" data-id="${esc(s.id)}"><div class="n">${esc(s.name)}<small>min ${esc(s.min)} · max ${esc(s.max)}</small></div><div class="v ${level(s)}">${esc(s.value)}</div></div>`;

