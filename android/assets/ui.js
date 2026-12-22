'use strict'
document.documentElement.classList.toggle('light',!Mobile.dark())
const $=x=>document.querySelector(x),root=$('main'),ls=localStorage,dialogs=$('dialog')
let lang=ls.lang||'uz',seq=0,epoch=0,actions={},calls={},route,stack=[],timer,current,sub=0
const t=(uz,en,ru)=>lang=='ru'?ru:lang=='en'?en:uz,esc=x=>String(x??'').replace(/[&<>"']/g,x=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[x])),get=(k,d=[])=>JSON.parse(ls.getItem(k)||JSON.stringify(d)),set=(k,x)=>ls.setItem(k,JSON.stringify(x))
function api(path,obj={}){
 return new Promise((resolve,reject)=>{const id=++seq;calls[id]={resolve,reject};Mobile.send(id,path,JSON.stringify(obj))})
}
function receive(id,msg){let {resolve,reject}=calls[id];delete calls[id];if(!msg)return reject(new Error());try{resolve(JSON.parse(msg))}catch{reject(new Error())}}
const fail=()=>t('Yuklanmadi. Internet yoki kirish ma’lumotlarini tekshiring.','Could not load. Check connection or sign-in.','Не удалось загрузить. Проверьте сеть или данные входа.')
function toast(s){clearTimeout(timer);$('#toast').hidden=false;$('#toast').textContent=s;timer=setTimeout(()=>$('#toast').hidden=true,3700)}
function action(f){let i=++seq;actions[i]=f;return ' data-id="'+i+'" '}
const btn=(s,f,c='')=>'<button class="'+c+'"'+action(f)+'>'+s+'</button>',row=(s,c='')=>'<div class="row '+c+'">'+s+'</div>',chips=s=>row(s,'scroll'),box=s=>'<div class="box">'+s+'</div>',h=s=>'<h2>'+s+'</h2>',img=(u,c='')=>'<img class="'+c+'" loading="lazy" alt="" src="'+esc(/^https?:\/\//i.test(u)?u.replace(/^http:/,'https:'):'data:,')+'">',loading='<div id="pending"></div>'
function select(a,v,f){return '<select '+action(f)+'>'+a.map(([k,s])=>'<option value="'+esc(k)+'" '+(k==v?'selected':'')+'>'+esc(s)+'</option>').join('')+'</select>'}
function pick(a,v,f){return select(a.map((s,i)=>[i,s]),v,x=>f(+x))}
async function dispatch(e){let el=e.target.closest('[data-id]');if(!el||el.tagName=='FORM'||el.matches('select')!=(e.type=='change'))return;try{await actions[el.dataset.id]?.(el.value)}catch{toast(fail())}}
document.onclick=dispatch;document.onchange=dispatch
function form(value,placeholder,f){return '<form class="row" '+action(f)+'><input maxlength="100" required value="'+esc(value)+'" placeholder="'+esc(placeholder)+'"><button class="primary">⌕</button></form>'}
document.onsubmit=e=>{e.preventDefault();let a=e.target;actions[a.dataset.id](a.querySelector('input').value.trim())}
const titles=()=>[t('Bosh sahifa','Home','Главная'),t('Obzor','Explore','Обзор'),t('Jadval','Schedule','График'),t('To‘plamlar','Collections','Коллекции'),t('Profil','Profile','Профиль')]
function shell(){
 let icons=['M3 10L12 3L21 10V21H15V14H9V21H3Z','M12 2A10 10 0 1 0 12 22A10 10 0 1 0 12 2M16 8L14 14L8 16L10 10Z','M3 5H21V21H3ZM3 10H21M8 3V7M16 3V7','M5 3H19V21L12 16L5 21Z','M12 3A4 4 0 1 0 12 11A4 4 0 1 0 12 3M4 21Q4 14 12 14T20 21']
 $('nav').innerHTML=titles().map((s,i)=>btn('<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round"><path d="'+icons[i]+'"/></svg>'+s,()=>tab(i),route.tab===i?'cur':'')).join('')
 $('#logo').onclick=()=>stack.length?back():tab(0)
 $('#logo').innerHTML=stack.length?'‹ '+t('Orqaga','Back','Назад'):'<b>▶</b> Animelab'
 $('#tools').innerHTML=btn('↓',()=>go(downloads))+btn('⚙',()=>go(settings))+select([['uz','UZ'],['ru','RU'],['en','EN']],lang,v=>{Mobile.language(v);lang=ls.lang=v;render()})
}
function tab(i){stack=[];route={f:[home,overview,schedule,collections,profile][i],a:[],tab:i};render()}
function go(f,...a){stack.push({...route,y:scrollY});route={f,a,tab:route.tab};render()}
function replace(f,...a){route={f,a,tab:route.tab};render()}
function back(){if(dialogs.open)return dialogs.close();if(stack.length){route=stack.pop();render(route.y)}else if(route.tab)tab(0);else Mobile.finishApp()}
async function render(y=0){
 const n=++epoch;sub++;actions={};shell();window.scrollTo(0,0);root.innerHTML=loading
 try{let html=await route.f(...route.a);if(n!==epoch)return;root.innerHTML=html;if(route.f===home||route.f===overview)initRails();if(route.f===schedule)loadSchedule(n);if($('#syncState'))$('#syncState').innerHTML=syncLabel();window.scrollTo(0,y);if(route.f===detail){loadParts(current);mountChat(current)}if($("#atRows"))resolveChart(n);if(route.f===downloads)checkStatus(n)}
 catch{if(n===epoch)root.innerHTML=box(fail())+btn(t('Qayta urinish','Retry','Повторить'),()=>render())}
}
const title=x=>x.title_ru||x.title_original||x.title||'',ep=x=>x.last_view_episode?.position,info=x=>[x.year,x.grade?'★ '+Number(x.grade).toFixed(2):'',x.episodes_total?x.episodes_total+' '+t('qism','ep.','эп.'):''].filter(Boolean).join(' · ')
function poster(x,tag=''){
 const rating=Number(x.grade)
 const badge=rating>0&&rating<=5?'<i class="rating"><em>★</em> '+rating.toFixed(2)+'</i>':''
 return '<div class="poster">'+img(x.image)+badge+tag+'</div>'
}
function grid(a,rank=false){return a?.length?'<div class="grid">'+a.map((r,i)=>{let x=r.release||r;return btn(poster(x,rank||ep(x)?'<b class="tag">'+(rank?'#'+(i+1):'▶ '+Number(ep(x)))+'</b>':'')+'<span>'+esc(title(x))+'</span><small>'+esc(x.year)+'</small>',()=>go(detail,+x.id),'card')}).join('')+'</div>':box(t('Hozircha bo‘sh','No results','Пока пусто'))}
function pages(p,f,more){return row((p?btn('←',()=>f(p-1)):'')+(more?btn(t('Keyingi','Next','Далее')+' →',()=>f(p+1)) :''))}
const feedNames=()=>[t('Oxirgi qo‘shilganlar','Recently added','Последние добавленные'),t('Dunhua','Donghua','Дунхуа'),t('Hozir tomosha qilishyapti','Watching now','Сейчас смотрят'),'Anime',t('Mashhur','Popular','Популярное')]
async function feed(i,p){
 const res=i===2?await api('discover/watching/'+p):await api('filter/'+p,i===1?{sort:0,country:'Китай'}:i===3?{sort:0,country:'Япония'}:i===4?{sort:3}:{sort:0})
 if(!Array.isArray(res.content))throw Error()
 return res.content
}
function releaseRows(a){
 if(!a.length)return grid(a)
 return a.map(x=>{
  const meta=[x.status?.id===3?t('Anons','Upcoming','Анонс'):'',info({...x,grade:0})].filter(Boolean).join(' · ')
  return btn(poster(x)+'<div><b>'+esc(title(x))+'</b><small>'+esc(meta)+'</small><p>'+esc(x.description)+'</p></div>',()=>go(detail,+x.id),'releaseRow')
 }).join('')
}
async function allFeed(i,p=0){
 const a=await feed(i,p)
 return h(feedNames()[i])+(i===2||i===4?grid(a):releaseRows(a))+pages(p,n=>replace(allFeed,i,n),a.length>=25)
}
function homeCarousel(a,i){
 const head='<div class="shelfHead">'+h(feedNames()[i])+btn(t('Barchasi','All','Все')+' ›',()=>go(allFeed,i))+'</div>'
 if(!a)return head+btn(t('Qayta urinish','Retry','Повторить'),()=>render(scrollY))
 if(!a.length)return head+grid(a)
 const size=innerWidth>=600?12:6
 const slides=Array.from({length:Math.ceil(Math.min(24,a.length)/size)},(_,j)=>grid(a.slice(j*size,(j+1)*size)))
 const dots=slides.map((_,j)=>'<button aria-label="'+(j+1)+'" '+action(()=>{
  const rail=$('#rail'+i)
  rail.scrollTo({left:rail.children[j].offsetLeft,behavior:'smooth'})
 })+'></button>').join('')
 return head+'<div class="rail" id="rail'+i+'">'+slides.join('')+'</div>'+(slides.length>1?'<div class="dots">'+dots+'</div>':'')
}
function initRails(){
 const saved=route.slides??={}
 document.querySelectorAll('.rail').forEach(el=>{
  const dots=el.nextElementSibling
  if(el.children.length<2)return
  function update(){
   if(!el.isConnected||!el.children[1].offsetLeft)return
   const j=Math.round(el.scrollLeft/el.children[1].offsetLeft)
   saved[el.id]=j
   if(dots?.matches('.dots'))Array.from(dots.children).forEach((b,k)=>b.setAttribute('aria-current',k===j))
  }
  el.scrollLeft=el.children[saved[el.id]||0]?.offsetLeft||0
  el.onscroll=update
  update()
 })
}
const categories=()=>[t('Ongoing','Airing','Онгоинги'),t('Mavsumlar','Seasons','Сезоны'),'Anime Trending',t('Filmlar','Films','Фильмы'),t('Anonslar','Upcoming','Анонсы'),t('Yakunlangan','Finished','Вышедшие')]
function homeMenu(active){
 const items=[t('Meniki','My tab','Моя вкладка'),'Anime',feedNames()[1],t('Yangi','Latest','Последнее')]
 return '<div class="homeTabs">'+items.map((s,i)=>btn(s,()=>replace(home,'',0,i),i===active?'on':'')).join('')+'</div>'+
 chips(btn('☷  '+t('Filtr','Filter','Фильтр'),()=>go(filterPage))+categories().map((s,i)=>btn(s,()=>go(explore,i,0,0,i===1?1:3))).join(''))
}
async function home(q='',p=0,active=3){
 const search=form(q,t('Anime qidirish','Search anime','Поиск аниме'),v=>go(home,v))
 if(q){
  const a=(await api('search/releases/'+p,{query:q,searchBy:0})).content||[]
  return search+h(esc(q))+grid(a)+pages(p,n=>replace(home,q,n),a.length>=25)
 }
 const top=homeMenu(active)+search
 if(active===0){
  const id=Mobile.user()
  const recent=id?await api('history/0').then(r=>normalizeVisits(r.content)).catch(()=>null):null
  return top+h(t('Tarix','History','История'))+grid((recent||get(recentKey())).slice(0,12))+h(t('Tanlanganlar','Favorites','Избранное'))+grid(get('saved'))
 }
 if(active===1||active===2){
  const a=await feed(active===1?3:1,p)
  return top+releaseRows(a)+pages(p,n=>replace(home,'',n,active),a.length>=25)
 }
 const indices=[0,1]
 const lists=await Promise.all(indices.map(i=>feed(i,0).catch(()=>null)))
 return top+lists.map((a,k)=>homeCarousel(a,indices[k])).join('')
}
function shortcuts(){
 const items=[
  [t('Mashhur','Popular','Популярное'),'M12 22C2 21 3 10 9 7L9 12Q15 8 12 2C23 9 23 21 12 22Z',()=>go(allFeed,4)],
  [titles()[2],'M4 5H20V21H4ZM4 10H20M8 3V7M16 3V7M8 14H16M8 17H12',()=>go(schedule)],
  [titles()[3],'M3 5H21V10H3ZM3 14H21V19H3Z',()=>go(collections)],
  [t('Filtr','Filter','Фильтр'),'M3 6H21M3 12H21M3 18H21M8 3V9M16 9V15M10 15V21',()=>go(filterPage)],
  [t('Tasodifiy','Random','Рандом'),'M3 6H6L18 18H21M17 14L21 18L17 22M3 18H6L18 6H21M17 2L21 6L17 10',async()=>{
    const n=epoch,a=await feed(0,Math.floor(Math.random()*25))
    if(n===epoch&&a.length)go(detail,a[Math.floor(Math.random()*a.length)].id)
  }]
 ]
 return '<div class="shortcuts">'+items.map(([s,path,f])=>btn('<svg viewBox="0 0 24 24"><path d="'+path+'"/></svg>'+s,f)).join('')+'</div>'
}
async function overview(){
 const [banners,watching]=await Promise.all([
  api('discover/interesting').then(r=>r.content.filter(b=>+b.type===1&&+b.action>0&&b.image)).catch(()=>[]),
  feed(2,0).catch(()=>null)
 ])
 const slides=banners.map(b=>btn(img(b.image)+'<strong>'+esc(b.title)+'</strong><span>'+esc(b.description)+'</span>',()=>go(detail,+b.action),'feature')).join('')
 return (slides?'<div class="rail features" id="features">'+slides+'</div>':'')+shortcuts()+homeCarousel(watching,2)
}
const seasons=()=>[t('Mavsum','Season','Сезон'),t('Qish','Winter','Зима'),t('Bahor','Spring','Весна'),t('Yoz','Summer','Лето'),t('Kuz','Fall','Осень')]
async function explore(c=0,y=0,s=0,order=3,mode="season",date=""){
 let d=new Date(),yr=d.getFullYear(),cats=categories()
 if(c===2){y=y||yr;s=s||Math.floor(d.getMonth()/3)+1}
 let reload=(v=c,a=y,b=s,z=order)=>replace(explore,v,a,b,z)
 let top=h('Top 20')+row(cats.map((v,i)=>btn(v,()=>reload(i,0,0,i===0?3:1),i===c?'on':'')).join(''),'wrap')
 if(c===2)return chartView(top,y,s,mode,date,yr)
 top+=row(select([[0,t('Yil','Year','Год')],...Array.from({length:yr-1958},(_,i)=>[yr+1-i,yr+1-i])],y,v=>reload(c,+v))+pick(seasons(),s,v=>reload(c,y,v))+(c===2?'':select([[1,t('Reyting','Rating','Рейтинг')],[3,t('Mashhur','Popular','Популярные')],[0,t('Yangi','New','Новые')]],order,v=>reload(c,y,s,+v))),'wrap')
 try{
 let body={sort:order};if(y)body.start_year=body.end_year=y;if(s)body.season=s;if(c===3)body.category_id=2;if([0,4,5].includes(c))body.status_id=c===0?2:c===4?3:1
 let a=(await api('filter/0',body)).content.filter(x=>(!s||x.season==s)&&(!y||String(x.year).includes(y))&&(!body.status_id||x.status?.id==body.status_id))
 return top+grid(a.slice(0,20),true)
 }catch{return top+box(fail())}
}
const voiceIndex={"Дубляжная": 300, "AnimeVost": 9, "AniLibria": 2, "Dream Cast": 151, "AniDUB": 1, "JAM CLUB": 22, "FumoDub": 93, "AniMaunt": 13, "Кладбище топовых релизов": 244, "AniJoy": 240, "AniPlague": 72, "hon-kon studio": 421, "2x2": 23, "AniRise": 21, "OPRUS": 352, "Animy": 48, "MDA": 387, "ПВА ШОУ": 55, "Red Head Sound": 392, "LightFamily": 140, "Творческая студия МИР": 261, "Оканэ": 269, "VoiceLand": 329, "Anything Group": 107, "Silver AniAge": 320, "Studio Band": 29, "AniStar": 10, "SHIZA Project": 17, "OnWave": 161, "AniBaza": 270, "AniDUB Online": 243, "GrandStudio": 199, "Ушастая озвучка": 70, "DOBROVOICE": 294, "Amazing Dubbing": 33, "FreedubStudio": 183, "AniLot": 305, "AniMedia": 12, "Sergei Vasya": 63, "Jisedai": 30, "Omori": 65, "AniStar Многоголосый": 11, "AniBoom": 237, "Реанимедиа": 8, "Trina_D & Rizz_Fisher": 149, "AniLiberty": 365, "NekoVoice": 164, "Flarrow Films": 91, "Проф. CR": 68, "LE-Production": 106, "Вистерия": 257, "AniLeague": 369, "AniRimplee": 407}
function dubArchive(){
 return row(btn('Дубляжная ↗',()=>Mobile.browse('https://t.me/dublyajnaya'))+btn('MKV ↗',()=>Mobile.browse('https://t.me/+-k3685YNNy40ODUy'))+btn('+ '+t('HD fayl','HD file','HD файл'),()=>Mobile.importHD()),'wrap')
}
const studios=['A-1 Pictures','Bones','CloverWorks','David Production','Doga Kobo','J.C.Staff','Kyoto Animation','Madhouse','MAPPA','OLM','P.A. Works','Production I.G','Shaft','Studio Bind','Studio Ghibli','Studio Pierrot','Sunrise','Toei Animation','Trigger','Ufotable','White Fox','Wit Studio']
async function filterPage(f={},p=0){
 const any=t('Barchasi','All','Все'),yr=new Date().getFullYear()
 const studio=esc(f.studio||'')
 const field=(label,key,values)=>'<label>'+label+'<select id="fl-'+key+'">'+[[0,any],...values].map(([k,v])=>'<option value="'+k+'" '+(k===f[key]?'selected':'')+'>'+esc(v)+'</option>').join('')+'</select></label>'
 const voices={...voiceIndex,...get('extraVoices',{})}
 const filters=field(t('Yil','Year','Год'),'start_year',Array.from({length:yr-1958},(_,i)=>[yr+1-i,yr+1-i]))+
 field(t('Format','Format','Формат'),'category_id',[[1,t('Serial','Series','Сериал')],[2,t('Film','Movie','Фильм')]])+
 field(t('Mavsum','Season','Сезон'),'season',seasons().slice(1).map((v,i)=>[i+1,v]))+
 field(t('Holat','Status','Статус'),'status_id',[[2,'Ongoing'],[1,t('Yakunlangan','Finished','Вышел')],[3,t('Anons','Upcoming','Анонс')]])+
 '<label class="full">'+t('Anime studiyasi','Animation studio','Студия анимации')+'<input id="fl-studio" list="studioNames" maxlength="100" placeholder="Studio Bind, MAPPA…" value="'+studio+'"><datalist id="studioNames">'+[...new Set([...studios,...get('extraStudios')])].sort().map(x=>'<option value="'+esc(x)+'"></option>').join('')+'</datalist></label>'+
 field(t('Tarjima studiyasi','Dub studio','Студия озвучки'),'dub',Object.entries(voices).map(([name,id])=>[+id,name]).filter(([id])=>id>0).sort((a,b)=>a[0]===300?-1:b[0]===300?1:a[1].localeCompare(b[1])))+
 field(t('Saralash','Sort','Сортировка'),'sort',[[3,t('Mashhur','Popular','Популярные')],[1,t('Reyting','Rating','Рейтинг')]]).replace('>'+any+'</option>','>'+t('Yangi','Newest','Новые')+'</option>')
 function apply(){
  const state={studio:$('#fl-studio').value.trim()}
  for(const k of ['start_year','season','category_id','status_id','dub','sort'])state[k]=+$('#fl-'+k).value
  replace(filterPage,state,0)
 }
 const top=h(t('Filtr','Filter','Фильтр'))+'<div class="filters">'+filters+'</div>'+row(btn(t('Ko‘rsatish','Apply','Показать'),apply,'primary')+btn(t('Tozalash','Reset','Сбросить'),()=>replace(filterPage)))
 const body={sort:f.sort||0}
 for(const k of ['studio','start_year','season','category_id','status_id'])if(f[k])body[k]=f[k]
 if(f.start_year)body.end_year=f.start_year
 if(f.dub)body.types=[f.dub]
 try{
  const data=await api('filter/'+p,body)
  const rows=data.content||[]
  set('extraStudios',[...new Set([...rows.map(x=>x.studio).filter(Boolean),...get('extraStudios')])].slice(0,500))
  return top+grid(rows)+pages(p,n=>replace(filterPage,f,n),rows.length>=25)
 }catch{return top+box(fail())}
}
const videoFile=f=>/\.(mp4|webm|mkv|avi|m4v|mov|ts)$/i.test(f)
function offlineShelf(files){
 const rows=files.filter(videoFile).sort((a,b)=>a.localeCompare(b,undefined,{numeric:true}))
 const groups=new Map()
 for(const f of rows){
  const dir=f.slice(0,f.lastIndexOf('/')+1)
  if(!groups.has(dir))groups.set(dir,[])
  groups.get(dir).push(f)
 }
 const label=t('Oflayn ko‘rish','Offline','Офлайн')
 const head='<div class="shelfHead">'+h(label+' · '+rows.length)+btn('↓ '+t('Yuklamalar','Downloads','Загрузки'),()=>go(downloads))+'</div>'
 return head+row(btn(t('+ HD faylni import qilish','+ Import HD file','+ Импорт HD'),()=>Mobile.importHD()))+(rows.length?[...groups].map(([dir,items])=>'<details class="downloadGroup" '+(groups.size===1?'open':'')+'><summary>'+esc(dir.slice(0,-1)||t('Videolar','Videos','Видео'))+' · '+items.length+'</summary>'+items.map(file=>{
  const name=file.slice(dir.length).replace(/^(\d+)\.\w+$/,(_,n)=>t(n+'-qism','Episode '+n,n+' серия'))
  return btn('▶  '+esc(name),()=>api('offline',{file}),'entry')
 }).join('')+'</details>').join(''):'<small>'+t('Yuklangan qismlar shu yerda chiqadi','Downloaded episodes appear here','Здесь появятся скачанные серии')+'</small>')
}
function schedule(day=(new Date().getDay()+6)%7){
 const label=t('Oxirgi ko‘rganlarim','Recently watched','Недавно просмотрено')
 const days=t('Du Se Ch Pa Ju Sh Ya','Mo Tu We Th Fr Sa Su','Пн Вт Ср Чт Пт Сб Вс').split(' ')
 return h(label)+'<section id="recentRail" class="recentRail"></section><section id="offlineShelf"></section>'+h(titles()[2])+
  chips(days.map((x,i)=>btn(x,()=>replace(schedule,i),day===i?'on':'')).join(''))+
  '<section id="dayList" data-day="'+day+'">'+loading+'</section>'
}
function loadSchedule(n){
 const loadFiles=()=>api('files').then(files=>{
  if(epoch!==n)return
  $('#offlineShelf').innerHTML=offlineShelf(files)
  if(Mobile.downloading())setTimeout(()=>{if(epoch===n)loadFiles()},8000)
 }).catch(()=>{if(epoch===n)$('#offlineShelf').innerHTML=box(fail())})
 loadFiles()
 const rail=$('#recentRail'),dayList=$('#dayList'),page=route
 const local=get(recentKey())
 const show=rows=>{
  if(epoch!==n)return
  const entries=rows.slice(0,20).map(r=>{
   const x=r.release||r
   return {...x,last_view_episode:x.last_view_episode||r.last_view_episode||local.find(z=>z.id===x.id)?.last_view_episode}
  })
  rail.innerHTML=grid(entries)
  rail.scrollLeft=page.recentOffset||0
  rail.onscroll=()=>{if(rail.isConnected)page.recentOffset=rail.scrollLeft}
 }
 if(Mobile.user()){
  if(local.length)show(local)
  else rail.innerHTML='<small>…</small>'
  api('history/0').then(r=>show(r.content?.length?normalizeVisits(r.content):local)).catch(()=>show(local))
 }else show(local)
 api('schedule').then(a=>{
  if(epoch===n)dayList.innerHTML=grid(a['monday tuesday wednesday thursday friday saturday sunday'.split(' ')[dayList.dataset.day]])
 }).catch(()=>{if(epoch===n)dayList.innerHTML=box(fail())+btn('↻',()=>render())})
}
function gallery(a,i){dialogs.innerHTML=img(a[i])+row(btn('←',()=>gallery(a,(i+a.length-1)%a.length))+(i+1)+' / '+a.length+btn('→',()=>gallery(a,(i+1)%a.length))+btn('×',()=>dialogs.close()));if(!dialogs.open)dialogs.showModal()}
const lists=()=>[t('Ko‘ryapman','Watching','Смотрю'),t('Rejada','Planned','В планах'),t('Ko‘rdim','Completed','Просмотрено'),t('Keyinroq','On hold','Отложено'),t('Tashladim','Dropped','Брошено')]
function rating(x){
 let parts=h(t('Baholar','Ratings','Оценки'))+'<h1>★ '+Number(x.grade||0).toFixed(2)+' <small> / '+Number(x.vote_count||0)+'</small></h1>'
 for(let i=5;i>=1;i--){let n=+x['vote_'+i+'_count']||0;parts+='<div class="bars">'+i+'<div><i style="width:'+100*n/Math.max(1,x.vote_count)+'%"></i></div><span>'+n+'</span></div>'}
 if(Mobile.user())parts+=row([1,2,3,4,5].map(i=>btn(i<=x.your_vote?'★':'☆',async()=>{if(confirm(i+' ★ · '+title(x)+'?')){await api('release/vote/add/'+x.id+'/'+i);render(scrollY)}})).join(''))
 return box(parts)
}
async function detail(id){
 let x=(await api('release/'+id+'?extended_mode=true')).release,related=x.related_releases||[],pics=x.screenshot_images||[]
 if(x.related?.id)try{let r=[],p=0,b;do{b=await api('related/'+x.related.id+'/'+p++);r.push(...b.content)}while(b.content.length&&p<b.total_page_count&&p<50);if(r.length)related=r}catch{}
 if(route.f!==detail||route.a[0]!==id)return ''
 current=x
 let favorite=get('saved').some(y=>y.id===id)
 let html=row(img(x.image,'cover')+'<div><h1>'+esc(title(x))+'</h1><small>'+esc(x.title_original)+'</small><p>'+esc(info(x))+'</p><strong>'+esc(x.genres)+'</strong></div>')+
 row(btn('▶ '+t('Qismlar','Episodes','Серии'),()=>$('#parts').scrollIntoView({behavior:'smooth'}),'primary')+btn((favorite?'♥':'♡')+' '+t('Saqlash','Save','Сохранить'),()=>{let a=get('saved').filter(y=>y.id!=id);if(!favorite)a.unshift({id,image:x.image,title_ru:title(x),year:x.year});set('saved',a);render(scrollY)})+btn('＋',()=>addBox(x)))+
 btn('💬 '+t('Izohlar','Comments','Комментарии'),()=>$('#chat').scrollIntoView({block:'start'})) +
 (Mobile.user()?chips(lists().map((n,i)=>btn(n,async()=>{if(confirm(n+' · '+title(x)+'?')){await api('profile/list/add/'+(i+1)+'/'+id);render(scrollY)}},x.profile_list_status==i+1?'on':'')).join('')):'')+
 '<details><summary>'+t('Tafsilotlar','Description','Описание')+'</summary><p>'+esc((x.description||'').replace(/<[^>]*>/g,' '))+'</p></details>'+
 '<section id="parts" style="scroll-margin-top:68px">'+h(t('Variantlar','Variants','Варианты'))+row(['Anixart','Jam Club','AniDUB',t('Saqlangan +','Saved +','Сохранённые +'),'↓ Torrent'].map((l,i)=>btn(l,()=>variants(x,i),i?'':'on')).join(''),'wrap')+'<div id="variants">'+loading+'</div></section>'
 if(pics.length)html+=h(t('Kadrlar','Screenshots','Кадры')+' · '+pics.length)+row(pics.map((u,i)=>btn(img(u),()=>gallery(pics,i))).join(''),'pics scroll')
 if(x.video_banners?.length)html+=btn('▷ '+t('Treylerlar','Trailers','Трейлеры'),async()=>{let b=(await api('video/release/'+id)).blocks;if($('#clips'))$('#clips').innerHTML=b.flatMap(m=>m.videos).map(v=>btn(esc(v.title),()=>Mobile.browse(v.url),'entry')).join('')})+'<div id="clips"></div>'
 if(related.length)html+=h(t('Franshiza','Franchise','Франшиза')+' · '+related.length)+related.map(y=>btn(img(y.image)+'<span>'+esc(title(y))+'<br><small>'+esc(y.year)+'</small></span>'+(y.id==x.id?'●':'›'),()=>{if(y.id!=id)go(detail,y.id)},'entry')).join('')
 return html+rating(x)+'<section id="chat"></section>'+(x.related?.id&&x.recommended_releases?.length?h(t('O‘xshash','Similar','Похожие'))+grid(x.recommended_releases):'')
}
const loadParts=x=>variants(x,0)
function watch(url,embed=false,rid=0,src=0,pos=0,hd=null){if(!/^https:\/\//.test(url))return toast(fail());Mobile.play(url,!!embed,ls.ads!=='off',+(ls.skip||85),rid,src,pos,JSON.stringify(hd))}
const recentKey=()=>Mobile.user()?'recent.'+Mobile.user():'recent'
const syncKey=id=>'anixart.queue.'+id
let syncing=false
function syncLabel(){
 const owner=Mobile.user(),pending=get(syncKey(owner)).length,last=get('confirmed.'+owner,null)
 if(pending)return t('Yuborish navbatida','Pending sync','Ожидают отправки')+' · '+pending
 if(!last)return ''
 return '✓ Anixart · '+esc(last.name)+' · '+last.pos+' '+t('qism','ep.','сер.')
}
function normalizeVisits(rows){
 return rows.map(r=>{
  const x=r.release||r
  return {...x,last_view_episode:x.last_view_episode||r.last_view_episode||r.episode||(r.position?r:null)}
 })
}
async function syncHistory(){
 const owner=Mobile.user()
 if(!owner||syncing||!get(syncKey(owner)).length)return
 syncing=true
 const key=syncKey(owner)
 try{
  const blocked=new Set()
  for(const entry of get(key)){
   if(Mobile.user()!==owner)break
   const {id,src,pos}=entry
   if(blocked.has(id))continue
   try{
    const result=await api('recordVisit',{owner,id,src,pos,checkFirst:!!entry.attempted})
    if(Mobile.user()!==owner)break
    if(!result.confirmed)throw Error()
    set(key,get(key).filter(r=>r.key!==entry.key))
    set('confirmed.'+owner,entry)
   }catch{
    const items=get(key),failed=items.find(r=>r.key===entry.key)
    if(failed){failed.attempted=true;set(key,items)}
    blocked.add(id)
    if(!navigator.onLine||blocked.size>=3)break
   }
  }
 }finally{
  syncing=false
  if($('#syncState'))$('#syncState').innerHTML=syncLabel()
  const rest=get(key)
  if(Mobile.user()!==owner||(rest.length&&rest.every(e=>!e.attempted)))syncHistory()
 }
}
function remember(id,src,pos,meta){
 if(![id,src,pos].every(v=>Number.isSafeInteger(v)&&v>0))return
 const owner=Mobile.user(),x=meta||(current?.id===id?current:null)
 const local={id,grade:x?.grade,title_ru:x?title(x):'#'+id,year:x?.year,image:x?.image,last_view_episode:{position:pos,source:{id:src}}}
 set(recentKey(),[local,...get(recentKey()).filter(y=>y.id!==id)].slice(0,300))
 if(current?.id===id)current.last_view_episode=local.last_view_episode
 if(!owner)return
 const key=syncKey(owner),queue=get(key),tail=queue[queue.length-1]
 if(!tail||tail.id!==id||tail.src!==src||tail.pos!==pos){
  queue.push({id,src,pos,name:local.title_ru,key:Date.now()+'-'+(++seq)})
  set(key,queue)
 }
 syncHistory()
}
window.addEventListener('online',syncHistory)
setInterval(syncHistory,60000)
function torrentPanel(el,q='',original='',voice='',year=''){
 let generation=0
 const stem=v=>v.replace(/[:：].*$/,'').replace(/\s+(?:[IVX]+|(?:S|Season )?\d+)$/i,'').trim()
 const search=async(query,auto=false)=>{
  const id=++generation
  const aliases=[...new Set([original,q].filter(Boolean))]
  el.innerHTML=dubArchive()+form(query,t('Torrent qidirish','Search torrents','Поиск торрентов'),v=>search(v))+
   (aliases.length?chips(aliases.map(a=>btn(esc(a),()=>search(a))).join('')):'')+
   '<p class="dub"><b>RU · ТО Дубляжная</b> <small>HD 720p+</small></p>'+
   (query?'<small>'+t('P2P tarmog‘ida IP manzilingiz ko‘rinadi va fayl bo‘laklari ulashiladi. Ruxsatli fayllarni yuklang. Ilovani ochiq qoldiring.','Peers see your IP and receive pieces. Use authorized files. Keep the app open.','Участники видят IP и получают части файла. Скачивайте разрешённые файлы. Не закрывайте приложение.')+'</small><div class="torrentResults"></div>':'')
  if(!query)return
  const output=el.querySelector('.torrentResults'),results=[],errors=[]
  const ru=auto?stem(query)||query:query,en=auto&&original?stem(original)||original:query
  let count=0
  function draw(){
   if(!el.isConnected||id!==generation)return
   results.sort((a,b)=>b.height-a.height||b.seeds-a.seeds)
   output.innerHTML=(count<3?'<p>…</p>':'')+errors.map(x=>'<p>'+x+' · '+t('Ulanmadi','Unavailable','Нет соединения')+'</p>').join('')+
    (count===3&&!results.length?box(t('«Дубляжная» HD relizi topilmadi.','No HD release from Дубляжная.','Нет HD-раздач с озвучкой Дубляжная.')):'')+
    results.map(r=>box('<strong>Дубляжная · '+r.height+'p</strong><br><small>'+esc(r.host)+' · '+esc(r.size)+' · ↑ '+r.seeds+'</small><p>'+esc(r.title)+'</p>'+
     row(btn('↓ '+t('Yuklash','Download','Скачать'),()=>Mobile.downloadMagnet(r.magnet,r.title,false),'primary')+
     btn(t('Qismlarni tanlash','Select files','Выбрать файлы'),()=>Mobile.downloadMagnet(r.magnet,r.title,true)),'wrap'))).join('')
  }
  draw()
  for(const provider of ['RuTor','Nyaa','NNM-Club']){
   const nyaa=provider==='Nyaa',nnm=provider==='NNM-Club'
   api('torrentSearch',{query:nnm&&auto&&original?original.split(':')[0]:nyaa?en:ru,nyaa,nnm,year:auto?String(year):''}).then(data=>{
    for(const r of data.items){
     const releaseYear=r.title.match(/\(((?:19|20)\d\d)\)/)?.[1]
     if(auto&&year&&releaseYear&&String(year)!==releaseYear)continue
     if(!results.some(x=>x.magnet.split('&')[0]===r.magnet.split('&')[0]))results.push({...r,host:data.host})
    }
   }).catch(()=>errors.push(provider)).finally(()=>{count++;draw()})
  }
 }
 search(q,true)
}
async function linkOffline(x,eps,source){
 const n=epoch,files=(await api('files')).filter(f=>/\.(mp4|webm|mkv|avi|m4v|mov|ts)$/i.test(f))
 if(epoch!==n)return
 const close=btn('×',()=>dialogs.close())
 dialogs.innerHTML=row(close+'<b>'+esc(title(x))+'</b>')+h(t('Faylni tanlang','Choose file','Выберите файл'))+
 (files.length?files.map(file=>btn(esc(file),()=>{
   dialogs.innerHTML=row(close+esc(file))+h(t('Mos qism','Episode','Серия'))+'<div class="ep">'+eps.map(e=>btn(+e.position,async()=>{
    await api('linkFile',{file,id:+x.id,src:+source.id,pos:+e.position,title_ru:title(x),image:x.image,year:x.year,grade:x.grade})
    dialogs.close();toast(t('Qism bog‘landi','Episode linked','Серия привязана'))
   })).join('')+'</div>'
 })).join(''):box(t('Video fayl topilmadi','No video files','Нет видеофайлов')))
 dialogs.showModal()
}
function markEpisode(x,eps,source){
 dialogs.innerHTML=row(btn('×',()=>dialogs.close())+esc(title(x)))+h(t('Ko‘rilgan qism','Watched episode','Просмотренная серия'))+
 '<div class="ep">'+eps.map(e=>btn(+e.position,()=>{
  dialogs.close();remember(+x.id,+source.id,+e.position,x)
  toast(t('Tarixga qo‘shildi','Saved to history','Добавлено в историю'))
 })).join('')+'</div>'
 dialogs.showModal()
}
function offlineOptions(x,voice,eps,source){
 const direct=eps.filter(e=>!source?.is_download_disabled&&!e.is_download_disabled&&!e.iframe&&/\.(mp4|webm|m4v|m3u8)(\?|$)/i.test(e.url)&&!(e.quality>=100&&e.quality<720))
 const search=()=>{const el=$('#voiceTorrents');torrentPanel(el,title(x),x.title_original,voice,x.year);el.scrollIntoView({block:'center'})}
 const pick=()=>{
  dialogs.innerHTML=h(esc(voice))+row(btn(t('Barchasi','All','Все'),()=>dialogs.querySelectorAll('input').forEach(i=>i.checked=true))+btn('×',()=>dialogs.close()))+
   '<div class="ep">'+direct.map((e,i)=>'<label><input type="checkbox" value="'+i+'"> '+Number(e.position)+'</label>').join('')+'</div>'+
   btn('↓ '+t('Yuklash','Download','Скачать'),()=>{
    const items=[...dialogs.querySelectorAll('input:checked')].map(i=>direct[i.value]).map(e=>({url:e.url,pos:+e.position,visit:{id:+x.id,src:+source.id,title_ru:title(x),image:x.image,year:x.year,grade:x.grade}}))
    if(!items.length)return
    dialogs.close();Mobile.batch(title(x)+' · '+voice+' · '+x.id+'-'+source.id,JSON.stringify(items))
   },'primary')
  dialogs.showModal()
 }
 return '<details><summary>↓ '+t('Oflayn ko‘rish','Watch offline','Смотреть офлайн')+' · '+esc(voice)+'</summary>'+
 (direct.length?btn(t('Qismlarni tanlash','Select episodes','Выбрать серии'),pick,'primary'):'<small>'+(source?.is_download_disabled?t('Manba yuklashni cheklagan','Downloads disabled','Скачивание запрещено'):t('Qismni oching. HD manba mavjud bo‘lsa, pleyerda ↓ HD tugmasini bosing.','Play an episode and tap ↓ HD if available.','Откройте серию и нажмите ↓ HD, если доступно.'))+'</small>')+
 dubArchive()+row(btn('RU · Дубляжная',search)+btn(t('Yuklamalar','Downloads','Загрузки'),()=>go(downloads)))+btn(t('Faylni qismga bog‘lash','Link file to episode','Привязать файл к серии'),()=>linkOffline(x,eps,source))+'<div id="voiceTorrents"></div></details>'+row(btn(t('Ko‘rgan qismni belgilash','Mark as watched','Отметить серию'),()=>markEpisode(x,eps,source)))
}
async function variants(x,idx,voice=0,src=0,q='',choice=null){
 const slot=$('#variants'),n=++sub;if(!slot)return
 document.querySelectorAll('#parts>.row button').forEach((b,i)=>b.classList.toggle('on',i===idx))
 function put(html){if(sub===n)slot.innerHTML=html}
 put(loading)
 let pre=''
 try{
 if(!idx){
 let base='episode/'+x.id,vs=(await api(base)).types||[],prev=x.last_view_episode||get(recentKey()).find(y=>y.id==x.id)?.last_view_episode
 if(!vs.length)throw Error()
 const extra=get('extraVoices',{})
 for(const v of vs)if(!v.is_sub&&v.id&&v.name)extra[v.name]=+v.id
 set('extraVoices',extra)
 voice=voice||vs.find(v=>/дубляжная/i.test(v.name))?.id||vs.find(v=>v.id==prev?.source?.type?.id)?.id||vs[0].id
 pre=row(select(vs.map(v=>[v.id,v.name+' · '+(v.episodes_count||'')]),voice,id=>variants(x,0,+id)))
 put(pre+loading)
 let ss=(await api(base+'/'+voice)).sources||[]
 if(!ss.length)throw Error()
 src=src||ss.find(v=>v.id==prev?.source?.id)?.id||ss[0].id
 pre+=row(ss.map(v=>btn(esc(v.name),()=>variants(x,0,voice,v.id),v.id==src?'on':'')).join(''),'wrap')
 put(pre+loading)
 let eps=(await api(base+'/'+voice+'/'+src)).episodes?.filter(e=>e.url?.startsWith('https:')).sort((a,b)=>a.position-b.position)||[]
 if(!eps.length)throw Error()
 const hd={id:+x.id,src:+src,title_ru:title(x),image:x.image,year:x.year,grade:x.grade,voice:vs.find(v=>v.id==voice)?.name||''}
 const canSave=ss.find(v=>v.id==src)?.is_download_disabled===false
 put(pre+offlineOptions(x,vs.find(v=>v.id==voice)?.name||'',eps,ss.find(v=>v.id==src))+'<div class="ep">'+eps.map(e=>btn(+e.position,()=>watch(e.url,e.iframe??true,x.id,src,e.position,canSave&&!e.is_download_disabled?hd:null),prev?.position==e.position?'on':'')).join('')+'</div>')
 }else if(idx===4){
 torrentPanel(slot,title(x),x.title_original,'',x.year)
 }else if(idx===3){
 let k='var'+x.id,a=get(k)
 put(row(btn('+ HTTPS / Magnet',()=>custom(x))+btn('+ .torrent',()=>Mobile.pick()),'wrap')+a.map((z,i)=>row(btn(esc(z.title),()=>/^(magnet:)|\.torrent(\?|$)/i.test(z.url)?Mobile.torrent(z.url):watch(z.url))+btn('×',()=>{a.splice(i,1);set(k,a);variants(x,3)}))).join(''))
 }else{
 const jam=idx===1;q=q||title(x)
 pre=form(q,t('Qidirish','Search','Поиск'),v=>variants(x,idx,0,0,v))+btn(esc(x.title_original||title(x)),()=>variants(x,idx,0,0,x.title_original))
 put(pre+loading)
 let a=(await api('sources',{jam,q})).items
 let item=choice||a.find(y=>y.title.toLowerCase().includes(q.toLowerCase()))
 if(item){
 let b=await api('sources',{jam,url:item.url})
 pre+=box('<b>'+esc(item.title)+'</b><p><strong>'+esc(b.voices)+'</strong></p>'+row((jam?btn('▶ Jam Club',()=>watch(item.url),'primary'):'')+btn('↗',()=>Mobile.browse(item.url))+btn('＋',()=>custom(x,item)),'wrap')+b.items.map((u,i)=>btn('↓ Torrent '+(i+1),()=>Mobile.torrent(u),'wide')).join(''))
 }
 put(pre+(a.length?a.filter(y=>y.url!==item?.url).map(y=>btn(esc(y.title),()=>variants(x,idx,0,0,q,y),'entry')).join(''):box(t('Topilmadi','Not found','Не найдено'))))
 }
 }catch{put(pre+box(t('Boshqa manbani sinang','Try another source','Попробуйте другой источник')))}
}
function custom(x,z){if(!z){let url=prompt('HTTPS / Magnet')?.trim();if(!url||!/^(https:\/\/|magnet:\?xt=urn:bt)/i.test(url))return;let name=prompt(t('Nomi','Name','Название'));if(!name)return;z={title:name,url}}
let k='var'+x.id;set(k,[z,...get(k).filter(y=>y.url!==z.url)]);variants(x,3)}
function addBox(x){
 let a=get('boxes'),s=prompt(t('Kolleksiya nomi','Collection name','Название коллекции'),a[0]?.name||'')?.trim();if(!s)return
 let b=a.find(z=>z.name===s);if(!b){b={name:s,items:[]};a.unshift(b)}
 if(!b.items.some(y=>y.id===x.id))b.items.push({id:x.id,title_ru:title(x),image:x.image,year:x.year});set('boxes',a);toast('✓ '+s)
}
async function collections(mode=0,p=0,q=''){
 let categories=[t('Ommaviy','Public','Публичные'),t('Telefon','Device','Телефон'),t('Tanlanganlar','Favorites','Избранное')]
 let uid=Mobile.user();if(uid)categories.push('Anixart ♥','Anixart · '+t('Meniki','My own','Мои'))
 let top=h(titles()[3])+row(categories.map((c,i)=>btn(c,()=>replace(collections,i),i===mode?'on':'')).join(''),'wrap')
 if(mode===1)return top+get('boxes').map((b,i)=>btn(esc(b.name)+' · '+b.items.length,()=>go(localBox,i),'entry')).join('')
 if(mode===2)return top+grid(get('saved'))
 if(!mode)top+=form(q,t('Qidirish','Search','Поиск'),v=>replace(collections,0,0,v))
 try{
 let a=(await api((mode===3?'collectionFavorite/all/':mode===4?'collection/all/profile/'+uid+'/':q?'search/collections/':'collection/all/')+p,q?{query:q,searchBy:0}:{})).content||[]
 return top+a.map(s=>btn(img(s.image)+'<span>'+esc(s.title)+'<br><small>'+Number(s.release_count||0)+' anime</small></span>›',()=>go(shelf,s),'entry')).join('')+pages(p,n=>replace(collections,mode,n,q),a.length>=25)
 }catch{return top+box(fail())}
}
function localBox(i){let b=get('boxes')[i];return h(esc(b.name))+grid(b.items)}
async function shelf(b,p=0){let a=(await api('collection/'+b.id+'/releases/'+p)).content;return h(esc(b.title))+grid(a)+pages(p,n=>replace(shelf,b,n),a.length>=25)}
function profileCharts(x){
 const colors=['#55bd79','#c373c9','#7289ea','#ffca55','#f26368']
 const counts=['watching','plan','completed','hold_on','dropped'].map(k=>Math.max(0,Number(x[k+'_count'])||0))
 const total=counts.reduce((a,b)=>a+b,0)
 const labels=lists()
 let angle=0
 const point=a=>[150-134*Math.cos(a),149-134*Math.sin(a)].join(' ')
 const arcs=counts.map((v,i)=>{
  if(!v)return ''
  const start=angle
  angle+=Math.PI*v/total
  const gap=Math.min(.026,(angle-start)*.22)
  return '<path d="M '+point(start+gap)+' A 134 134 0 0 1 '+point(angle-gap)+'" stroke="'+colors[i]+'"/>'
 }).join('')
 const gauge='<div class="gauge"><svg viewBox="0 0 300 160" aria-hidden="true" fill="none" stroke-width="17">'+(arcs||'<path d="M16 149 A134 134 0 0 1 284 149" stroke="var(--dim)"/>')+'</svg><div><b>'+total+'</b><small>'+t('anime','titles','релизов')+'</small></div></div>'
 const legend='<div class="legend">'+labels.map((l,i)=>btn('<i style="background:'+colors[i]+'"></i><span>'+l+'</span><b>'+counts[i]+'</b>',()=>go(listing,i+1))).join('')+'</div>'
 const m=+x.watched_time||0
 const metrics='<div class="metrics"><div><b>'+(+x.watched_episode_count||0)+'</b><small>'+t('Ko‘rilgan qismlar','Episodes watched','Серий просмотрено')+'</small></div><div><b>'+Math.floor(m/1440)+' '+t('kun','d','дн.')+' '+Math.floor(m%1440/60)+' '+t('soat','h','ч')+'</b><small>'+t('Ko‘rish vaqti','Watch time','Время просмотра')+'</small></div></div>'
 const preferences=['preferred_genres','preferred_audiences','preferred_themes'].map(k=>(x[k]||[]).map(z=>esc(z.name)+' '+esc(z.percentage)+'%').join(', ')).filter(Boolean)
 const days=(x.watch_dynamics||[]).filter(d=>+d.timestamp>0&&Number.isFinite(+d.count)).sort((a,b)=>a.timestamp-b.timestamp).slice(-10)
 const peak=Math.max(1,...days.map(d=>+d.count))
 const bars=days.map(d=>{
  const date=new Date(+d.timestamp*(+d.timestamp<1e12?1000:1))
  const label=[date.getDate(),date.getMonth()+1].map(n=>String(n).padStart(2,'0')).join('.')
  return '<div><b>'+(+d.count)+'</b><i style="height:'+Math.max(3,90*d.count/peak)+'px"></i><small>'+label+'</small></div>'
 }).join('')
 return box('<h3>'+t('Statistika','Statistics','Статистика')+'</h3>'+gauge+legend+metrics)+
 box('<h3>'+t('Kunlik ko‘rishlar','Daily views','Динамика просмотра')+'</h3>'+(bars?'<div class="daily">'+bars+'</div>':'<small>'+t('Kunlik ma’lumot yo‘q','No daily data','Нет данных по дням')+'</small>'))+
 (preferences.length?box(preferences.join('<br>')):'')
}
function accountSettings(){
 if(!Mobile.user())return ''
 return h(t('Hisob','Account','Аккаунт'))+btn(t('Chiqish','Sign out','Выйти'),async()=>{
  if(!confirm(t('Anixart hisobidan chiqasizmi?','Sign out of Anixart?','Выйти из аккаунта Anixart?')))return
  await api('logout')
  tab(4)
 },'signOut')
}
function earlierHistory(){
 const owner=Mobile.user()
 const rows=get('recent').filter(x=>+x.id>0&&+ep(x)>0&&+x.last_view_episode?.source?.id>0)
 if(!owner||!rows.length)return ''
 return btn(t('Telefondagi tarixni tanlash','Choose device history','Выбрать историю телефона'),()=>{
  dialogs.innerHTML=h(t('Telefondagi tarix','Device history','История телефона'))+
   '<p>'+t('Tanlangan qismlar joriy Anixart hisobidagi oxirgi qismni yangilaydi.','Selected episodes will update the last episode in this Anixart account.','Выбор изменит последнюю серию в текущем аккаунте Anixart.')+'</p>'+
   '<div class="visits">'+rows.map((x,i)=>'<label><input type="checkbox" value="'+i+'">'+esc(title(x))+' · '+Number(ep(x))+'</label>').join('')+'</div>'+
   row(btn(t('Bekor qilish','Cancel','Отмена'),()=>dialogs.close())+btn(t('Yuborish','Sync','Отправить'),()=>{
    if(Mobile.user()!==owner)return dialogs.close()
    const selected=[...dialogs.querySelectorAll('.visits input:checked')].reverse()
    if(!selected.length)return
    for(const input of selected){
     const x=rows[+input.value]
     remember(+x.id,+x.last_view_episode.source.id,+ep(x),x)
    }
    dialogs.close()
    if($('#syncState'))$('#syncState').innerHTML=syncLabel()
   },'primary'),'wrap')
  dialogs.showModal()
 })
}
async function profile(p=0){
 let id=Mobile.user()
 if(!id)return h('Anixart')+box('<p>'+t('Norasmiy klient. Login va parol Anixart serveriga yuboriladi.','Unofficial client. Sign-in details go to Anixart.','Неофициальный клиент. Данные отправляются Anixart.')+'</p><input id="user" autocomplete="username" placeholder="Login / Email"><p></p><input type="password" id="password" autocomplete="current-password" placeholder="'+t('Parol','Password','Пароль')+'">'+row(btn(t('Kirish','Sign in','Войти'),async()=>{let user=$('#user').value.trim(),password=$('#password').value;$('#password').value='';await api('signin',{user,password});render()},'primary')+btn('Google / Telegram ↗',()=>qr(true))+btn('QR',()=>qr(false)),'wrap')+'<div id="ticket"></div>')+h(t('Tarix','History','История'))+grid(get(recentKey()))
 syncHistory()
 let top='<div class="dim" id="syncState">'+syncLabel()+'</div>'+row(btn('↻',async()=>{await syncHistory();render()})+btn(t('Kolleksiyalar','Collections','Коллекции'),()=>go(collections,3)),'wrap')+earlierHistory()
 try{
 let x=(await api('profile/'+id)).profile
 top+='<div class="center">'+img(x.avatar,'avatar')+'<h1>'+esc(x.login)+'</h1>'+esc(x.status)+' · '+(+x.friend_count||0)+' '+t('do‘st','friends','друзей')+'</div>'
 if(!p)top+=profileCharts(x)
 let a=await api('history/'+p)
 return top+h(t('Tarix','History','История')+' · '+Number(a.total_count||a.content.length))+grid(normalizeVisits(a.content))+pages(p,n=>replace(profile,n),p+1<a.total_page_count||a.content.length>=25)
 }catch{return top+box(fail())}
}
async function listing(i,p=0){let a=(await api('profile/list/all/'+Mobile.user()+'/'+i+'/'+p+'?sort=0')).content;return h(lists()[i-1])+grid(a)+pages(p,n=>replace(listing,i,n),a.length>=25)}
async function qr(open=false){
 const el=$('#ticket'),n=++sub
 el.innerHTML=loading
 const fresh=()=>qr(open)
 try{
  const r=await api('qr')
  if(n!==sub)return
  const end=Date.now()+1000*Math.min(600,+r.expires_in||600)
  const launch=()=>{
   if(Date.now()>=end)return fresh()
   if(!Mobile.authorize(r.url))$('#qrHelp').innerHTML=t('Anixart ilovasini yangilang yoki QR-ni boshqa telefondan skanerlang.','Update Anixart or scan with another phone.','Обновите Anixart или сканируйте другим телефоном.')+btn('Anixart ↗',()=>Mobile.browse('https://anixart-app.com/'))
  }
  el.innerHTML='<div class="center"><img width="190" src="data:image/png;base64,'+r.image+'"><h1>'+esc(r.pin)+'</h1><p>'+t('Kodni eslab qoling. Anixart’da Google yoki Telegram orqali kiring, shu kodni kiriting va «Разрешить вход»ni bosing. Keyin Animelab’ga qayting.','Remember the code. Sign in with Google or Telegram in Anixart, enter the code, approve and return.','Запомните код. Войдите через Google или Telegram в Anixart, введите код, разрешите вход и вернитесь.')+'</p>'+btn(open?t('Anixart’da davom etish ↗','Continue in Anixart ↗','Продолжить в Anixart ↗'):'Anixart ↗',launch,'primary')+'<p id="qrHelp"></p><p id="qrState"></p>'+btn(t('Yangi QR','New QR','Новый QR'),fresh)+'</div>'
  el.scrollIntoView({block:'center'})
  const state=$('#qrState')
  if(open&&!Mobile.hasOfficialApp())$('#qrHelp').innerHTML=t('Rasmiy Anixart ilovasi kerak.','Install the official Anixart app.','Установите официальное приложение Anixart.')+btn('Anixart ↗',()=>Mobile.browse('https://anixart-app.com/'))
  while(n===sub&&Date.now()<end){
   await new Promise(ok=>setTimeout(ok,Math.max(3,+r.poll_interval||3)*1000))
   if(n!==sub)return
   try{
    const a=await api('poll',{key:r.key,secret:r.secret})
    if(n!==sub)return
    if(a.status===2&&Mobile.user()){render();return}
    if(![0,1].includes(a.status))break
    state.textContent=(a.status===1?t('Tasdiqlang','Confirm','Подтвердите'):t('Kutilmoqda','Waiting','Ожидание'))+' · '+Math.max(0,Math.ceil((end-Date.now())/1000))+' s'
   }catch{state.textContent=t('Qayta tekshirilmoqda…','Retrying…','Повторная проверка…')}
  }
  if(n===sub)el.innerHTML=btn(t('Yangi QR olish','New QR','Новый QR'),fresh)
 }catch{if(n===sub)el.innerHTML=box(fail())+btn('↻',fresh)}
}
function settings(){
 const theme=box('<b>'+t('Fon rejimi','Appearance','Оформление')+'</b>'+row(select([
  ['system',t('Avto · Telefon rejimi','Auto · System','Авто · Системный')],
  ['clock',t('Avto · Vaqt bo‘yicha','Auto · Schedule','Авто · По времени')]
 ],Mobile.theme(),v=>{Mobile.setTheme(v);render()}))+ (Mobile.theme()==='clock'?'<small>'+t('07:00–19:00 oq, qolgan vaqtda qora','White 07:00–19:00, black otherwise','Белый с 07:00 до 19:00, иначе чёрный')+'</small>':''))

 return h(t('Sozlamalar','Settings','Настройки'))+theme+box(row(t('Reklamani bloklash','Block ads','Блокировать рекламу')+btn(ls.ads==='off'?'OFF':'ON',()=>{ls.ads=ls.ads==='off'?'on':'off';render()},ls.ads==='off'?'':'on'))+row('Opening '+select([5,15,30,60,75,85,90,100,120,150,180].map(n=>[n,n+' s']),ls.skip||85,v=>ls.skip=v)))+btn('↓ Magnet / Torrent',()=>go(downloads))+h('Animelab · Android 1.18')+box('libtorrent4j · MIT<br>libtorrent · BSD<br>AndroidX WebKit · Apache 2.0<br>ZXing · Apache 2.0<br>jsoup · MIT')+accountSettings()
}
async function downloads(){
 const files=await api('files')
 return h(t('Yuklamalar','Downloads','Загрузки'))+'<div id="torrentPanel"></div>'+
 row(btn('+ Magnet',()=>{let u=prompt('Magnet')?.trim();if(u?.startsWith('magnet:?xt=urn:bt'))Mobile.torrent(u);else toast('Magnet ?')})+btn('+ .torrent',()=>Mobile.pick())+btn('↻',()=>render()),'wrap')+
 box('<b>'+esc(Mobile.downloadName())+'</b><p id="progress"></p>'+(Mobile.downloading()?btn(t('To‘xtatish','Stop','Остановить'),()=>Mobile.cancel()):''))+
 h(t('Oflayn ko‘rish','Offline','Офлайн'))+(files.length?files.sort((a,b)=>a.localeCompare(b,undefined,{numeric:true})).map(f=>box(esc(f)+row((/\.(mp4|webm|mkv|avi|m4v|mov|ts)$/i.test(f)?btn('▶ '+t('Ko‘rish','Watch','Смотреть'),()=>api('offline',{file:f}),'primary'):'')+btn(t('Saqlash','Export','Сохранить'),()=>api('export',{file:f}))))).join(''):box(t('Yuklangan qismlar shu yerda chiqadi','Downloaded episodes appear here','Здесь появятся скачанные серии')))
}
function checkStatus(n){
 torrentPanel($('#torrentPanel'))
 const active=Mobile.downloading()
 function update(){
  if(epoch!==n)return
  $('#progress').textContent=Mobile.status()||'—'
  if(active&&!Mobile.downloading()){render(scrollY);return}
  if(active)setTimeout(update,1000)
 }
 update()
}
tab(0)

syncHistory()
