import Foundation
import Combine

typealias Row = [String:Any]
extension Dictionary where Key == String, Value == Any {
    func string(_ key:String) -> String { (self[key] as? String) ?? (self[key] as? NSNumber)?.stringValue ?? "" }
    func number(_ key:String) -> Int { Int(string(key)) ?? 0 }
    func rows(_ key:String) -> [Row] { (self[key] as? [Any] ?? []).compactMap { $0 as? Row } }
}
struct Show: Identifiable, Codable {
    let id:Int
    let title, original, image, year, genres, summary:String
    let count:Int
    let grade:Double
    init?(_ r:Row) {
        id = r.number("id")
        original = r.string("title_original")
        title = r.string("title_ru").isEmpty ? original : r.string("title_ru")
        guard id > 0, !title.isEmpty else { return nil }
        image = r.string("image")
        year = r.string("year")
        genres = r.string("genres")
        summary = r.string("description").replacingOccurrences(of:"<[^>]+>", with:" ", options:.regularExpression)
        count = max(r.number("episodes_released"), r.number("episodes_total"))
        grade = Double(r.string("grade")) ?? 0
    }
    var info:String { [year, count > 0 ? L("\(count) qism", "\(count) ep.", "\(count) эп.") : "", String(genres.split(separator:",").first ?? "")].filter{!$0.isEmpty}.joined(separator:"  ·  ") }
}
struct Banner:Identifiable {
    let id:Int
    let title, image, description:String
    init?(_ r:Row) {
        id = r.number("action")
        guard r.number("type") == 1, id > 0 else { return nil }
        title = r.string("title")
        image = r.string("image")
        description = r.string("description")
    }
}
struct Option:Identifiable {
    let id:Int
    let name:String
    let count:Int
    let downloadAllowed:Bool
    init?(_ r:Row) {
        id = r.number("id")
        name = r.string("name")
        downloadAllowed = r["is_download_disabled"] as? Bool == false
        count = r.number("episodes_count")
        if id < 1 || name.isEmpty { return nil }
    }
}
struct Episode: Identifiable {
    let id:Int
    let url:URL
    let downloadAllowed:Bool
    let embedded:Bool
    let name:String
    init?(_ r:Row) {
        id = r.number("position")
        name = r.string("name")
        guard let link = URL(string:r.string("url")), link.scheme == "https", link.host != nil, link.user == nil else { return nil }
        url = link
        downloadAllowed = r["is_download_disabled"] as? Bool != true
        embedded = r["iframe"] as? Bool ?? true
    }
}
struct Visit:Codable,Identifiable {
    var id:Int { show.id }
    let show:Show
    let voice, source, episode:Int
}
struct ServiceError:LocalizedError {
    let errorDescription:String?
    init(_ text:String) { errorDescription = text }
}
enum API {
    static func request(_ path:String, _ body:Row? = nil) async throws -> Row {
        #if TESTING
        print(path)
        #endif
        var req = URLRequest(url:URL(string:"https://api-s.anixsekai.com/"+path)!,timeoutInterval:20)
        req.setValue("Animelab/1.19 (unofficial; Apple)",forHTTPHeaderField:"User-Agent")
        if let body {
            req.httpMethod = "POST"
            req.setValue("application/json",forHTTPHeaderField:"Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject:body)
        }
        let (data,res) = try await URLSession.shared.data(for:req)
        try Task.checkCancellation()
        guard (res as? HTTPURLResponse)?.statusCode == 200,
              let json = try JSONSerialization.jsonObject(with:data) as? Row else {
            #if TESTING
            print((res as? HTTPURLResponse)?.statusCode ?? 0,String(decoding:data.prefix(120),as:UTF8.self))
            #endif
            throw ServiceError(L("Anixart javob bermadi. Keyinroq qayta urining.", "Anixart is unavailable. Try later.", "Anixart не отвечает. Повторите позже."))
        }
        if json.number("code") == 1 && (path.hasPrefix("collection/all/profile/") || path.hasPrefix("profile/list/all/")) && json.rows("content").isEmpty {
            return ["code":0,"content":[Row](),"total_count":0]
        }
        guard json.number("code") == 0 else {throw ServiceError(L("Bu ma’lumotni ochib bo‘lmadi.", "Could not open data.", "Не удалось открыть данные."))}
        return json
    }
    static func load(_ query:String, page:Int) async throws -> ([Show], Bool) {
        let data = try await request(query.isEmpty ? "discover/watching/\(page)" : "search/releases/\(page)",
                                     query.isEmpty ? [:] : ["query":query,"searchBy":0])
        let items = data.rows("content").compactMap(Show.init)
        return (items, !items.isEmpty && (page+1 < data.number("total_page_count") || page*25+items.count < data.number("total_count")))
    }
    static func banners() async throws -> [Banner] {
        try await request("discover/interesting", [:]).rows("content").compactMap(Banner.init)
    }
    static func show(_ id:Int) async throws -> Show {
        guard let item = Show(try await request("release/\(id)")["release"] as? Row ?? [:]), item.id == id else {
            throw ServiceError(L("Anime topilmadi.", "Anime not found.", "Аниме не найдено."))
        }
        return item
    }
    static func options(_ path:String, _ key:String) async throws -> [Option] {
        try await request("episode/"+path).rows(key).compactMap(Option.init)
    }
    static func episodes(_ id:Int,_ voice:Int,_ source:Int) async throws -> [Episode] {
        try await request("episode/\(id)/\(voice)/\(source)").rows("episodes").compactMap(Episode.init).sorted{$0.id < $1.id}
    }
}
@MainActor final class Library: ObservableObject {
    private let storage:UserDefaults
    @Published var saved:[Show] { didSet { storage.set(try? JSONEncoder().encode(saved), forKey:"saved") } }
    @Published var visits:[Visit] { didSet { storage.set(try? JSONEncoder().encode(visits), forKey:"visits") } }
    init(_ storage:UserDefaults = .standard) {
        self.storage = storage
        saved = (try? JSONDecoder().decode([Show].self,from:storage.data(forKey:"saved") ?? Data())) ?? []
        visits = (try? JSONDecoder().decode([Visit].self,from:storage.data(forKey:"visits") ?? Data())) ?? []
    }
    func contains(_ id:Int) -> Bool { saved.contains{$0.id == id} }
    func toggle(_ show:Show) {
        if contains(show.id) { saved.removeAll{$0.id == show.id} } else { saved.insert(show,at:0) }
    }
    func remember(_ v:Visit) { visits = [v] + visits.filter{$0.id != v.id}.prefix(199) }
}

/// The interface preference is separate from the server's content language.
func L(_ uz:String, _ en:String, _ ru:String) -> String {
    switch UserDefaults.standard.string(forKey:"interfaceLanguage") {
    case "en": return en
    case "ru": return ru
    default: return uz
    }
}
