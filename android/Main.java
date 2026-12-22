package app.animelab.mobile;
import android.app.*;
import androidx.webkit.WebViewCompat;
import androidx.webkit.WebViewFeature;
import android.os.*;
import android.content.*;
import android.view.*;
import android.widget.*;
import android.webkit.*;
import android.graphics.*;
import android.net.Uri;
import android.security.keystore.*;
import android.util.Base64;
import java.net.*;
import java.io.*;
import java.util.concurrent.*;
import java.security.*;
import javax.crypto.*;
import javax.crypto.spec.GCMParameterSpec;
import java.nio.charset.StandardCharsets;
import org.json.*;
import org.jsoup.Jsoup;
import org.jsoup.nodes.*;
import org.libtorrent4j.*;
import com.google.zxing.*;
import com.google.zxing.common.BitMatrix;

public class Main extends Activity {
 static final String ROOT="https://appassets.androidplatform.net/",API="https://api-s.anixsekai.com/";
 FrameLayout root;WebView main,player;LinearLayout screen;View full; WebChromeClient.CustomViewCallback callback;
 ExecutorService pool=Executors.newFixedThreadPool(6);
 volatile boolean stop;volatile String download="",transferName="";volatile boolean active;
 volatile String token="";volatile int uid;
 SharedPreferences prefs;
 String lang(String u,String e,String r){String l=prefs.getString("language","uz");return l.equals("ru")?r:l.equals("en")?e:u;}
 @Override public void onCreate(Bundle b){
  super.onCreate(b);prefs=getSharedPreferences("config",0);
  root=new FrameLayout(this);root.setBackgroundColor(0xff101016);
  root.setOnApplyWindowInsetsListener((v,i)->{v.setPadding(i.getSystemWindowInsetLeft(),i.getSystemWindowInsetTop(),i.getSystemWindowInsetRight(),i.getSystemWindowInsetBottom());return i;});
  setContentView(root);
  main=web();main.setWebChromeClient(new WebChromeClient());root.addView(main);main.addJavascriptInterface(new Bridge(),"Mobile");
  main.setWebViewClient(new WebViewClient(){
   public boolean shouldOverrideUrlLoading(WebView w,WebResourceRequest r){return true;}
   public WebResourceResponse shouldInterceptRequest(WebView w,WebResourceRequest r){
    Uri uri=r.getUrl();String path=uri.getPath();
    if(uri.toString().startsWith(ROOT)){
     if(path.matches("/(index.html|ui.js|chat.js|trending.js|style.css)"))try{return new WebResourceResponse(path.endsWith("js")?"application/javascript":path.endsWith("css")?"text/css":"text/html","UTF-8",getAssets().open(path.substring(1)));}catch(Exception ignored){}
     return blank();
    }
    if(r.isForMainFrame()||!"https".equals(uri.getScheme()))return blank();
    return null;
   }
  });
  try{restore();}catch(Exception ignored){token="";uid=0;}
  applyTheme();
  main.loadUrl(ROOT+"index.html");
 }
 WebResourceResponse blank(){return new WebResourceResponse("text/plain","UTF-8",new ByteArrayInputStream(new byte[0]));}
 WebView web(){
  WebView w=new WebView(this);w.setBackgroundColor(0xff101016);
  WebSettings s=w.getSettings();s.setJavaScriptEnabled(true);s.setDomStorageEnabled(true);s.setAllowFileAccess(false);s.setAllowContentAccess(false);
  s.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);s.setSupportMultipleWindows(true);
  return w;
 }
 SecretKey key()throws Exception{
  KeyStore ks=KeyStore.getInstance("AndroidKeyStore");ks.load(null);
  if(ks.containsAlias("session"))return (SecretKey)ks.getKey("session",null);
  KeyGenerator g=KeyGenerator.getInstance("AES","AndroidKeyStore");
  g.init(new KeyGenParameterSpec.Builder("session",KeyProperties.PURPOSE_ENCRYPT|KeyProperties.PURPOSE_DECRYPT).setBlockModes("GCM").setEncryptionPaddings("NoPadding").build());return g.generateKey();
 }
 synchronized void login(JSONObject j)throws Exception{
  String t=j.getJSONObject("profileToken").getString("token");int id=j.getJSONObject("profile").getInt("id");
  if(t.isEmpty()||id<1)throw new IOException();
  Cipher c=Cipher.getInstance("AES/GCM/NoPadding");c.init(Cipher.ENCRYPT_MODE,key());
  String val=Base64.encodeToString(c.getIV(),2)+"."+Base64.encodeToString(c.doFinal((id+":"+t).getBytes("UTF-8")),2);
  prefs.edit().putString("session",val).apply();uid=id;token=t;
 }
 void restore()throws Exception{
  String val=prefs.getString("session","");if(val.isEmpty())return;
  String[] v=val.split("\\.");Cipher c=Cipher.getInstance("AES/GCM/NoPadding");c.init(Cipher.DECRYPT_MODE,key(),new GCMParameterSpec(128,Base64.decode(v[0],2)));
  String[] p=new String(c.doFinal(Base64.decode(v[1],2)),"UTF-8").split(":",2);uid=Integer.parseInt(p[0]);token=p[1];
 }
 static String enc(String s){return Uri.encode(s);}
 static byte[] read(InputStream stream)throws Exception{
  try(InputStream in=stream;ByteArrayOutputStream b=new ByteArrayOutputStream()){
   byte[] buf=new byte[16384];int n;while((n=in.read(buf))!=-1){if(b.size()+n>12582912)throw new IOException();b.write(buf,0,n);}return b.toByteArray();
  }
 }
 byte[] request(String url,String body,boolean form)throws Exception{
  HttpURLConnection c=(HttpURLConnection)new URL(url).openConnection();c.setConnectTimeout(12000);c.setReadTimeout(20000);c.setInstanceFollowRedirects(false);c.setUseCaches(false);
  try{if(body!=null){c.setDoOutput(true);if(url.startsWith(API+"release/comment/add/"))c.setFixedLengthStreamingMode(body.getBytes("UTF-8").length);c.setRequestProperty("Content-Type",form?"application/x-www-form-urlencoded":"application/json");try(OutputStream o=c.getOutputStream()){o.write(body.getBytes("UTF-8"));}}
   if(c.getResponseCode()!=200)throw new IOException();return read(c.getInputStream());
  }finally{c.disconnect();}
 }
 JSONObject api(String path,String body,boolean form)throws Exception{
  if(!path.matches("[a-zA-Z0-9/]+(\\?(extended_mode=true|sort=0))?"))throw new IOException();
  String t=token;
  if(!t.isEmpty()&&!form)path+=(path.contains("?")?"&":"?")+"token="+enc(t);
  JSONObject obj=new JSONObject(new String(request(API+path,body,form),"UTF-8"));
  if(obj.optInt("code",-1)!=0)throw new IOException();return obj;
 }
 boolean night(){
  String mode=prefs.getString("theme","system");
  if(mode.equals("clock")){
   int hour=java.util.Calendar.getInstance().get(java.util.Calendar.HOUR_OF_DAY);
   return hour<7||hour>=19;
  }
  return (getResources().getConfiguration().uiMode & android.content.res.Configuration.UI_MODE_NIGHT_MASK)==android.content.res.Configuration.UI_MODE_NIGHT_YES;
 }
 final Runnable tick=this::applyTheme;
 void applyTheme(){
  if(main==null||isDestroyed())return;
  boolean dark=night(),blackBars=dark||player!=null;
  root.setBackgroundColor(blackBars?Color.BLACK:Color.WHITE);
  main.setBackgroundColor(dark?Color.BLACK:Color.WHITE);
  View decor=getWindow().getDecorView();
  int mask=View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR|View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR;
  int flags=decor.getSystemUiVisibility();
  decor.setSystemUiVisibility(blackBars?flags&~mask:flags|mask);
  getWindow().setStatusBarColor(blackBars?Color.BLACK:Color.WHITE);
  getWindow().setNavigationBarColor(blackBars?Color.BLACK:Color.WHITE);
  main.evaluateJavascript("document.documentElement.classList.toggle('light',"+(!dark)+")",null);
  root.removeCallbacks(tick);
  if("clock".equals(prefs.getString("theme","system"))&&hasWindowFocus())
   root.postDelayed(tick,60000-System.currentTimeMillis()%60000);
 }
 @Override public void onWindowFocusChanged(boolean focused){
  super.onWindowFocusChanged(focused);
  if(focused)applyTheme();
 }
 @Override public void onConfigurationChanged(android.content.res.Configuration config){
  super.onConfigurationChanged(config);applyTheme();
 }
 HttpURLConnection mediaConnection(URL u)throws Exception{
  if(!"https".equals(u.getProtocol())||u.getUserInfo()!=null||u.getPort()!=-1&&u.getPort()!=443)throw new IOException();
  for(InetAddress a:InetAddress.getAllByName(u.getHost()))
   if(a.isAnyLocalAddress()||a.isLinkLocalAddress()||a.isSiteLocalAddress()||a.isLoopbackAddress()||a.isMulticastAddress())throw new IOException();
  HttpURLConnection c=(HttpURLConnection)u.openConnection();
  c.setInstanceFollowRedirects(false);c.setConnectTimeout(12000);c.setReadTimeout(25000);
  if(c.getResponseCode()!=200){c.disconnect();throw new IOException();}
  return c;
 }
 String playlist(URL u)throws Exception{
  HttpURLConnection c=mediaConnection(u);
  try{return new String(read(c.getInputStream()),"UTF-8");}finally{c.disconnect();}
 }
 void mediaCopy(URL u,OutputStream out,boolean ts,String progress)throws Exception{
  HttpURLConnection c=mediaConnection(u);
  try{
   String type=String.valueOf(c.getContentType()).toLowerCase(java.util.Locale.ROOT);
   if(!type.startsWith("video/")&&!type.startsWith("application/octet-stream")&&!(ts&&type.startsWith("binary/")))throw new IOException();
   long len=c.getContentLengthLong(),total=0;
   try(InputStream in=c.getInputStream()){
    byte[] buf=new byte[65536];int k;
    while(!stop&&(k=in.read(buf))!=-1){
     out.write(buf,0,k);total+=k;
     download=progress+(ts?"":len>0?total*100/len+"%":total/1048576+" MB");
    }
   }
   if(stop||total==0||len>=0&&total!=len)throw new IOException();
  }finally{c.disconnect();}
 }
 int verifiedHeight(File file)throws Exception{
  android.media.MediaExtractor ex=new android.media.MediaExtractor();
  try{
   ex.setDataSource(file.getAbsolutePath());
   boolean audio=false;int height=0;
   for(int i=0;i<ex.getTrackCount();i++){
    android.media.MediaFormat fmt=ex.getTrackFormat(i);
    String mime=fmt.getString("mime");
    if(mime.startsWith("audio/"))audio=true;
    if(mime.startsWith("video/"))height=Math.max(height,fmt.getInteger("height"));
   }
   return audio?height:0;
  }finally{ex.release();}
 }
 void batchDownload(String name,String json){
  try{
   JSONArray items=new JSONArray(json);
   File dir=new File(folder(),name.replaceAll("[^\\p{L}\\p{N} ._-]","_"));
   if(dir.getName().length()>85)dir=new File(folder(),dir.getName().substring(0,60)+"-"+Integer.toHexString(name.hashCode()));
   if(!dir.getCanonicalPath().startsWith(folder().getCanonicalPath()+"/"))throw new IOException();
   dir.mkdirs();
   for(int i=0;i<items.length()&&!stop;i++){
    JSONObject e=items.getJSONObject(i);
    URL url=new URL(e.getString("url"));
    boolean hls=url.getPath().toLowerCase().endsWith(".m3u8");
    if(!hls&&!url.getPath().matches("(?i).*\\.(mp4|webm|m4v)"))throw new IOException();
    JSONObject visit=e.getJSONObject("visit").put("pos",e.getInt("pos"));
    String ext=hls?".ts":url.getPath().substring(url.getPath().lastIndexOf('.'));
    File dest=new File(dir,e.getInt("pos")+ext);
    File tmp=new File(dir,"."+dest.getName()+".part");
    String prefix=(i+1)+"/"+items.length()+" · ";
    try{
     if(!dest.exists()||verifiedHeight(dest)<720){
      try(OutputStream out=new BufferedOutputStream(new FileOutputStream(tmp))){
       if(hls){
        String text=playlist(url);URL best=HdSource.best(url,text);
        if(best!=null){url=best;text=playlist(url);}
        java.util.List<URL> parts=HdSource.segments(url,text);
        for(int n=0;n<parts.size();n++){
         if(stop)throw new IOException();
         mediaCopy(parts.get(n),out,true,prefix+(100*n/parts.size())+"%");
        }
       }else mediaCopy(url,out,false,prefix);
      }
      if(verifiedHeight(tmp)<720)throw new IOException("HD");
      if(stop||!tmp.renameTo(dest))throw new IOException();
     }
     prefs.edit().putString("episode."+dest.getCanonicalPath(),visit.toString()).apply();
    }finally{tmp.delete();}
   }
   download=stop?"⏸":"✓ 100% · HD";
  }catch(Exception ex){download=stop?"⏸":lang("HD video saqlanmadi. Manbani yoki internetni tekshiring.","HD download failed. Check source or network.","Не удалось сохранить HD. Проверьте источник и сеть.");}
  finally{active=false;}
 }
 void importVideo(Uri uri){
  if(active)return;
  active=true;stop=false;download="…";transferName="HD";
  main.evaluateJavascript("if(route.f===downloads)render();else go(downloads)",null);
  pool.execute(()->{
   File dir=new File(folder(),"Import"),tmp=new File(dir,".import.part");
   try{
    dir.mkdirs();
    String name="HD-"+System.currentTimeMillis()+".mkv";
    try(android.database.Cursor c=getContentResolver().query(uri,new String[]{android.provider.OpenableColumns.DISPLAY_NAME},null,null,null)){
     if(c!=null&&c.moveToFirst()&&c.getString(0)!=null)name=c.getString(0).replaceAll("[/\\\\]","_");
    }
    if(name.startsWith(".")||!name.matches("(?i).+\\.(mp4|webm|mkv|avi|mov|m4v|ts)"))throw new IOException();
    transferName=name;
    File dest=new File(dir,name);
    if(dest.exists())dest=new File(dir,System.currentTimeMillis()+"-"+name);
    try(InputStream in=getContentResolver().openInputStream(uri);OutputStream out=new FileOutputStream(tmp)){
     byte[] buf=new byte[65536];int n;long size=0;
     while(!stop&&(n=in.read(buf))!=-1){out.write(buf,0,n);size+=n;download=size/1048576+" MB";}
    }
    int height=verifiedHeight(tmp);
    if(stop||height<720||!tmp.renameTo(dest))throw new IOException();
    download="✓ 100% · "+height+"p";
   }catch(Exception ex){download=stop?"⏸":lang("Saqlanmadi. Ovozli HD 720p+ video kerak.","Requires a supported HD 720p+ file with audio.","Нужно HD-видео 720p+ со звуком.");}
   finally{tmp.delete();active=false;}
  });
 }
 class Bridge {
  @JavascriptInterface public void importHD(){runOnUiThread(()->{
   if(active){main.evaluateJavascript("go(downloads)",null);return;}
   startActivityForResult(new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("video/*"),32);
  });}
  @JavascriptInterface public void batch(String name,String items){
   runOnUiThread(()->{
    if(active){main.evaluateJavascript("go(downloads)",null);return;}
    active=true;stop=false;transferName=name;download="…";
    main.evaluateJavascript("go(downloads)",null);pool.execute(()->batchDownload(name,items));
   });
  }
  @JavascriptInterface public boolean dark(){return night();}
  @JavascriptInterface public String theme(){return prefs.getString("theme","system");}
  @JavascriptInterface public void setTheme(String mode){
   if(!"clock".equals(mode)&&!"system".equals(mode))return;
   prefs.edit().putString("theme",mode).apply();runOnUiThread(Main.this::applyTheme);
  }
  @JavascriptInterface public int user(){return uid;}
  @JavascriptInterface public void language(String l){prefs.edit().putString("language",l).apply();}
  @JavascriptInterface public void send(int id,String path,String data){
   pool.submit(()->{
    String result;
    try{Object obj=run(path,data);result=JSONObject.quote(obj.toString());}catch(Throwable e){result="null";}
    final String msg="receive("+id+","+result+")";runOnUiThread(()->{if(!isDestroyed())main.evaluateJavascript(msg,null);});
   });
  }
  @JavascriptInterface public void play(String url,boolean embed,boolean ads,int seconds,int rid,int source,int pos,String meta){runOnUiThread(()->open(url,embed,ads,seconds,rid,source,pos,meta));}
  @JavascriptInterface public void browse(String u){runOnUiThread(()->external(u));}
  @JavascriptInterface public void finishApp(){runOnUiThread(()->finish());}
  @JavascriptInterface public boolean hasOfficialApp(){return openAnixart(null);}
  @JavascriptInterface public boolean authorize(String url){return openAnixart(url);}
  @JavascriptInterface public void downloadMagnet(String u,String name,boolean select){
   if(u.length()<4096&&TorrentCatalog.HASH.matcher(u).find())runOnUiThread(()->startTorrent(u,name,select));
  }
  @JavascriptInterface public boolean downloading(){return active;}
  @JavascriptInterface public String downloadName(){return transferName;}
  @JavascriptInterface public String status(){return download;}
  @JavascriptInterface public void cancel(){stop=true;}
  @JavascriptInterface public void pick(){runOnUiThread(()->startActivityForResult(new Intent(Intent.ACTION_OPEN_DOCUMENT).setType("*/*").addCategory(Intent.CATEGORY_OPENABLE),30));}
  @JavascriptInterface public void torrent(String u){runOnUiThread(()->confirm(u));}
 }
 synchronized String visitToken(int owner)throws IOException{
  if(owner<=0||owner!=uid||token.isEmpty())throw new IOException();
  return token;
 }
 JSONObject visitRequest(int owner,String path)throws Exception{
  String url=API+path+"?token="+enc(visitToken(owner));
  JSONObject data=new JSONObject(new String(request(url,null,false),"UTF-8"));
  if(data.optInt("code",-1)!=0)throw new IOException();
  return data;
 }
 boolean recorded(int owner,int id,int src,int pos)throws Exception{
  JSONArray rows=visitRequest(owner,"history/0").getJSONArray("content");
  for(int i=0;i<rows.length();i++){
   JSONObject row=rows.getJSONObject(i),release=row.optJSONObject("release");
   if(release==null)release=row;
   if(release.optInt("id")!=id)continue;
   JSONObject e=release.optJSONObject("last_view_episode");
   if(e==null)e=row.optJSONObject("last_view_episode");
   if(e==null)e=row.optJSONObject("episode");
   if(e==null)e=row;
   JSONObject provider=e.optJSONObject("source");
   int source=provider==null?e.optInt("sourceId"):provider.optInt("id",e.optInt("sourceId"));
   return e.optInt("position")==pos&&(source==0||source==src);
  }
  return false;
 }
 JSONObject recordVisit(JSONObject j)throws Exception{
  int owner=j.getInt("owner"),id=j.getInt("id"),src=j.getInt("src"),pos=j.getInt("pos");
  if(id<=0||src<=0||pos<=0)throw new IOException();
  if(!j.optBoolean("checkFirst")||!recorded(owner,id,src,pos)){
   visitRequest(owner,"history/add/"+id+"/"+src+"/"+pos);
   if(!recorded(owner,id,src,pos))throw new IOException();
  }
  return new JSONObject().put("confirmed",true);
 }
 Object run(String path,String data)throws Exception{
  JSONObject j=new JSONObject(data);
  if(path.equals("linkFile")){
   File f=new File(folder(),j.getString("file"));
   if(!f.isFile()||!f.getCanonicalPath().equals(f.getAbsolutePath())||!f.getCanonicalPath().startsWith(folder().getCanonicalPath()+"/"))throw new IOException();
   if(j.getInt("id")<1||j.getInt("src")<1||j.getInt("pos")<1)throw new IOException();
   prefs.edit().putString("episode."+f.getCanonicalPath(),j.toString()).apply();
   return new JSONObject();
  }
  if(path.equals("postComment")){
   int owner=j.getInt("owner"),id=j.getInt("release");
   String message=j.getString("message").trim();
   if(id<=0||message.isEmpty()||message.length()>2000)throw new IOException();
   JSONObject body=new JSONObject().put("message",message).put("spoiler",j.optBoolean("spoiler"));
   if(j.optInt("parent")>0&&j.optInt("target")>0)
    body.put("parentCommentId",j.getInt("parent")).put("replyToProfileId",j.getInt("target"));
   String endpoint=API+"release/comment/add/"+id+"?token="+enc(visitToken(owner));
   JSONObject result=new JSONObject(new String(request(endpoint,body.toString(),false),"UTF-8"));
   if(owner!=uid)throw new IOException();
   return new JSONObject().put("code",result.getInt("code")).put("comment",result.optJSONObject("comment"));
  }
  if(path.startsWith("release/comment/add/"))throw new IOException();
  if(path.matches("release/comment/replies/[0-9]+/[0-9]+[?]sort=0"))return api(path,"{}",false);
  if(path.equals("recordVisit"))return recordVisit(j);
  if(path.equals("files")){
   try{org.libtorrent4j.AddTorrentParams.parseMagnetUri("magnet:?xt=urn:btih:0123456789012345678901234567890123456789").getInfoHashes().getBest();}
   catch(LinkageError e){download=lang("Torrent moduli ochilmadi","Torrent module unavailable","Модуль торрентов недоступен");}
   JSONArray a=new JSONArray();list(folder(),a);return a;}
  if(path.equals("export")||path.equals("offline")){
   File f=new File(folder(),j.getString("file"));
   if((active&&path.equals("export"))||!f.getCanonicalPath().startsWith(folder().getCanonicalPath()+"/")||!f.isFile())throw new IOException();
   if(path.equals("offline")){
    if(!f.getAbsolutePath().equals(f.getCanonicalPath()))throw new IOException();
    runOnUiThread(()->playOffline(f));return j;
   }
   chosen=f;
   runOnUiThread(()->startActivityForResult(new Intent(Intent.ACTION_CREATE_DOCUMENT).setType("application/octet-stream").putExtra(Intent.EXTRA_TITLE,f.getName()),31));
   return j;
  }
  if(path.equals("logout")){synchronized(this){token="";uid=0;}prefs.edit().remove("session").apply();return j;}
  if(path.equals("signin")){login(api("auth/signIn","login="+enc(j.getString("user"))+"&password="+enc(j.getString("password")),true));return new JSONObject().put("uid",uid);}
  if(path.equals("qr")){
   JSONObject row=api("auth/qr/create","device=Animelab%20Android",true);
   String url="https://anixart-app.com/sign-in/qr?key="+enc(row.getString("key"));
   BitMatrix bits=new MultiFormatWriter().encode(url,BarcodeFormat.QR_CODE,480,480);
   Bitmap bmp=Bitmap.createBitmap(480,480,Bitmap.Config.ARGB_8888);
   for(int x=0;x<480;x++)for(int y=0;y<480;y++)bmp.setPixel(x,y,bits.get(x,y)?Color.BLACK:Color.WHITE);
   ByteArrayOutputStream out=new ByteArrayOutputStream();bmp.compress(Bitmap.CompressFormat.PNG,100,out);
   return row.put("image",Base64.encodeToString(out.toByteArray(),2)).put("url",url);
  }
  if(path.equals("poll")){JSONObject row=api("auth/qr/status","key="+enc(j.getString("key"))+"&secret="+enc(j.getString("secret")),true);if(row.optInt("status")==2&&uid==0)login(row);return new JSONObject().put("status",row.getInt("status"));}
  if(path.equals("torrentSearch"))return searchTorrents(j);
  if(path.equals("sources"))return sources(j);
  if(path.equals("weekly")){
   String date=j.optString("date","");
   if(!date.isEmpty()&&!date.matches("[0-9]{4}-[0-9]{2}-[0-9]{2}"))throw new IOException();
   return new JSONObject().put("text",new String(request("https://www.animetrending.com/charts/top-anime"+(date.isEmpty()?"":"/"+date),null,false),"UTF-8"));
  }
  if(path.equals("trends")){
   String num=j.getString("season");if(!num.matches("[0-9]{4}/(spring|summer|winter|fall)"))throw new IOException();
   return new JSONObject().put("text",new String(request("https://www.animetrending.com/anime/archive/"+num,null,false),"UTF-8"));
  }
  if(path.startsWith("auth"))throw new IOException();
  JSONObject r=api(path,j.length()==0?null:data,false);r.remove("profileToken");return r;
 }
 JSONObject searchTorrents(JSONObject j)throws Exception{
  String query=j.getString("query").trim();
  if(query.length()<2||query.length()>200)throw new IOException();
  boolean nyaa=j.getBoolean("nyaa");
  if(j.optBoolean("nnm")){
   String base="https://nnmclub.to/forum/";
   byte[] data=request(base+"tracker.php?nm="+URLEncoder.encode(query,"windows-1251").replace("+","%20"),null,false);
   JSONArray rows=new JSONArray();
   for(TorrentCatalog.Item item:TorrentCatalog.nnm(data,path->request(base+path,null,false),j.optString("year"))){
    rows.put(new JSONObject().put("height",HdSource.studioHD(item.title)).put("title",item.title).put("magnet",item.magnet).put("size",item.size).put("seeds",item.seeds));
   }
   return new JSONObject().put("host","nnmclub.to").put("items",rows);
  }
  String path="/search/0/10/000/0/"+enc(query);
  String[] hosts=nyaa?new String[]{"nyaa.si"}:new String[]{"rutor.info","rutor.org"};
  for(String host:hosts){
   try{
    String url="https://"+host+(nyaa?"/?f=0&c=1_0&q="+enc(query):path);
    JSONArray results=new JSONArray();
    for(TorrentCatalog.Item i:TorrentCatalog.parse(request(url,null,false),nyaa)){
     int height=HdSource.studioHD(i.title);if(height==0)continue;
     results.put(new JSONObject().put("height",height).put("title",i.title).put("magnet",i.magnet).put("size",i.size).put("seeds",i.seeds));
     if(results.length()>=30)break;
    }
    return new JSONObject().put("host",host).put("items",results);
   }catch(IOException ex){if(host.equals(hosts[hosts.length-1]))throw ex;}
  }
  throw new IOException();
 }
 void startTorrent(String u,String name,boolean select){
  if(active){Toast.makeText(this,lang("Avvalgi yuklash tugamagan","Download in progress","Загрузка уже идёт"),Toast.LENGTH_SHORT).show();return;}
  active=true;stop=false;download="…";transferName=name;
  main.evaluateJavascript("if(route.f===downloads)render();else go(downloads)",null);
  pool.execute(()->transfer(u,select));
 }
 Object sources(JSONObject j)throws Exception{
  boolean jam=j.getBoolean("jam");String host=jam?"jam-club.tv":"tr.anidub.com",base="https://"+host;
  String link=j.optString("url","");
  if(!link.isEmpty()&&(!link.startsWith(base+"/")||!link.endsWith(".html")))throw new IOException();
  String url=link.isEmpty()?base+"/index.php?do=search&subaction=search&story="+enc(j.getString("q")):link;
  Document doc=Jsoup.parse(new String(request(url,null,false),"UTF-8"),base);
  JSONArray list=new JSONArray();JSONObject result=new JSONObject().put("items",list);
  if(link.isEmpty()){
   for(Element el:doc.select(jam?"a.jamclub-item__title":"h2 a[href]")){
    String u=el.absUrl("href");if(u.startsWith(base+"/")&&u.endsWith(".html"))list.put(new JSONObject().put("title",el.text()).put("url",u));
   }
  }else{
   Element info=doc.selectFirst(jam?"li:contains(В переводе:)":"b:containsOwn(Озвучивание) + span");
   if(info!=null)result.put("voices",info.text().replace("В переводе:","").trim());
   java.util.HashSet<String> seen=new java.util.HashSet<>();if(!jam&&info!=null&&HdSource.STUDIO.matcher(info.text()).find())for(Element a:doc.select("a[href^=/engine/download.php?id=]")){
    String u=a.absUrl("href");if(u.startsWith(base+"/")&&seen.add(u))list.put(u);
   }
  }
  return result;
 }
 void external(String u){
  if(!u.startsWith("https://")&&!u.startsWith("magnet:?"))return;
  try{startActivity(new Intent(Intent.ACTION_VIEW,Uri.parse(u)).addCategory(Intent.CATEGORY_BROWSABLE));}catch(Exception ignored){}
 }
 void confirm(String u){
  if(active||!(u.startsWith("magnet:?xt=urn:bt")||u.startsWith("https://")||u.startsWith("content://")))return;
  AlertDialog.Builder b=new AlertDialog.Builder(this).setTitle("BitTorrent").setMessage(lang("P2P tarmog‘ida IP manzilingiz ko‘rinadi va fayl bo‘laklari ulashiladi. Faqat ruxsat etilgan fayllarni yuklang. Ilovani ochiq qoldiring.","Peers see your IP and receive file pieces. Only download authorized content. Keep this app open.","Участники видят ваш IP и получают части файла. Скачивайте разрешённые файлы. Не закрывайте приложение."))
   .setPositiveButton(lang("Yuklash","Download","Скачать"),(d,x)->{startTorrent(u,"",false);})
   .setNegativeButton(android.R.string.cancel,null);
  if(!u.startsWith("content:"))b.setNeutralButton(lang("Tashqarida","External","Внешнее"),(d,x)->external(u));b.show();
 }
 File folder(){return new File(getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS),"Animelab");}
 boolean openAnixart(String link){
  if(link!=null&&!link.startsWith("https://anixart-app.com/sign-in/qr?key="))return false;
  String[] packages={"com.swiftsoft.anixartd","com.swiftsoft.anixartx"};
  String[] fingerprints={"39B48A596669855F30ACFCC1BAF4D798D21A9B19BBF2AF3EA5EA10D3E50C55AF","5552AD157D9C37CE923C1EEE824593887B6F2178E61A71BCE775E98FD43E0DAD"};
  for(int i=0;i<packages.length;i++)try{
   byte[] sig=new java.math.BigInteger(fingerprints[i],16).toByteArray();
   if(!getPackageManager().hasSigningCertificate(packages[i],sig,android.content.pm.PackageManager.CERT_INPUT_SHA256))continue;
   if(link==null)return true;
   startActivity(new Intent(Intent.ACTION_VIEW,Uri.parse(link)).setPackage(packages[i]));
   return true;
  }catch(Exception ignored){}
  return false;
 }
 VideoView offline;
 void playOffline(File f){
  if(offline!=null||player!=null||!f.isFile())return;
  offline=new VideoView(this);
  FrameLayout wrap=new FrameLayout(this);wrap.setBackgroundColor(Color.BLACK);root.addView(wrap);
  wrap.addView(offline,new FrameLayout.LayoutParams(-1,-1,Gravity.CENTER));
  wrap.addView(action("‹ "+lang("Orqaga","Back","Назад"),v->closeOffline()));
  MediaController controls=new MediaController(this);controls.setAnchorView(offline);offline.setMediaController(controls);
  offline.setOnErrorListener((v,a,b)->{closeOffline();Toast.makeText(this,lang("Format ochilmadi. Faylni eksport qiling.","Unsupported format. Export the file.","Формат не поддерживается. Экспортируйте файл."),Toast.LENGTH_LONG).show();return true;});
  String meta=prefs.getString("episode."+f.getAbsolutePath(),null);
  offline.setOnPreparedListener(mp->{
   java.util.ArrayList<Integer> tracks=new java.util.ArrayList<>();
   java.util.ArrayList<String> names=new java.util.ArrayList<>();
   android.media.MediaPlayer.TrackInfo[] list=mp.getTrackInfo();
   for(int i=0;i<list.length;i++)if(list[i].getTrackType()==android.media.MediaPlayer.TrackInfo.MEDIA_TRACK_TYPE_AUDIO){
    tracks.add(i);names.add((tracks.size())+" · "+list[i].getLanguage());
   }
   if(tracks.size()>1)wrap.addView(action("♫",v->new AlertDialog.Builder(this).setTitle(lang("Ovoz","Audio","Аудио")).setItems(names.toArray(new String[0]),(d,k)->{
    try{mp.selectTrack(tracks.get(k));}catch(Exception ignored){}
   }).show()),new FrameLayout.LayoutParams(-2,-2,Gravity.TOP|Gravity.END));
   if(meta==null)return;
   VideoView view=offline;
   view.postDelayed(new Runnable(){
    public void run(){
     if(view!=offline)return;
     if(view.isPlaying()&&view.getCurrentPosition()>=2000){
      main.evaluateJavascript("((x)=>remember(x.id,x.src,x.pos,x))(JSON.parse("+JSONObject.quote(meta)+"))",null);
     }else view.postDelayed(this,750);
    }
   },2000);
  });
  offline.setVideoPath(f.getAbsolutePath());offline.start();
 }
 void closeOffline(){
  if(offline==null)return;
  VideoView v=offline;offline=null;v.stopPlayback();root.removeView((View)v.getParent());
 }
 Priority[] chooseFiles(TorrentInfo info)throws Exception{
  java.util.ArrayList<String> names=new java.util.ArrayList<>();
  java.util.ArrayList<Integer> indexes=new java.util.ArrayList<>();
  for(int i=0;i<info.numFiles();i++){
   String path=info.files().filePath(i);
   if(path.matches("(?i).+\\.(mp4|webm|mkv|avi|mov|m4v|ts|ass|srt|mka|aac|ac3|flac|mp3|vtt)")){
    names.add(path);indexes.add(i);
   }
  }
  if(names.isEmpty())throw new IOException();
  boolean[] checked=new boolean[names.size()];
  CountDownLatch ready=new CountDownLatch(1);
  boolean[] ok={false};
  runOnUiThread(()->{
   if(isDestroyed()||stop){ready.countDown();return;}
   AlertDialog dialog=new AlertDialog.Builder(this).setTitle(lang("Qismlarni tanlang","Select files","Выберите файлы"))
    .setMultiChoiceItems(names.toArray(new String[0]),checked,(d,i,c)->checked[i]=c)
    .setNeutralButton(lang("Barchasi","All","Все"),null)
    .setPositiveButton(lang("Yuklash","Download","Скачать"),(d,i)->ok[0]=true)
    .setNegativeButton(android.R.string.cancel,null).create();
   dialog.setOnDismissListener(d->ready.countDown());dialog.show();
   dialog.getButton(-3).setOnClickListener(v->{boolean all=true;for(boolean x:checked)all&=x;
    for(int k=0;k<checked.length;k++){checked[k]=!all;dialog.getListView().setItemChecked(k,!all);}
   });
  });
  while(!ready.await(1,TimeUnit.SECONDS))if(stop||isDestroyed())return null;
  if(!ok[0])return null;
  Priority[] result=new Priority[info.numFiles()];java.util.Arrays.fill(result,Priority.IGNORE);
  int count=0;
  for(int k=0;k<checked.length;k++)if(checked[k]){result[indexes.get(k)]=Priority.DEFAULT;count++;}
  return count>0?result:null;
 }
 void transfer(String u,boolean select){
  SessionManager sm=null;
  try{
   File dir=folder();dir.mkdirs();
   TorrentInfo info=u.startsWith("magnet:")?null:new TorrentInfo(u.startsWith("content:")?read(getContentResolver().openInputStream(Uri.parse(u))):request(u,null,false));
   Sha1Hash hash=info==null?AddTorrentParams.parseMagnetUri(u).getInfoHashes().getBest():info.infoHash();
   sm=new SessionManager();sm.start();
   if(select){
    download=lang("Fayllar ro‘yxati olinmoqda…","Fetching metadata…","Получение списка файлов…");
    byte[] data=sm.fetchMagnet(u,60,getCacheDir());
    if(data==null||stop)throw new IOException();
    info=new TorrentInfo(data);
    download=lang("Qismlarni tanlang","Select files","Выберите файлы");
    Priority[] priorities=chooseFiles(info);
    if(priorities==null||stop){download="⏸";return;}
    sm.download(info,dir,null,priorities,null,new org.libtorrent4j.swig.torrent_flags_t());
   }else if(info!=null)sm.download(info,dir);else sm.download(u,dir,new org.libtorrent4j.swig.torrent_flags_t());
   for(int i=0;!stop;i++){
    Thread.sleep(1000);TorrentHandle h=sm.find(hash);
    if(h==null||!h.isValid()){if(i>45)throw new IOException();continue;}
    TorrentStatus s=h.status();download=(!s.hasMetadata()?"Magnet…":(int)(s.progress()*100)+"%")+" · "+s.downloadRate()/1024+" KB/s · "+s.numPeers()+" peers";
    if(s.isFinished()||s.isSeeding()){download="✓ 100%";break;}
   }
   if(stop)download="⏸";
  }catch(Throwable ex){download=lang("Yuklanmadi","Download failed","Ошибка загрузки");}
  finally{if(sm!=null)try{sm.stop();}catch(Throwable ignored){}active=false;}
 }
 File chosen;
 void list(File dir,JSONArray a)throws Exception{
  File[] files=dir.listFiles();if(files==null)return;
  for(File f:files){
   if(!f.getCanonicalPath().startsWith(folder().getCanonicalPath()+"/")||!f.getCanonicalPath().equals(f.getAbsolutePath()))continue;
   if(f.isDirectory())list(f,a);else if(f.isFile()&&!f.getName().startsWith("."))a.put(f.getAbsolutePath().substring(folder().getAbsolutePath().length()+1));
  }
 }
 protected void onActivityResult(int code,int result,Intent d){
  super.onActivityResult(code,result,d);if(result!=RESULT_OK||d==null||d.getData()==null)return;
  if(code==32)importVideo(d.getData());
  if(code==30)confirm(d.getData().toString());
  if(code==31&&chosen!=null){
   File f=chosen;pool.execute(()->{boolean ok=false;try(InputStream i=new FileInputStream(f);OutputStream o=getContentResolver().openOutputStream(d.getData())){
    int n;byte[] buf=new byte[65536];while((n=i.read(buf))!=-1)o.write(buf,0,n);ok=true;
   }catch(Exception ignored){}final String msg=ok?"✓":"×";runOnUiThread(()->Toast.makeText(this,msg,Toast.LENGTH_LONG).show());});
  }
 }
 Button action(String title,View.OnClickListener a){Button b=new Button(this);b.setText(title);b.setTextSize(12);b.setAllCaps(false);b.setOnClickListener(a);b.setMinimumWidth(0);b.setMinWidth(0);return b;}
 void open(String url,boolean embed,boolean ads,int seconds,int rid,int source,int pos,String meta){
  if(!url.startsWith("https://")||player!=null)return;
  screen=new LinearLayout(this);screen.setOrientation(LinearLayout.VERTICAL);screen.setBackgroundColor(Color.BLACK);root.addView(screen);
  LinearLayout bar=new LinearLayout(this);screen.addView(bar);player=web();applyTheme();screen.addView(player,new LinearLayout.LayoutParams(-1,0,1));
  bar.addView(action("‹ "+lang("Orqaga","Back","Назад"),v->close()));
  bar.addView(action("+"+seconds+" s",v->skip(seconds)));
  bar.addView(action("↗",v->external(url)));
  bar.addView(action("⛶",v->setRequestedOrientation(getResources().getConfiguration().orientation==1?0:1)));
  java.util.concurrent.atomic.AtomicReference<String> media=new java.util.concurrent.atomic.AtomicReference<>();
  boolean[] sent={false};
  if(rid>0&&meta.startsWith("{")){
   Button save=action("↓ HD",v->{
    String video=media.get();
    if(!sent[0]||video==null){
     Toast.makeText(this,lang("Avval HD videoni yoqing. Manba yuklashni qo‘llamasligi mumkin.","Play HD first. This source may not support downloads.","Запустите HD. Источник может не поддерживать скачивание."),Toast.LENGTH_LONG).show();return;
    }
    if(active){Toast.makeText(this,lang("Yuklash davom etmoqda","Download in progress","Загрузка идёт"),Toast.LENGTH_SHORT).show();return;}
    try{
     JSONObject visit=new JSONObject(meta);
     String name=visit.getString("title_ru")+" · "+visit.optString("voice")+" · "+rid+"-"+source;
     JSONArray items=new JSONArray().put(new JSONObject().put("url",video).put("pos",pos).put("visit",visit));
     close();new Bridge().batch(name,items.toString());
    }catch(Exception ignored){}
   });
   bar.addView(save);
  }
  player.setWebChromeClient(new WebChromeClient(){
   public void onShowCustomView(View v,CustomViewCallback c){if(full!=null){c.onCustomViewHidden();return;}full=v;callback=c;root.addView(v);}
   public void onHideCustomView(){unfull();}
  });
  player.setWebViewClient(new WebViewClient(){
   public boolean shouldOverrideUrlLoading(WebView w,WebResourceRequest r){return !"https".equals(r.getUrl().getScheme())||(r.isForMainFrame()&&!Uri.parse(url).getHost().equals(r.getUrl().getHost()));}
   public WebResourceResponse shouldInterceptRequest(WebView w,WebResourceRequest r){
    Uri x=r.getUrl();String h=x.getHost();if(h==null)return null;
    if(AdRules.block(h,x.getPath(),x.getQuery()))return ads&&!r.isForMainFrame()?blank():null;
    String path=x.getPath();
    if(meta.startsWith("{")&&"https".equals(x.getScheme())&&path!=null&&path.matches("(?i).*\\.(m3u8|mp4|webm|m4v)")){
     if(path.matches("(?i).*(master|multi|index)\\.m3u8"))media.set(x.toString());
     else media.updateAndGet(old->old!=null&&old.matches("(?i).*(master|multi|index)\\.m3u8.*")?old:x.toString());
    }
    return null;
   }
   public void onPageFinished(WebView w,String u){
    w.evaluateJavascript("document.querySelector('[data-player-anime-id]')?.scrollIntoView({block:'center'})",null);
   }
  });
  player.setKeepScreenOn(true);
  try{
   if(WebViewFeature.isFeatureSupported(WebViewFeature.DOCUMENT_START_SCRIPT)){
    String js=new String(read(getAssets().open("media.js")),"UTF-8").replace("BLOCKADS",Boolean.toString(ads));
    if(rid>0&&pos>0&&WebViewFeature.isFeatureSupported(WebViewFeature.WEB_MESSAGE_LISTENER)){

     String event=java.util.UUID.randomUUID().toString();
     js=js.replace("AL_PLAY_EVENT",event);
     WebViewCompat.addWebMessageListener(player,"ALPlayed",java.util.Collections.singleton("*"),(w,m,origin,top,reply)->{
      if(player==w&&!sent[0]&&"https".equals(origin.getScheme())&&event.equals(m.getData())){sent[0]=true;main.evaluateJavascript("remember("+rid+","+source+","+pos+")",null);}
     });
    }
    WebViewCompat.addDocumentStartJavaScript(player,js,java.util.Collections.singleton("*"));
   }
  }catch(Exception|LinkageError ignored){}
  if(embed){
   String html="<!doctype html><meta name=viewport content='width=device-width,initial-scale=1'><style>body,iframe{border:0;margin:0;background:#000;width:100vw;height:100vh}</style><iframe allowfullscreen allow='autoplay; fullscreen; picture-in-picture' src=\""+android.text.TextUtils.htmlEncode(url)+"\"></iframe>";
   player.loadDataWithBaseURL("https://player.animelab.invalid/",html,"text/html","utf-8",null);
  }else player.loadUrl(url);
 }
 void skip(int s){
  if(player==null)return;
  player.evaluateJavascript("(()=>{if(window.animelabSkip){window.animelabSkip("+s+");return true}let v=document.querySelector('video');if(!v)return false;v.currentTime+="+s+";return true})()",r->{if(!"true".equals(r))Toast.makeText(this,lang("Bu pleyerda o‘tkazish imkoni yo‘q","Skip unavailable in this player","Перемотка недоступна"),0).show();});
 }
 void unfull(){if(full!=null){root.removeView(full);full=null;callback.onCustomViewHidden();}}
 void close(){if(player!=null){unfull();root.removeView(screen);screen.removeView(player);player.destroy();player=null;applyTheme();setRequestedOrientation(-1);}}
 @Override public void onBackPressed(){if(offline!=null)closeOffline();else if(full!=null)unfull();else if(player!=null)close();else main.evaluateJavascript("back()",null);}
 protected void onPause(){if(offline!=null)offline.pause();if(player!=null)player.onPause();super.onPause();}
 protected void onResume(){super.onResume();applyTheme();main.evaluateJavascript("window.syncHistory?.()",null);if(player!=null)player.onResume();}
 protected void onDestroy(){stop=true;closeOffline();close();root.removeCallbacks(tick);pool.shutdownNow();main.destroy();super.onDestroy();}
}
