import SwiftUI

struct Ranking:Equatable {
    var category = 0
    var year = 0
    var season = 0
    var sort = 3
    var limit = true
    static var tabs: [String] { [L("Ongoing", "Airing", "Онгоинги"),L("Mavsumlar", "Seasons", "Сезоны"),L("Yakunlangan", "Completed", "Вышедшие"),L("Filmlar", "Movies", "Фильмы"),L("Anonslar", "Upcoming", "Анонсы"),L("Barchasi", "All", "Все")] }
    static var seasons: [String] { [L("Barcha mavsumlar", "All seasons", "Все сезоны"),L("Qish", "Winter", "Зима"),L("Bahor", "Spring", "Весна"),L("Yoz", "Summer", "Лето"),L("Kuz", "Fall", "Осень")] }
    var body:Row {
        var data:Row = ["sort":sort]
        if category == 0 { data["status_id"] = 2 }
        if category == 2 { data["status_id"] = 1 }
        if category == 3 { data["category_id"] = 2 }
        if category == 4 { data["status_id"] = 3 }
        if year != 0 {data["start_year"] = year; data["end_year"] = year}
        if season != 0 {data["season"] = season}
        return data
    }
    func results(_ page:Int) async throws -> [Show] {
        let rows = try await API.request("filter/\(page)",body).rows("content")
        var seen = Set<Int>()
        let matches = rows.filter { row in
            if let status = body["status_id"] as? Int, (row["status"] as? Row)?.number("id") != status {return false}
            if season > 0 && row.number("season") != season {return false}
            if year > 0 && !row.string("year").contains(String(year)) {return false}
            return seen.insert(row.number("id")).inserted
        }.compactMap(Show.init)
        return limit ? Array(matches.prefix(20)):matches
    }
}
struct Discover:View {
    let open:(Int)->Void
    @State private var trending = false
    @State private var filter = Ranking()
    @State private var results:[Show] = []
    @State private var page = 0
    @State private var busy = true
    @State private var more = false
    @State private var problem = ""
    @State private var generation = 0
    static let currentYear = Calendar(identifier:.gregorian).component(.year,from:Date())
    static let currentSeason = (Calendar(identifier:.gregorian).component(.month,from:Date())-1)/3+1
    func update(_ next:Ranking) {filter = next; results = []; page = 0; generation += 1}
    func choice(_ category:Int) {
        var f = Ranking()
        f.category = category
        if category == 1 {
            f.year = Self.currentYear; f.season = Self.currentSeason; f.sort = 1
        }
        if category == 4 {f.limit = false}
        update(f)
    }
    func select<T>(_ key:WritableKeyPath<Ranking,T>)->Binding<T> {
        Binding(get:{filter[keyPath:key]},set:{v in var f = filter; f[keyPath:key] = v; update(f)})
    }
    func fetch() async {
        busy = true; problem = ""
        defer {if !Task.isCancelled {busy = false}}
        do {
            let list = try await filter.results(page)
            try Task.checkCancellation()
            var ids = Set(results.map(\.id))
            let fresh = list.filter{ids.insert($0.id).inserted}
            results += fresh
            more = !filter.limit && !fresh.isEmpty && list.count >= 20
        } catch {if !Task.isCancelled {problem = error.localizedDescription}}
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:20) {
                HStack {
                    Text(L("Obzor", "Explore", "Обзор")).font(.largeTitle.bold())
                    Spacer()
                    Picker(L("Manba", "Source", "Источник"),selection:$trending) {
                        Text("Anixart").tag(false)
                        Text("Anime Trending").tag(true)
                    }.labelsHidden().pickerStyle(.segmented).frame(width:295).onChange(of:trending) {page = 0}
                    Button { if trending {generation += 1} else { update(filter) } } label:{Image(systemName:"arrow.clockwise")}.buttonStyle(.plain)
                }
                if trending { TrendingView(open:open).id(generation) } else {
                HStack {
                    ForEach(Ranking.tabs.indices,id:\.self) { i in
                        Button(Ranking.tabs[i]) { choice(i) }.buttonStyle(Pill(active:i == filter.category))
                    }
                }
                HStack(spacing:12) {
                    Picker(L("Yil", "Year", "Год"),selection:select(\.year)) {
                        Text(L("Barcha yillar", "All years", "Все годы")).tag(0)
                        ForEach(Array((1960...Self.currentYear+2).reversed()),id:\.self) { y in Text(String(y)).tag(y) }
                    }.labelsHidden().frame(width:145)
                    Picker(L("Mavsum", "Season", "Сезон"),selection:select(\.season)) {
                        ForEach(Ranking.seasons.indices,id:\.self) { i in Text(Ranking.seasons[i]).tag(i) }
                    }.labelsHidden().frame(width:175)
                    Picker(L("Tartib", "Sort", "Сортировка"),selection:select(\.sort)) {
                        Text(L("Mashhurlik", "Popularity", "Популярность")).tag(3); Text(L("Anixart reytingi", "Anixart rating", "Рейтинг Anixart")).tag(1); Text(L("Yangi qo‘shilgan", "Recently added", "Новые")).tag(0)
                    }.labelsHidden().frame(width:170)
                    Spacer()
                    Picker(L("Natijalar", "Results", "Результаты"),selection:select(\.limit)) {
                        Text("Top 20").tag(true);Text(L("Barchasi", "All", "Все")).tag(false)
                    }.labelsHidden().pickerStyle(.segmented).frame(width:188)
                }.padding(16).background(tile,in:RoundedRectangle(cornerRadius:15))
                HStack {
                    Text(Ranking.tabs[filter.category]+(filter.limit ? "  ·  Top 20":"")).font(.title2.bold())
                    Spacer()
                    Text(filter.sort == 1 ? L("Anixart reytingi bo‘yicha", "By Anixart rating", "По рейтингу Anixart"):filter.sort == 3 ? L("Anixart’dagi mashhurlik bo‘yicha", "By Anixart popularity", "По популярности Anixart"):L("Qo‘shilgan sana bo‘yicha", "By date added", "По дате добавления")).foregroundStyle(.secondary)
                }
                LazyVGrid(columns:[GridItem(.adaptive(minimum:158,maximum:230),spacing:18)],alignment:.leading,spacing:24) {
                    ForEach(Array(results.enumerated()),id:\.element.id) { n,item in
                        Poster(item:item,last:nil) {open(item.id)}
                            .overlay(alignment:.topLeading) {
                                Text("#\(n+1)").font(.system(size:15,weight:.heavy,design:.rounded))
                                    .padding(.horizontal,10).frame(height:31)
                                    .background(n < 3 ? coral:Color.black.opacity(0.8),in:Capsule()).padding(9).allowsHitTesting(false)
                            }
                    }
                }
                if busy {ProgressView().frame(maxWidth:.infinity)}
                else if !problem.isEmpty {Retry(message:problem) {generation += 1}}
                else if results.isEmpty {Text(L("Bu davrda mos anime topilmadi. Boshqa yil yoki mavsumni tanlang.", "No results. Try another year or season.", "Ничего не найдено. Выберите другой год или сезон.")).foregroundStyle(.secondary)}
                else if more {Button(L("Yana ko‘rsatish", "Show more", "Показать ещё")) {page += 1;generation += 1}.buttonStyle(Pill()).frame(maxWidth:.infinity)}
                }
            }.padding(.horizontal,30).padding(.bottom,30)
        }.task(id:"\(generation)-\(trending)") { if !trending { if page == 0 { results = [] }; await fetch() } }
    }
}
