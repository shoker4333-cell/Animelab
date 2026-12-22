package app.animelab.mobile;

import java.io.*;
import java.net.*;
import java.util.*;
import java.util.regex.*;

final class HdSource {
 static final Pattern STUDIO=Pattern.compile("(?iu)(?<![\\p{L}\\d])(?:дубляжная|dublyazhnaya|dublyajnaya|dubliajnaia)(?![\\p{L}\\d])");
 static final Pattern HEIGHT=Pattern.compile("(?i)(?:^|[^0-9])(720|1080|1440|2160|4320)p(?:[^0-9]|$)");
 static int studioHD(String label){
  if(!STUDIO.matcher(label).find())return 0;
  Matcher m=HEIGHT.matcher(label);
  return m.find()?Integer.parseInt(m.group(1)):0;
 }
 static int resolution(String line){
  Matcher m=Pattern.compile("RESOLUTION=(\\d+)x(\\d+)").matcher(line);
  return m.find()?Integer.parseInt(m.group(2)):0;
 }
 static URL best(URL base,String text)throws Exception{
  int max=0,level=0;URL chosen=null;
  for(String line:text.split("\\r?\\n")){
   line=line.trim();
   if(line.startsWith("#EXT-X-STREAM-INF:"))level=resolution(line);
   else if(!line.isEmpty()&&!line.startsWith("#")){
    if(level>=720&&level>max){max=level;chosen=new URL(base,line);}
    level=0;
   }
  }
  if(chosen==null&&text.contains("#EXT-X-STREAM-INF:"))throw new IOException("HD");
  return chosen;
 }
 static List<URL> segments(URL base,String text)throws Exception{
  if(!text.trim().startsWith("#EXTM3U")||!text.contains("#EXT-X-ENDLIST")||
    text.contains("#EXT-X-KEY")||text.contains("#EXT-X-MAP")||text.contains("#EXT-X-BYTERANGE")||
    text.contains("#EXT-X-DISCONTINUITY"))throw new IOException("Unsupported playlist");
  List<URL> parts=new ArrayList<>();
  for(String line:text.split("\\r?\\n")){
   line=line.trim();
   if(!line.isEmpty()&&!line.startsWith("#"))parts.add(new URL(base,line));
  }
  if(parts.isEmpty()||parts.size()>12000)throw new IOException();
  return parts;
 }
}
