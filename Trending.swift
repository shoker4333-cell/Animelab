import Foundation

struct Trend:Identifiable {
    let id:Int
    let name,romaji,image:String
    let rank,peak,weeks:Int
    init?(_ row:Row) {
        id = row.number("id")
        name = row.string("name")
        romaji = (row["other_languages"] as? Row)?.string("ja-rm") ?? ""
        image = (row["images"] as? Row)?.string("medium") ?? ""
        rank = row.number("entryPosition")
        peak = row.number("entryPeak")
        weeks = row.number("entryWeeksAtTopTen")
        guard id > 0, rank > 0, !name.isEmpty else {return nil}
    }
    var terms:[String] {
        var seen = Set<String>()
        return [romaji,name].flatMap { title -> [String] in
            let plain = title.replacingOccurrences(of:"(?i)\\s+(s|season\\s*)[0-9]+.*$",with:"",options:.regularExpression)
            let compact = plain.replacingOccurrences(of:"(?i)([a-z])([0-9])",with:"$1 $2",options:.regularExpression)
            let short = compact.components(separatedBy:" ").prefix(3).joined(separator:" ")
            return [title,plain,compact,short,String(compact.prefix(while:{$0 != " "}))].filter{$0.count >= 3 || $0 == title}
        }.filter{!$0.isEmpty && seen.insert($0.lowercased()).inserted}
    }
}
enum Archive {
    static var seasons: [String] { ["","winter","spring","summer","fall"] }
    static func url(_ year:Int,_ season:Int)->URL {
        URL(string:"https://www.animetrending.com/anime/archive/\(year)/\(seasons[season])")!
    }
    static func parse(_ html:String,year:Int,season:Int) throws -> [Trend] {
        for part in html.components(separatedBy:"self.__next_f.push(").dropFirst() {
            guard let end = part.range(of:")</script>")?.lowerBound else {continue}
            let chunk = part[..<end]
            guard chunk.contains("entryPosition"),
                  let packet = try? JSONSerialization.jsonObject(with:Data(chunk.utf8)) as? [Any],
                  let text = packet.last as? String,
                  let start = text.firstIndex(of:"["),
                  let payload = try? JSONSerialization.jsonObject(with:Data(text[start...].utf8)) as? [Any],
                  let data = payload.last as? Row, data.number("year") == year,
                  data.string("season") == seasons[season] else { continue }
            var seen = Set<Int>()
            let items = data.rows("anime").compactMap(Trend.init).filter{seen.insert($0.id).inserted}
            if !items.isEmpty {return items}
        }
        throw ServiceError(L("Bu mavsum uchun Anime Trending reytingi topilmadi. Boshqa davrni tanlang.", "No Anime Trending chart for this season. Try another period.", "Нет рейтинга Anime Trending за этот сезон. Выберите другой период."))
    }
    static func load(_ year:Int,_ season:Int) async throws -> [Trend] {
        let request = URLRequest(url:url(year,season),timeoutInterval:22)
        let (data,response) = try await URLSession.shared.data(for:request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw ServiceError(L("Anime Trending arxivi hozir ochilmadi.", "Anime Trending archive unavailable.", "Архив Anime Trending недоступен."))
        }
        return try parse(String(decoding:data,as:UTF8.self),year:year,season:season)
    }
}
