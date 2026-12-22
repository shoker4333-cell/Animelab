(()=>{
if(window.animelabSkip)return
let marked=false
function sendChildren(data){for(let child of document.querySelectorAll("iframe")){try{child.contentWindow.postMessage(data,"*")}catch{}}}
function skip(n){
 const v=[...document.querySelectorAll('video')].find(v=>v.duration>=60&&!v.paused&&!v.ended)
 if(v){v.currentTime=Math.min(v.duration-.2,v.currentTime+n);return}
 sendChildren({animelabSkip:n})
}
window.addEventListener('message',e=>{if(e.source===window.parent&&Number.isInteger(e.data?.animelabSkip)&&e.data.animelabSkip>0&&e.data.animelabSkip<=180)skip(e.data.animelabSkip)})
window.animelabSkip=skip
// Never change the episode's playhead when an ad is detected.
const muted=new Map(),used=new WeakSet()
const counter=/^(?:рекламу можно (?:будет )?пропустить через|пропустить (?:рекламу )?через|(?:you can )?skip (?:this )?ads? in)\s*:?\s*\d+\s*(?:сек(?:унд[уы]?)?|s(?:econds?)?)?\.?$/i
const ready=/^(?:пропустить (?:рекламу|объявление)|skip (?:ads?|advertisement)|reklamani o[‘'’ʻ]tkazish)\s*[»›>]*$/i
const known='.ima-skip-button,.jw-skip,.videoAdUiSkipButton,.vjs-skip-button,.vast-skip-button,[class*="skip" i],[id*="skip" i]'
let cover,previous=0
function screenAd(videos,active){
 if(active){
  if(!cover){
   cover=document.createElement('div')
   cover.style.cssText='position:fixed;inset:0;background:#000;pointer-events:none;z-index:2147483647'
   document.documentElement.append(cover)
  }
  for(const v of videos){
   if(!muted.has(v))muted.set(v,[v.muted,v.style.opacity,v.style.getPropertyPriority('opacity')])
   if(!v.muted)v.muted=true
   if(v.style.opacity!=='0')v.style.setProperty('opacity','0','important')
  }
 }else if(cover){
  cover.remove();cover=null
  for(const [v,[sound,opacity,priority]] of muted){
   v.muted=sound;v.style.setProperty('opacity',opacity,priority)
  }
  muted.clear()
 }
}
function scan(){
 const videos=[...document.querySelectorAll('video')]
 if(!videos.length&&!cover)return
 let ad=false,button=null
 for(const el of document.querySelectorAll('button,[role=button],div,span,'+known)){
  if(el===cover||el.childElementCount>4&&!el.matches(known)||el.closest('a,form'))continue
  const text=(el.textContent.trim()||el.getAttribute('aria-label')||'').replace(/\s+/g,' ').trim()
  const countdown=counter.test(text)
  if(!countdown&&el.childElementCount>0&&!el.matches('button,[role=button],'+known))continue
  if(!countdown&&!ready.test(text)&&!(/^(пропустить|skip)$/i.test(text)&&(el.matches(known)||Date.now()-previous<2500)))continue
  if(!el.getClientRects().length||!el.offsetWidth||!el.offsetHeight)continue
  const st=getComputedStyle(el)
  if(st.visibility!=='visible'||st.opacity==='0')continue
  if(countdown){ad=true;previous=Date.now();continue}
  const b=el.closest('button,[role=button],'+known)||el
  if(b.disabled||b.closest('[aria-disabled=true]')||getComputedStyle(b).pointerEvents==='none')continue
  if(!used.has(b)){button=b;ad=true}
 }
 screenAd(videos,ad)
 if(button){
  used.add(button);button.click()
  setTimeout(()=>used.delete(button),3000)
 }
}
if(BLOCKADS){
 let queued=false
 const queue=()=>{if(!queued){queued=true;requestAnimationFrame(()=>{queued=false;scan()})}}
 new MutationObserver(queue).observe(document,{childList:true,subtree:true,characterData:true})
 document.addEventListener('playing',scan,true)
 setInterval(scan,350)
}
setInterval(()=>{
 if(!marked&&!cover&&[...document.querySelectorAll('video')].some(v=>v.duration>=60&&!v.paused&&v.currentTime>=2)){
   marked=true
   if(window.ALPlayed)ALPlayed.postMessage('AL_PLAY_EVENT')
 }
},900)
})()
