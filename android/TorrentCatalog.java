package app.animelab.mobile;

import org.jsoup.Jsoup;
import org.jsoup.nodes.Element;
import java.util.*;
import java.util.regex.*;

final class TorrentCatalog {
 static final Pattern HASH=Pattern.compile("(?i)^magnet:\\?xt=urn:btih:([0-9a-f]{40})(?:&|$)");
 static final class Item {
  String title,magnet,size;
  int seeds;
 }
 interface Page {byte[] read(String path)throws Exception;}
 static List<Item> nnm(byte[] search,Page page,String year)throws Exception{
  ArrayList<Item> items=new ArrayList<>();
  int checked=0;
  for(Element row:Jsoup.parse(new String(search,"windows-1251")).select("tr.prow1,tr.prow2")){
   Element topic=row.selectFirst("a.topictitle"),size=row.selectFirst("td.gensmall u");
   if(topic==null||size==null||!row.text().contains("Аниме с озвучкой"))continue;
   String path=topic.attr("href"),title=topic.text();
   if(!path.matches("viewtopic\\.php\\?t=[0-9]+")||!HdSource.HEIGHT.matcher(title).find())continue;
   if(year.matches("[0-9]{4}")&&!title.contains(year))continue;
   if(++checked>5)break;
   Element doc=Jsoup.parse(new String(page.read(path),"windows-1251"));
   Element post=doc.selectFirst(".postbody"),link=doc.selectFirst("a[href^=magnet:]");
   if(post==null||link==null||!HdSource.STUDIO.matcher(post.text()).find())continue;
   Matcher hash=HASH.matcher(link.attr("href"));
   if(!hash.find())continue;
   Item item=new Item();
   item.title=title+" · Дубляжная";
   item.magnet="magnet:?xt=urn:btih:"+hash.group(1).toLowerCase(Locale.ROOT);
   item.size=size.parent().ownText();
   Element seeds=row.selectFirst(".seedmed");
   if(seeds!=null&&seeds.text().matches("[0-9]{1,7}"))item.seeds=Integer.parseInt(seeds.text());
   items.add(item);
  }
  return items;
 }
 static List<Item> parse(byte[] bytes,boolean nyaa)throws Exception{
  org.jsoup.nodes.Document doc=Jsoup.parse(new java.io.ByteArrayInputStream(bytes),null,"");
  if(doc.selectFirst(nyaa?"table.torrent-list, .alert, form#search":"#index, form[action*=search], select[name=category]")==null&&doc.selectFirst("a[href^=magnet:]")==null)
   throw new java.io.IOException("Catalog unavailable");
  ArrayList<Item> out=new ArrayList<>();
  Set<String> seen=new HashSet<>();
  for(Element tr:doc.select("tr")){
   Element link=tr.selectFirst("a[href^=magnet:]");
   if(link==null)continue;
   String uri=link.attr("href");
   Matcher hash=HASH.matcher(uri);
   if(!hash.find()||!seen.add(hash.group(1).toLowerCase(Locale.ROOT)))continue;
   Element name=tr.select(nyaa?"a[href^=/view/]":"a[href^=/torrent/]").last();
   org.jsoup.select.Elements cells=tr.select("td");
   if(name==null||name.text().isEmpty()||cells.size()<(nyaa?8:4))continue;
   Item item=new Item();
   item.title=name.text();
   item.size=cells.get(nyaa?3:cells.size()-2).text();
   Element seeds=nyaa?cells.get(5):tr.selectFirst(".green");
   try{item.seeds=Integer.parseInt(seeds.text().replaceAll("[^0-9]",""));}catch(Exception ignored){}
   StringBuilder magnet=new StringBuilder("magnet:?xt=urn:btih:").append(hash.group(1));
   for(String part:uri.split("&"))if(part.length()<512&&part.matches("(?i)tr=(?:udp|https?)(?::|%3a).*")&&magnet.length()<3000)magnet.append('&').append(part);
   item.magnet=magnet.toString();
   out.add(item);
  }
  out.sort(Comparator.comparingInt((Item i)->i.seeds).reversed());
  return out;
 }
}
