// Verified cross-catalogue links, keyed by Anime Trending title ID. Rankings come from live charts.
const linkedTitles={
 "1690": {
  "id": 20745,
  "title_ru": "Ранма 1/2: Ремейк 3",
  "name": "Ranma1/2 S3"
 },
 "1704": {
  "id": 19264,
  "title_ru": "Проект воспитания девочек-волшебниц: Перезагрузка",
  "name": "Magical Girl Raising Project Restart"
 },
 "1688": {
  "id": 20397,
  "title_ru": "Монолог фармацевта 3",
  "name": "The Apothecary Diaries S3 P1"
 },
 "1737": {
  "id": 20643,
  "title_ru": "Свадьба светлячков",
  "name": "Firefly Wedding"
 },
 "1689": {
  "id": 20862,
  "title_ru": "Ледяная стена 2",
  "name": "The Ramparts of Ice S2"
 },
 "1694": {
  "id": 20684,
  "title_ru": "Я ведьма, которую возлюбленный попросил создать любовное зелье",
  "name": "Hello, I Am a Witch and My Crush Wants Me to Make a Love Potion!"
 },
 "1691": {
  "id": 20260,
  "title_ru": "Голубая шкатулка 2",
  "name": "Blue Box S2"
 },
 "1748": {
  "id": 20667,
  "title_ru": "Драконий жемчуг Супер: Бирус",
  "name": "Dragon Ball Super: Beerus"
 },
 "1693": {
  "id": 20389,
  "title_ru": "Чёрный Клевер 2",
  "name": "Black Clover S2"
 },
 "1699": {
  "id": 20952,
  "title_ru": "Рыцари магии (2026)",
  "name": "Magic Knight Rayearth (2026)"
 },
 "1692": {
  "id": 20304,
  "title_ru": "Даже у студсовета есть косяки!",
  "name": "Even the Student Council Has Its Holes!"
 },
 "1702": {
  "id": 19001,
  "title_ru": "Детектив уже мёртв 2",
  "name": "The Detective is Already Dead S2"
 },
 "1709": {
  "id": 20688,
  "title_ru": "Изгнанный читер-чародей наслаждается беззаботной второй жизнью: Я могу накладывать «очки усиления» не только на оружие, но и на что угодно, в любой момент отменяя эффект по собственной воле, а с теми, кто остался, всё нормально?",
  "name": "The Laid-Off Cheat-Granting Mage Enjoys a Second Lease on Life"
 },
 "1697": {
  "id": 19219,
  "title_ru": "О моём перерождении в меч 2",
  "name": "Reincarnated as a Sword II"
 },
 "1722": {
  "id": 20200,
  "title_ru": "Я очнулся будучи пилотом сильнейшего космического корабля, а потому решил стать межгалактическим наёмником",
  "name": "Reborn as a Space Mercenary: I Woke Up Piloting the Strongest Starship!"
 },
 "1703": {
  "id": 20290,
  "title_ru": "Невероятное приключение ДжоДжо: Гонка «Стальной шар»",
  "name": "STEEL BALL RUN JoJo's Bizarre Adventure"
 },
 "1708": {
  "id": 20817,
  "title_ru": "Во всеоружии: Сила артефактов",
  "name": "Overgeared"
 },
 "1717": {
  "id": 20028,
  "title_ru": "Военная хроника Ромелии",
  "name": "Romelia War Chronicle"
 },
 "1700": {
  "id": 19915,
  "title_ru": "Токийские мстители: Битва трёх небожителей",
  "name": "Tokyo Revengers: War of the Three Titans Arc"
 },
 "1698": {
  "id": 20672,
  "title_ru": "Безжалостная леди Ния Листон: Единственная в своём роде история воительницы-богоубийцы, перевоплотившейся в болезненную аристократку",
  "name": "Nia Liston: The Merciless Maiden"
 },
 "1715": {
  "id": 19591,
  "title_ru": "Магический исследователь: Переродившись в друга главного героя эроге, я буду жить свободно, используя мои знания эроге",
  "name": "Magical Explorer"
 },
 "1695": {
  "id": 20737,
  "title_ru": "Не слишком ли ты сладкая, Бог соли Сато?",
  "name": "The Cold Sato-san is Only Sweet to Me"
 },
 "1696": {
  "id": 20662,
  "title_ru": "FX Воин Куруми",
  "name": "FX Fighter Kurumi-chan"
 },
 "1738": {
  "id": 20208,
  "title_ru": "Некий ITEM тёмной стороны",
  "name": "A Certain Dark Item"
 },
 "1741": {
  "id": 20856,
  "title_ru": "Операция: Семейка Ёдзакура 2: Часть 2",
  "name": "Mission: Yozakura Family S2 P2"
 }
}
const chartCache=new Map(),seasonNames=['','winter','spring','summer','fall']
const isDate=s=>typeof s==='string'&&/^\d{4}-\d{2}-\d{2}$/.test(s)
function parseChart(text,y,s,weekly,date){
 for(const part of text.split('self.__next_f.push(').slice(1)){
  if(!part.includes(weekly?'rank_current':'entryPosition'))continue
  try{
   const chunk=JSON.parse(part.split(')</script>')[0]).pop()
   const queue=[JSON.parse(chunk.slice(chunk.indexOf('[')))]
   while(queue.length){
    const obj=queue.pop()
    if(!obj||typeof obj!=='object')continue
    let data
    if(weekly&&obj.slug==='top-anime'&&Array.isArray(obj.data)&&isDate(obj.chartDate)&&(!date||date===obj.chartDate)){
     data=obj.data.filter(r=>r.anime&&!r.unranked).map(r=>({id:r.anime.id,name:r.anime.name,romaji:r.anime.name_romanji,image:r.anime.image_medium_url,rank:+r.rank_current,prev:+r.last_position}))
    }else if(!weekly&&+obj.year===y&&obj.season===seasonNames[s]&&Array.isArray(obj.anime)){
     data=obj.anime.map(x=>({id:x.id,name:x.name,romaji:x.other_languages?.['ja-rm'],image:x.images?.medium,rank:+x.entryPosition}))
    }else{queue.push(...Object.values(obj));continue}
    const seen=new Set()
    let rows=data.filter(x=>x.rank>0&&x.rank<=20&&x.id&&x.name&&!seen.has(x.id)&&seen.add(x.id)).sort((a,b)=>a.rank-b.rank)
    if(rows.length)return {rows,date:obj.chartDate,week:+obj.week,prev:obj.previous,next:obj.next}
   }
  }catch{}
 }
 throw Error('empty chart')
}
function norm(x){
 return String(x||'').toLowerCase().replace(/½/g,'1/2').normalize('NFKD').replace(/[\u0300-\u036f]/g,'')
 .replace(/\((?:19|20)\d\d\)/g,'').replace(/\b(\d+)(?:st|nd|rd|th)\s+season\b/g,' $1 ')
 .replace(/\b(?:season|s)\s*(\d+)\b/g,' $1 ').replace(/\b(?:part|p)\s*(\d+)\b/g,(_,n)=>n==='1'?' ':' part'+n+' ')
 .replace(/\b(ii|iii|iv|v|vi)\b/g,m=>({ii:2,iii:3,iv:4,v:5,vi:6})[m]).replace(/[^a-zа-яё0-9\u3040-\u9fff]/g,'')
}
function terms(x){
 let out=new Set()
 for(let name of [x.romaji,x.name]){
  if(!name)continue
  let base=name.replace(/\s+(?:S\d+|Season \d+|[IV]+)(?:\s+P\d+)?$/i,'').replace(/\s*\(\d{4}\)$/,'').replace(/(\D)(\d+\/\d+)/g,'$1 $2')
  let words=base.split(/[^\p{L}0-9]+/u).filter(Boolean)
  for(let v of [words.slice(0,4).join(' '),words.slice(0,2).join(' '),words[0],base,name])if(v&&v.length>=3)out.add(v)
 }
 return [...out]
}
function matchTitle(x,rows,year){
 let names=[norm(x.name),norm(x.romaji)].filter(Boolean)
 const hits=rows.filter(r=>[r.title_original,r.title_alt,r.title_ru].some(a=>names.includes(norm(a))))
 const same=hits.filter(r=>+r.year===year)
 if(same.length===1)return same[0]
 return hits.length===1&&Math.abs(+hits[0].year-year)<=1?hits[0]:null
}
function getLink(x){
 let z=get('at.link.'+x.id,null)||linkedTitles[x.id]
 return z?.name===x.name?z:null
}
function rememberLink(x,r){
 let z={id:r.id,title_ru:r.title_ru||r.title_original,name:x.name}
 try{set('at.link.'+x.id,z)}catch{}
 return z
}
function chartRow(x,year,link=getLink(x)){
 const direction=x.prev>0?x.prev-x.rank:null
 let move=x.prev===undefined?'':direction===null?'NEW':direction>0?'▲ '+direction:direction<0?'▼ '+(-direction):'—'
 let name=lang==='en'?x.name:link?.title_ru||x.romaji||x.name
 return btn(img(x.image)+'<b>#'+x.rank+'</b><span>'+esc(name)+(link?'':'<br><small>'+t('Mosini tanlash','Choose match','Выбрать релиз')+'</small>')+'</span><strong class="'+(direction<0?'down':'up')+'">'+move+'</strong> ›',()=>link?go(detail,link.id):go(findTrend,x,year),'entry')
}
async function findTrend(x,year,q=''){
 let top=h(esc(x.romaji||x.name))+form(q||terms(x)[0]||x.name,t('Qidirish','Search','Поиск'),v=>replace(findTrend,x,year,v))
 let found=new Map()
 for(let term of q?[q]:terms(x).slice(0,4)){
  try{for(const r of (await api('search/releases/0',{query:term,searchBy:0})).content||[])found.set(r.id,r)}catch{}
  if(found.size>=8||matchTitle(x,[...found.values()],year))break
 }
 let a=[...found.values()].sort((a,b)=>Math.abs(a.year-year)-Math.abs(b.year-year))
 return top+row(terms(x).map(v=>btn(esc(v),()=>replace(findTrend,x,year,v))).join(''),'scroll')+
 (a.length?a.map(r=>btn(img(r.image)+'<span>'+esc(title(r))+'<br><small>'+esc(info(r))+'</small></span>›',()=>{if(confirm(t('Shu nomga bog‘lansinmi?','Remember this match?','Запомнить соответствие?')+'\n'+title(r)))rememberLink(x,r);go(detail,r.id)},'entry')).join(''):box(t('Boshqa nom bilan qidiring','Try another title','Попробуйте другое название')))
}
async function resolveChart(n){
 const node=$('#atRows'),chart=chartCache.get(node.dataset.key)
 if(!chart)return
 if(chart.date)indexWeeks(chart,n)
 let pending=chart.rows.filter(x=>!getLink(x))
 if(!pending.length)return
 const current=()=>epoch===n&&node.isConnected
 function resolve(x,r){
  if(!r||!current())return
  const el=document.getElementById('at-'+x.id)
  if(el)el.innerHTML=chartRow(x,chart.year,rememberLink(x,r))
  pending=pending.filter(i=>i!==x)
 }
 for(let p=0;p<6&&current()&&pending.length;p++){
  try{
   let a=(await api('filter/'+p,{start_year:chart.year,end_year:chart.year,season:chart.season,sort:3})).content||[]
   if(!a.length)break
   for(const x of pending)resolve(x,matchTitle(x,a,chart.year))
   if(a.length<25)break
  }catch{break}
 }
 for(const x of pending){
  if(!current())return
  let query=terms(x)[0];if(!query)continue
  try{let a=(await api('search/releases/0',{query,searchBy:0})).content||[];resolve(x,matchTitle(x,a,chart.year))}catch{}
 }
}
// Published week dates from Anime Trending. Rankings are always fetched live.
const archiveDates={2026:{"fall": {"11": "2026-12-20", "10": "2026-12-13", "9": "2026-12-06", "8": "2026-11-29", "7": "2026-11-22", "6": "2026-11-15", "5": "2026-11-08", "4": "2026-11-01", "3": "2026-10-25", "2": "2026-10-18", "1": "2026-10-11"}, "summer": {"12": "2026-10-05", "11": "2026-09-20", "10": "2026-09-13", "9": "2026-09-06", "8": "2026-08-30", "7": "2026-08-23", "6": "2026-08-16", "5": "2026-08-09", "4": "2026-08-02", "3": "2026-07-26", "2": "2026-07-19", "1": "2026-07-12"}, "spring": {"11": "2026-07-05", "10": "2026-06-21", "9": "2026-06-14", "8": "2026-06-07", "7": "2026-05-31", "6": "2026-05-24", "5": "2026-05-17", "4": "2026-05-10", "3": "2026-05-03", "2": "2026-04-26", "1": "2026-04-19"}, "winter": {"11": "2026-04-06", "10": "2026-03-23", "9": "2026-03-15", "8": "2026-03-08", "7": "2026-03-01", "6": "2026-02-22", "5": "2026-02-15", "4": "2026-02-08", "3": "2026-02-01", "2": "2026-01-25", "1": "2026-01-18"}}}
const datesBySeason=new Map(),weekRequests=new Map()
function weekDates(y,s){
 const key='at.dates.'+y+'.'+s
 if(!datesBySeason.has(key))datesBySeason.set(key,Object.assign({},archiveDates[y]?.[seasonNames[s]],get(key,{})))
 return datesBySeason.get(key)
}
function saveWeek(c){
 const dates=weekDates(c.year,c.season)
 dates[c.week]=c.date
 try{set('at.dates.'+c.year+'.'+c.season,dates)}catch{}
}
function cacheChart(key,c){
 if(chartCache.size>=36)chartCache.delete(chartCache.keys().next().value)
 chartCache.set(key,c)
}
async function fetchWeek(date){
 const key='week/'+date,cached=chartCache.get(key)
 if(cached&&Date.now()-cached.time<300000)return cached
 if(!weekRequests.has(key))weekRequests.set(key,(async()=>{
  const {text}=await api('weekly',{date})
  const c=parseChart(text,0,0,true,date)
  const meta=text.match(/<title>[^<]*?\b(Winter|Spring|Summer|Fall) (\d{4}), Week (\d+)/i)
  if(!meta||+meta[3]!==c.week||!c.week)throw Error('Invalid chart period')
  c.year=+meta[2];c.season=seasonNames.indexOf(meta[1].toLowerCase());c.time=Date.now()
  saveWeek(c);cacheChart('week/'+c.date,c)
  if(!date)cacheChart(key,c)
  return c
 })().finally(()=>weekRequests.delete(key)))
 return weekRequests.get(key)
}
const inSeason=(c,y,s)=>c.year===y&&c.season===s
async function seasonWeek(y,s,date,n){
 if(date)return fetchWeek(date)
 const latest=await fetchWeek('').catch(()=>null)
 if(latest&&inSeason(latest,y,s))return latest
 if(latest&&y*4+s>latest.year*4+latest.season)throw Error('Unpublished')
 const known=Object.values(weekDates(y,s)).filter(isDate).sort().pop()
 if(known)return fetchWeek(known)
 // Locate one published chart, then follow the site's actual links.
 const anchor=new Date(Date.UTC(y,s*3-1,14))
 anchor.setUTCDate(14-anchor.getUTCDay())
 for(const offset of [0,1,-1,2,-2,3,-3]){
  if(epoch!==n)throw Error('Cancelled')
  const day=new Date(+anchor+offset*86400000).toISOString().slice(0,10)
  try{const c=await fetchWeek(day);if(inSeason(c,y,s))return c}catch{}
 }
 throw Error('No chart')
}
function weekGrid(y,s,date){
 return Object.entries(weekDates(y,s)).filter(([w,d])=>+w>0&&isDate(d)).map(([w,d])=>
  btn(t(w+'-hafta','Week '+w,'Нед. '+w)+'<small>'+d.slice(8)+'.'+d.slice(5,7)+'</small>',()=>replace(explore,2,y,s,1,'week',d),d===date?'on':'')).join('')
}
async function indexWeeks(c,n){
 const el=$('#weekGrid')
 if(!el)return
 const {year:y,season:s}=c,dates=weekDates(y,s)
 async function walk(direction){
  let item=c
  for(let i=0;i<16&&epoch===n;i++){
   const d=item[direction]
   if(!isDate(d)||direction==='prev'&&item.week===1)return
   if(direction==='next'&&Object.values(dates).includes(d)&&dates[1]&&(archiveDates[y]?.[seasonNames[s]]||dates.complete))return
   if(direction==='prev'&&Object.keys(dates).filter(k=>+k<item.week).length===item.week-1)return
   try{item=await fetchWeek(d)}catch{return}
   if(!inSeason(item,y,s)){if(direction==='next'){dates.complete=true;saveWeek(c)}return}
   if(epoch!==n)return
   el.innerHTML=weekGrid(y,s,c.date)
  }
 }
 await Promise.all([walk('prev'),walk('next')])
}
async function chartView(top,y,s,mode,date,yr){
 const weekly=mode==='week',change=(m,d='',yy=y,ss=s)=>replace(explore,2,yy,ss,1,m,d)
 top+=row(btn(t('Mavsumiy','Seasonal','По сезонам'),()=>change('season'),weekly?'':'on')+btn(t('Haftalik','Weekly','По неделям'),()=>change('week',weekly?date:''),weekly?'on':''))
 top+=row(select(Array.from({length:yr-2012},(_,i)=>[yr+1-i,yr+1-i]),y,v=>change(mode,'',+v,s))+select(seasons().slice(1).map((v,i)=>[i+1,v]),s,v=>change(mode,'',y,+v))+(weekly?btn(t('Eng yangi','Latest','Свежий'),async()=>{const n=epoch,c=await fetchWeek('');if(n===epoch)change('week',c.date,c.year,c.season)}):''),'wrap')
 let key=y+'/'+seasonNames[s],chart=chartCache.get(key)
 try{
  if(weekly){
   chart=await seasonWeek(y,s,date,epoch)
   if(!inSeason(chart,y,s))throw Error('Wrong season')
   key='week/'+chart.date
  }else if(!chart||Date.now()-chart.time>300000){
   const data=await api('trends',{season:key})
   chart=parseChart(data.text,y,s,false,'')
   chart.time=Date.now();chart.year=y;chart.season=s
   cacheChart(key,chart)
  }
 }catch{
  return top+(weekly?'<div class="weeks">'+weekGrid(y,s,date)+'</div>':'')+box(t('Bu davr reytingi yuklanmadi','Chart unavailable','Рейтинг недоступен'))+btn('↻',()=>render())
 }
 if(weekly){
  top+='<div class="weeks" id="weekGrid">'+weekGrid(y,s,chart.date)+'</div>'
  const nav=(step,arrow)=>{const d=weekDates(y,s)[chart.week+step]||chart[step<0?'prev':'next']
   return isDate(d)?btn(arrow,async()=>{const n=epoch,c=await fetchWeek(d);if(epoch===n)change('week',c.date,c.year,c.season)}):''}
  top+=row(nav(-1,'←')+'<b>'+t(chart.week+'-hafta','Week '+chart.week,chart.week+' неделя')+'</b> · '+esc(chart.date)+nav(1,'→'))
 }
 return top+'<div id="atRows" data-key="'+esc(key)+'">'+chart.rows.map(x=>'<div id="at-'+Number(x.id)+'">'+chartRow(x,chart.year)+'</div>').join('')+'</div>'
}
