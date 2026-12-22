#!/bin/bash
set -eu
cd "$(dirname "$0")"
d=$(mktemp -d /tmp/animelab-ads.XXXXXX)
jdk=/opt/homebrew/opt/openjdk@17/bin
cat >"$d/Test.java" <<'JAVA'
package app.animelab.mobile;
class Test {
 public static void main(String[] args){
  assert AdRules.block("pub.doubleclick.net","/",null);
  assert AdRules.block("abc.test","/player/pre_roll/clip.mp4",null);
  assert AdRules.block("abc.test","/get","output=xml_vast3");
  assert !AdRules.block("notdoubleclick.net","/video/1.m3u8","format=mp4");
  assert !AdRules.block("cdn.test","/vastness/anime.mp4",null);
 }
}
JAVA
"$jdk/javac" -d "$d" AdRules.java "$d/Test.java"
"$jdk/java" -ea -cp "$d" app.animelab.mobile.Test
chrome=${CHROME:-$(find "$HOME/Library/Caches/ms-playwright" -name chrome-headless-shell -type f|sort|tail -1)}
for enabled in true false;do
 sed "s/BLOCKADS/$enabled/g" assets/media.js >"$d/player.js"
 cat >"$d/test.html" <<HTML
<!doctype html><body><video></video><div id="count">Рекламу можно будет пропустить через <span>4</span> сек.</div>
<script src="player.js"></script>
<script>
const v=document.querySelector('video'),b=document.querySelector('#count')
let clicks=0
b.onclick=()=>{clicks++;b.remove()}
setTimeout(()=>{
 if(v.muted!==$enabled||Boolean(v.style.opacity==='0')!==$enabled||clicks)return
 b.textContent='Пропустить рекламу »'
 setTimeout(()=>{
 if(clicks!==Number($enabled)||v.muted||v.style.opacity||v.currentTime!==0)return
 document.body.dataset.result='passed'
 },900)
},500)
</script>
HTML
 "$chrome" --disable-gpu --virtual-time-budget=2000 --dump-dom "file://$d/test.html" >"$d/result" 2>"$d/log"
 grep -q 'data-result="passed"' "$d/result" || { echo "Failed $enabled: $d";exit 1; }
 echo "Player ad filter $enabled passed"
done
