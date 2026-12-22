'use strict'
function mountChat(x){
 const panel=$('#chat'),owner=Mobile.user()
 if(!panel)return
 const send=t('Yuborish','Send','Отправить'),spoiler=t('Spoyler','Spoiler','Спойлер')
 const refresh=t('Yangilash','Refresh','Обновить'),more=t('Yana ko‘rsatish','Show more','Показать ещё')
 panel.innerHTML=row(h(t('Izohlar','Comments','Комментарии')+' <small></small>')+'<button class="refresh">↻ '+refresh+'</button>')+
 (owner?box('<small>'+t('Anixart’da hammaga ko‘rinadi','Public on Anixart','Видно всем в Anixart')+'</small><div class="target"></div>'+
 '<textarea rows="3" maxlength="2000" placeholder="'+t('Izoh yozing…','Write a comment…','Напишите комментарий…')+'"></textarea>'+
 row('<label><input type="checkbox"> '+spoiler+'</label><small class="length">0 / 2000</small><button class="primary" disabled>'+send+'</button>')+
 '<div role="status"></div>'):btn(t('Yozish uchun Anixart’ga kiring','Sign in to comment','Войдите, чтобы написать'),()=>go(profile),'primary'))+
 '<div class="thread"></div>'
 const find=s=>panel.querySelector(s),thread=find('.thread'),reload=find('.refresh'),field=find('textarea'),submit=find('.primary')
 let reply=null,busy=false
 function button(label,handler){
  const el=document.createElement('button')
  el.textContent=label;el.onclick=handler;return el
 }
 function target(comment,parent){
  reply=comment?{parent,target:comment.profile.id}:null
  const dest=find('.target')
  dest.textContent=comment?'↳ '+comment.profile.login+' ':''
  if(comment)dest.append(button('×',()=>target(null)))
  field.focus()
 }
 function card(c,parent=0){
  const el=document.createElement('article')
  el.dataset.comment=c.id
  const date=c.timestamp?new Date(c.timestamp*1000).toLocaleString(lang,{day:'numeric',month:'short',hour:'2-digit',minute:'2-digit'}):''
  el.innerHTML=row('<b>'+esc(c.profile?.login)+'</b><small>'+esc(date)+'</small>')
  const text='<p>'+esc(c.message)+'</p>'
  el.insertAdjacentHTML('beforeend',c.is_spoiler?'<details><summary>'+spoiler+'</summary>'+text+'</details>':text)
  if(owner&&c.profile?.id)el.append(button(t('Javob berish','Reply','Ответить'),()=>{if(!busy)target(c,parent||c.id)}))
  if(!parent&&c.reply_count){
   const sub=document.createElement('div'),toggle=button('↳ '+t('Javoblar','Replies','Ответы')+' · '+c.reply_count,()=>{
    sub.hidden=!sub.hidden
    if(!sub.hidden&&!sub.childNodes.length)load(sub,0,c.id)
   })
   sub.hidden=true;el.append(toggle,sub)
  }
  return el
 }
 async function load(container,page=0,parent=0){
  if(container.dataset.loading)return
  container.dataset.loading='1'
  if(!parent)reload.disabled=true
  const next=container.querySelector(':scope > .more')||button('',()=>{})
  next.className='more';next.disabled=true;next.textContent='…';container.append(next)
  try{
   const path=parent?'replies/'+parent:'all/'+x.id
   const r=await api('release/comment/'+path+'/'+page+'?sort=0')
   if(!Array.isArray(r.content))throw Error()
   if(!page)container.replaceChildren()
   next.remove()
   if(!parent)find('h2 small').textContent='· '+r.total_count
   for(const c of r.content)if(!c.is_deleted&&!container.querySelector('[data-comment="'+Number(c.id)+'"]'))container.append(card(c,parent))
   if(page+1<r.total_page_count){
    next.textContent=more;next.onclick=()=>load(container,page+1,parent);container.append(next)
   }else if(!container.childNodes.length)container.textContent=t('Hozircha izoh yo‘q','No comments yet','Пока нет комментариев')
  }catch{
   next.textContent='↻ '+t('Qayta urinish','Retry','Повторить')
   next.onclick=()=>load(container,page,parent);container.append(next)
  }finally{
   delete container.dataset.loading;next.disabled=false
   if(!parent)reload.disabled=false
  }
 }
 reload.onclick=()=>load(thread)
 load(thread)
 if(!owner)return
 const flag=find('input'),status=find('[role=status]')
 field.oninput=()=>{
  find('.length').textContent=field.value.length+' / 2000'
  submit.disabled=busy||!field.value.trim()
 }
 submit.onclick=async()=>{
  const message=field.value.trim()
  if(busy||!message||owner!==Mobile.user())return
  busy=true;field.disabled=flag.disabled=submit.disabled=true;submit.textContent='…';status.textContent=''
  try{
   const r=await api('postComment',{owner,release:x.id,message,spoiler:flag.checked,...reply})
   if(r.code!==0){
    status.textContent=({5:t('Izoh juda qisqa','Too short','Слишком коротко'),6:t('Izoh juda uzun','Too long','Слишком длинно'),7:t('Yozish limiti tugadi','Comment limit reached','Достигнут лимит комментариев')})[r.code]||t('Anixart izohni qabul qilmadi','Comment rejected','Комментарий отклонён')
    return
   }
   const parent=reply?.parent
   field.value='';flag.checked=false;reply=null;find('.target').replaceChildren()
   status.textContent=t('Yuborildi','Sent','Отправлено')
   await load(thread)
   if(parent)thread.querySelector('[data-comment="'+parent+'"] > button:last-of-type:not(:first-of-type)')?.click()
  }catch{
   status.textContent=t('Yuborilgani tasdiqlanmadi. Qayta yozishdan oldin izohlarni yangilang.','Not confirmed. Refresh before resending.','Нет подтверждения. Обновите перед повторной отправкой.')
  }finally{
   busy=false;field.disabled=flag.disabled=false;submit.textContent=send;field.oninput()
  }
 }
}
