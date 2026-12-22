const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm')
const script=fs.readFileSync(__dirname+'/assets/ui.js','utf8')
const db={},events=[],online={onLine:true}
let user=1,mode='offline'
const ctx={
 Mobile:{user:()=>user},window:{addEventListener(){}},setInterval(){},navigator:online,
 get:(k,d=[])=>structuredClone(db[k]??d),set:(k,v)=>db[k]=structuredClone(v),
 $:()=>null,current:null,seq:0,title:x=>x.title_ru,
 api:async(path,item)=>{
  assert.equal(path,'recordVisit')
  events.push(item)
  if(mode==='offline')throw Error('offline')
  return {confirmed:mode==='ok'}
 }
}
vm.runInNewContext(script.slice(script.indexOf('const recentKey='),script.indexOf('function torrentPanel')),ctx)
const wait=()=>new Promise(resolve=>setImmediate(resolve))
async function test(){
 const watch=pos=>ctx.remember(23,12,pos,{title_ru:'Test'})
 watch(1);await wait()
 assert.equal(db['anixart.queue.1'].length,1)
 assert.equal(db['recent.1'][0].last_view_episode.position,1)
 user=2;await ctx.syncHistory()
 assert.equal(events.length,1)
 user=1;mode='unconfirmed';await ctx.syncHistory()
 assert.equal(events[1].checkFirst,true)
 assert.equal(db['anixart.queue.1'].length,1)
 mode='ok';await ctx.syncHistory()
 assert.equal(db['anixart.queue.1'].length,0)
 watch(2);watch(3);await wait()
 assert.equal(db['confirmed.1'].pos,3)
 assert.equal(db['anixart.queue.1'].length,0)
 const count=events.length
 user=0;watch(4);ctx.remember(12,0,2);await wait()
 assert.equal(events.length,count)
 assert.equal(db.recent[0].last_view_episode.position,4)
 assert.equal(ctx.normalizeVisits([{release:{id:4},episode:{position:8}}])[0].last_view_episode.position,8)
 console.log('History queue, retries, readback, account isolation, playback order and guest mode passed')
}
test().catch(e=>{console.error(e);process.exitCode=1})
const timers=[],played=[],video={duration:1200,currentTime:0,paused:true}
const media={document:{querySelectorAll:()=>[video]},window:{addEventListener(){},ALPlayed:true},ALPlayed:{postMessage:m=>played.push(m)},setInterval:fn=>timers.push(fn),BLOCKADS:false}
vm.runInNewContext(fs.readFileSync(__dirname+'/assets/media.js','utf8'),media)
timers[0]()
video.paused=false;video.currentTime=1;timers[0]()
assert.equal(played.length,0)
video.currentTime=3;timers[0]();timers[0]()
assert.deepEqual(played,['AL_PLAY_EVENT'])
console.log('Playback event emitted once after playback started')
