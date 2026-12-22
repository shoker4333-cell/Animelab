const { chromium }=require('playwright')
const assert=require('node:assert/strict')
;(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME_BIN})
 try{
 const p=await browser.newPage({viewport:{width:360,height:740}})
 await p.setContent('<section id="chat"></section>')
 await p.addScriptTag({path:__dirname+'/assets/chat.js'})
 await p.evaluate(()=>{
  const c={id:8,profile:{login:'Author',id:11},message:'<img src=x>',reply_count:1,is_spoiler:true}
  Object.assign(window,{
   Mobile:{user:()=>5},$:s=>document.querySelector(s),t:v=>v,esc:v=>v.replaceAll('<','&lt;'),
   h:v=>'<h2>'+v+'</h2>',row:v=>'<div>'+v+'</div>',box:v=>'<div>'+v+'</div>',posts:[],
   api:async(path,data)=>{
    if(path==='postComment'){
     posts.push(data)
     await new Promise(r=>setTimeout(r,100))
     if(posts.length===1)throw Error()
     return {code:0}
    }
    return {content:[path.includes('replies')?{...c,id:9,message:'Answer'}:c],total_page_count:1,total_count:1}
   }
  })
  mountChat({id:19939})
 })
 assert.equal(await p.locator('img').count(),0)
 assert.equal(await p.locator('details p').isVisible(),false)
 await p.locator('article button').first().click()
 await p.fill('textarea','Salom')
 await p.check('input')
 await p.evaluate(()=>{const b=document.querySelector('.primary');b.click();b.click()})
 await p.waitForSelector('[role=status]:not(:empty)')
 assert.equal(await p.inputValue('textarea'),'Salom')
 assert.deepEqual(await p.evaluate(()=>posts),[{owner:5,release:19939,message:'Salom',spoiler:true,parent:8,target:11}])
 await p.click('.primary')
 await p.waitForSelector('article article')
 assert.equal(await p.inputValue('textarea'),'')
 console.log('Reply, duplicate prevention, draft recovery, escaping and spoiler checks passed')
 }finally{await browser.close()}
})()
