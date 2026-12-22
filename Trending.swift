import Foundation

struct Trend:Identifiable, Hashable {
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

extension Trend {
    static let mapped:[Int:(Int,String,String)] = [
        1690:(20745,"Ranma1/2 S3","Ранма 1/2: Ремейк 3"),
        1704:(19264,"Magical Girl Raising Project Restart","Проект воспитания девочек-волшебниц: Перезагрузка"),
        1688:(20397,"The Apothecary Diaries S3 P1","Монолог фармацевта 3"),
        1737:(20643,"Firefly Wedding","Свадьба светлячков"),
        1689:(20862,"The Ramparts of Ice S2","Ледяная стена 2"),
        1694:(20684,"Hello, I Am a Witch and My Crush Wants Me to Make a Love Potion!","Я ведьма, которую возлюбленный попросил создать любовное зелье"),
        1691:(20260,"Blue Box S2","Голубая шкатулка 2"),
        1748:(20667,"Dragon Ball Super: Beerus","Драконий жемчуг Супер: Бирус"),
        1693:(20389,"Black Clover S2","Чёрный Клевер 2"),
        1699:(20952,"Magic Knight Rayearth (2026)","Рыцари магии (2026)"),
        1692:(20304,"Even the Student Council Has Its Holes!","Даже у студсовета есть косяки!"),
        1702:(19001,"The Detective is Already Dead S2","Детектив уже мёртв 2"),
        1709:(20688,"The Laid-Off Cheat-Granting Mage Enjoys a Second Lease on Life","Изгнанный читер-чародей наслаждается беззаботной второй жизнью: Я могу накладывать «очки усиления» не только на оружие, но и на что угодно, в любой момент отменяя эффект по собственной воле, а с теми, кто остался, всё нормально?"),
        1697:(19219,"Reincarnated as a Sword II","О моём перерождении в меч 2"),
        1722:(20200,"Reborn as a Space Mercenary: I Woke Up Piloting the Strongest Starship!","Я очнулся будучи пилотом сильнейшего космического корабля, а потому решил стать межгалактическим наёмником"),
        1703:(20290,"STEEL BALL RUN JoJo's Bizarre Adventure","Невероятное приключение ДжоДжо: Гонка «Стальной шар»"),
        1708:(20817,"Overgeared","Во всеоружии: Сила артефактов"),
        1717:(20028,"Romelia War Chronicle","Военная хроника Ромелии"),
        1700:(19915,"Tokyo Revengers: War of the Three Titans Arc","Токийские мстители: Битва трёх небожителей"),
        1698:(20672,"Nia Liston: The Merciless Maiden","Безжалостная леди Ния Листон: Единственная в своём роде история воительницы-богоубийцы, перевоплотившейся в болезненную аристократку"),
        1715:(19591,"Magical Explorer","Магический исследователь: Переродившись в друга главного героя эроге, я буду жить свободно, используя мои знания эроге"),
        1695:(20737,"The Cold Sato-san is Only Sweet to Me","Не слишком ли ты сладкая, Бог соли Сато?"),
        1696:(20662,"FX Fighter Kurumi-chan","FX Воин Куруми"),
        1738:(20208,"A Certain Dark Item","Некий ITEM тёмной стороны"),
        1741:(20856,"Mission: Yozakura Family S2 P2","Операция: Семейка Ёдзакура 2: Часть 2"),
    ]
    var link:(Int,String,String)? {
        guard let x = Self.mapped[id],x.1.lowercased() == name.lowercased() else {return nil}
        return x
    }
}
extension Archive {
    static let calendar2026:[String:[String]] = [
        "fall":["2026-10-11", "2026-10-18", "2026-10-25", "2026-11-01", "2026-11-08", "2026-11-15", "2026-11-22", "2026-11-29", "2026-12-06", "2026-12-13", "2026-12-20"],
        "summer":["2026-07-12", "2026-07-19", "2026-07-26", "2026-08-02", "2026-08-09", "2026-08-16", "2026-08-23", "2026-08-30", "2026-09-06", "2026-09-13", "2026-09-20", "2026-10-05"],
        "spring":["2026-04-19", "2026-04-26", "2026-05-03", "2026-05-10", "2026-05-17", "2026-05-24", "2026-05-31", "2026-06-07", "2026-06-14", "2026-06-21", "2026-07-05"],
        "winter":["2026-01-18", "2026-01-25", "2026-02-01", "2026-02-08", "2026-02-15", "2026-02-22", "2026-03-01", "2026-03-08", "2026-03-15", "2026-03-23", "2026-04-06"],
    ]
    static func dates(_ year:Int,_ season:Int)->[String] {
        year == 2026 ? calendar2026[seasons[season]] ?? []:[]
    }
    static func weekly(_ date:String) async throws -> [Trend] {
        let suffix = date.isEmpty ? "":"/"+date
        let (data,_) = try await URLSession.shared.data(from:URL(string:"https://www.animetrending.com/charts/top-anime"+suffix)!)
        let html = String(decoding:data,as:UTF8.self)
        for part in html.components(separatedBy:"self.__next_f.push(").dropFirst() {
            guard let end = part.range(of:")</script>")?.lowerBound,part[..<end].contains("rank_current"),
                  let packet = try? JSONSerialization.jsonObject(with:Data(part[..<end].utf8)) as? [Any],
                  let text = packet.last as? String,let start = text.firstIndex(of:"["),
                  let payload = try? JSONSerialization.jsonObject(with:Data(text[start...].utf8)) as? [Any] else {continue}
            var stack = payload
            while let node = stack.popLast() {
                if let array = node as? [Any] {stack.append(contentsOf:array)}
                guard let obj = node as? Row else {continue}
                guard obj.string("slug") == "top-anime",date.isEmpty || obj.string("chartDate") == date else {stack.append(contentsOf:obj.values);continue}
                let items = obj.rows("data").compactMap { row -> Trend? in
                    guard let anime = row["anime"] as? Row,row["unranked"] as? Bool != true else {return nil}
                    return Trend(["id":anime.number("id"),"name":anime.string("name"),"entryPosition":row.number("rank_current"),"other_languages":["ja-rm":anime.string("name_romanji")],"images":["medium":anime.string("image_medium_url")]])
                }
                if !items.isEmpty {return items.sorted{$0.rank < $1.rank}}
            }
        }
        throw ServiceError(L("Haftalik reyting topilmadi","Weekly chart unavailable","Нет недельного рейтинга"))
    }
}
