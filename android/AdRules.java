package app.animelab.mobile;
import java.util.regex.Pattern;

final class AdRules {
 static final Pattern HOST=Pattern.compile("(?i)(?:^|\\.)(?:doubleclick\\.net|googlesyndication\\.com|adfox\\.ru|adriver\\.ru|adnxs\\.com|videonow\\.ru|adwile\\.com|imasdk\\.googleapis\\.com|yandexadexchange\\.net|pin-?up\\.casino)$");
 static final Pattern PATH=Pattern.compile("(?i)/(?:vast[0-9]*|vmap|pre[-_]?roll|mid[-_]?roll|post[-_]?roll|video[-_]?ads?|ad[-_]?break|instream[-_]?ads?)(?:[./_-]|$)");
 static final Pattern QUERY=Pattern.compile("(?i)(?:^|&)(?:format|output|ad_type)=(?:xml_)?(?:vast[0-9]*|vmap|pre[-_]?roll)(?:&|$)");
 static boolean block(String host,String path,String query){
  return HOST.matcher(host).find() || path!=null&&PATH.matcher(path).find() || query!=null&&QUERY.matcher(query).find();
 }
}
