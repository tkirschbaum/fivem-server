const pp=require('puppeteer-core'),fs=require('fs'),{spawn}=require('child_process');
const W='/root/w'.replace('/root',process.env.HOME);
(async()=>{
 const lua=spawn('lua5.4',['bridge.lua'],{cwd:W+'/test'});let buf='',q=[];lua.stderr.on('data',d=>console.log('LUA',''+d));
 lua.stdout.on('data',d=>{buf+=d;let i;while((i=buf.indexOf('\n'))>=0){const l=buf.slice(0,i);buf=buf.slice(i+1);if(l[0]=='@')q.shift()(JSON.parse(l.slice(1)));else console.log(l)}});
 const wait=()=>new Promise(r=>q.push(r));const ask=m=>{const p=wait();lua.stdin.write(JSON.stringify(m)+'\n');return p};
 const init=await wait();
 const b=await pp.launch({executablePath:'/usr/bin/google-chrome',args:['--no-sandbox','--disable-gpu'],headless:true});
 const p=await b.newPage();await p.setViewport({width:1920,height:1080});p.on('pageerror',e=>console.log('PAGEERR',e.message));p.on('console',m=>m.type()=='error'&&console.log('CON',m.text()));
 await p.setRequestInterception(true);let last;
 const types={html:'text/html',js:'text/javascript',css:'text/css',webp:'image/webp'};
 p.on('request',async r=>{const u=new URL(r.url());const h=u.hostname.replace('cfx-nui-','');
  if(r.method()=='OPTIONS')return r.respond({status:200,headers:{'access-control-allow-origin':'*','access-control-allow-headers':'*'}});
  if(r.method()=='POST'){const n=u.pathname.slice(1),d=JSON.parse(r.postData());let res={ok:true};
   if(n=='ready')res={ok:true,data:{items:init.items,maxWeight:70000,quickSlots:6}};
   if(n=='act'){const x=await ask({kind:'act',...d});res={ok:x.ok,error:x.error};last={d,x};setTimeout(()=>p.evaluate(s=>window.postMessage({action:'update',data:s}),x.state),5)}
   if(n=='close')p.evaluate(()=>window.postMessage({action:'close'}));
   return r.respond({status:200,contentType:'application/json',headers:{'access-control-allow-origin':'*'},body:JSON.stringify(res)})}
  const f=W+'/'+h+(u.pathname);if(!fs.existsSync(f))return r.respond({status:404});
  r.respond({status:200,contentType:types[f.split('.').pop()]||'text/plain',headers:{'access-control-allow-origin':'*'},body:fs.readFileSync(f)})});
 await p.goto('https://cfx-nui-rp_inventory/web/index.html');
 await p.addStyleTag({content:'body{height:100vh;background:linear-gradient(160deg,#7a8a93,#4b5a52 60%,#3b3f38)}'});
 const send=(a,d)=>p.evaluate((a,d)=>window.postMessage({action:a,data:d}),a,d);const S=ms=>new Promise(r=>setTimeout(r,ms));
 const shot=n=>p.screenshot({path:`/tmp/${n}.png`});
 const at=async(z,s)=>{const e=await p.$(`.slot[data-zone="${z}"][data-slot="${s}"]`);const x=await e.boundingBox();return[x.x+x.width/2,x.y+x.height/2]};
 const drag=async(a,c)=>{const[x,y]=await at(...a),[u,v]=await at(...c);await p.mouse.move(x,y);await p.mouse.down();await p.mouse.move(x+20,y+10,{steps:2});await p.mouse.move(u,v,{steps:4});await p.mouse.up();await S(500)};
 const where=async n=>p.evaluate(n=>[...document.querySelectorAll('.slot--filled')].filter(e=>e.title==n).map(e=>e.dataset.zone+e.dataset.slot).join(),n);
 const toast=()=>p.evaluate(()=>[...document.querySelectorAll('.toast')].map(t=>t.textContent).join('|'));
 const click=async t=>{const h=await p.evaluateHandle(t=>[...document.querySelectorAll('.ui-btn,.zone__tool')].find(b=>b.textContent.includes(t)),t);await h.click();await S(500)};
 await send('open',(await ask({kind:'open'})).state);await S(300);await shot('u1');
 const log=async(l,...a)=>console.log(l,...a);
 log('Pistole',await where('Pistole'));
 let w=await where('Pistole');await drag([w.slice(0,-1),w.slice(-1)],['quick',1]);log('quick',await where('Pistole'));
 await drag(['equip','hat'],['pockets',6]);log('Hut->Hose',await toast());
 w=(await where('Wasser')).split(',')[0];await drag(['bag',+w.slice(3)],['other',3]);log('Wasser am Boden',await where('Wasser'));
 await drag(['wallet',0],['pockets',6]);log('Bargeld',await where('Bargeld'));
 {const[x,y]=await at('wallet',0);await p.mouse.click(x,y);await S(200)}
 w=(await where('Bargeld')).split(',').find(x=>x.startsWith('pockets'));if(w){await drag(['pockets',+w.slice(7)],['wallet',2]);log('zurück',await where('Bargeld'))}
 {const[x,y]=await at('wallet',0);await p.mouse.click(x,y);await S(200)}await p.type('.details__amount .ui-input','120');await click('Herausnehmen');log('120 raus',await p.evaluate(()=>[...document.querySelectorAll('.slot__count--wide')].map(e=>e.textContent).join()));
 w=(await where('eCola')).split(',')[0];{const[x,y]=await at('bag',+w.slice(3));await p.mouse.click(x,y);await S(200)}await click('Teilen');log('eCola geteilt',await where('eCola'));
 await click('Inventar sortieren');log('sortiert',await where('eCola'));
 {const w=(await where('Pistole')).split(',').find(x=>x.startsWith('belt'));const[x,y]=await at('belt',+w.slice(4));await p.mouse.click(x,y,{count:2});await S(500)}log('Doppelklick Pistole',JSON.stringify(last.d),last.x.ok,last.x.error);
 await S(4200);await shot('u2');
 await send('document',{title:'Ausweis',name:'Max Muster',birthdate:'1990-01-02',gender:'male',number:'LS000001'});await S(100);await shot('u4');
 await drag(['equip','bag'],['other',9]);log('Rucksack ab',await where('Rucksack'));
 for(const i of [['dufflebag',1],['weapon_carbinerifle',1],['weapon_pumpshotgun',1],['ammo_rifle',90]]){const x=await ask({kind:'ex',args:['AddItem',1,...i]});if(!x.ok)log(i,x.error);await send('update',x.state)}
 await S(300);{const w=(await where('Karabiner')).split(',')[0];const[x,y]=await at('bag',+w.slice(3));await p.mouse.click(x,y);await S(200)}
 await shot('u3');
 log('offen',await p.evaluate(()=>[...document.querySelectorAll('.zone__head')].map(h=>h.textContent).join(' / ')));
 const free=()=>p.evaluate(()=>[...document.querySelectorAll('.slot[data-zone="bag"]:not(.slot--filled)')].map(e=>e.dataset.slot)[0]);
 w=(await where('Verbandskasten')).split(',')[0];log('Kasten vorher',w);await drag(['inner',+w.slice(5)],['bag',+(await free())]);log('Kasten nachher',await where('Verbandskasten'));
 w=(await where('Karabiner')).split(',')[0];await drag(['bag',+w.slice(3)],['inner',18]);log('Gewehr->Rucksack',await toast());
 await click('Alles herausnehmen');log('alles nehmen',JSON.stringify(last.d),last.x.ok,await p.evaluate(()=>document.querySelectorAll('.slot--filled[data-zone="inner"]').length));
 await click('Alles hineinlegen');log('zurück',last.x.ok,await p.evaluate(()=>document.querySelectorAll('.slot--filled[data-zone="bag"]').length));
 await p.evaluate(()=>{document.querySelector('.zones').scrollTop=9999}); {const w=(await where('Rucksack')).split(',').find(x=>x.startsWith('other'));const[x,y]=await at('other',+w.slice(5));await p.mouse.click(x,y);await S(200)}await S(300);await shot('u8');await click('Mit deiner tauschen');log('getauscht',await where('Rucksack'),await where('Dufflebag'));
 await p.keyboard.press('Escape');await S(200);log('zu',await p.evaluate(()=>document.getElementById('window').hidden));
 await send('hint',{key:'Tab'});await shot('u5');await send('hint',false);await send('progress',{item:'water',time:3000});await send('notice',{code:'received',item:'water',count:2});await S(1500);await shot('u6');
 for(const[wi,he]of[[1280,1024],[3440,1440]]){await p.setViewport({width:wi,height:he});await send('open',(await ask({kind:'open'})).state);await S(200);log(wi,await p.evaluate(()=>{const r=document.getElementById('window').getBoundingClientRect(),z=document.querySelector('.zones');return[r.left,r.top,r.right,r.bottom,z.scrollHeight,z.clientHeight].map(Math.round).join()}));await shot('v'+wi)}
 await b.close();lua.kill();
})().catch(e=>{console.log(e);process.exit(1)});
