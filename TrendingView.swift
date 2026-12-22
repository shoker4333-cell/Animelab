import SwiftUI

struct TrendingView:View {
    let open:(Int)->Void
    @State private var year = Discover.currentYear
    @State private var season = Discover.currentSeason
    @State private var mode = 0
    @State private var week = "season"
    @State private var top = true
    @State private var rows:[Trend] = []
    @State private var selected:Trend?
    @State private var busy = false
    @State private var problem = ""
    @State private var retry = 0
    var visible:[Trend] {
        let list = rows.sorted { a,b in
            if mode == 1 && a.weeks != b.weeks {return a.weeks > b.weeks}
            if mode == 2 && a.peak != b.peak {return (a.peak == 0 ? 999:a.peak) < (b.peak == 0 ? 999:b.peak)}
            return a.rank < b.rank
        }
        if !top {return list}
        return mode == 0 ? list.filter{$0.rank <= 20}:Array(list.prefix(20))
    }
    var body:some View {
        VStack(alignment:.leading,spacing:18) {
            HStack(spacing:12) {
                Picker(L("Yil", "Year", "Год"),selection:$year) {
                    ForEach(Array((2013...Discover.currentYear).reversed()),id:\.self) {y in Text(String(y)).tag(y)}
                }.labelsHidden().frame(width:90)
                Picker(L("Mavsum", "Season", "Сезон"),selection:$season) {
                    ForEach(1...4,id:\.self) {i in Text(Ranking.seasons[i]).tag(i)}
                }.labelsHidden().pickerStyle(.segmented).frame(width:255)
                Picker(L("Tartib", "Sort", "Сортировка"),selection:$mode) {
                    Text(L("Arxivdagi o‘rin", "Archive rank", "Позиция в архиве")).tag(0); Text(L("Top 10 dagi haftalar", "Weeks in Top 10", "Недель в топ-10")).tag(1); Text(L("Eng yuqori o‘rin", "Peak rank", "Лучшая позиция")).tag(2)
                }.labelsHidden().frame(width:186)
                Spacer()
                Picker(L("Natijalar", "Results", "Результаты"),selection:$top) {Text("Top 20").tag(true);Text(L("Barchasi", "All", "Все")).tag(false)}
                    .labelsHidden().pickerStyle(.segmented).frame(width:168)
            }.padding().background(tile,in:RoundedRectangle(cornerRadius:14))
            HStack {
                Text("\(Ranking.seasons[season]) · "+String(year)).font(.title2.bold())
                Picker("",selection:$week) {
                    Text(L("Mavsumiy","Seasonal","Сезон")).tag("season")
                    Text(L("Eng yangi hafta","Latest week","Последняя неделя")).tag("")
                    ForEach(Array(Archive.dates(year,season).enumerated()),id:\.offset){i,d in Text("#\(i+1) · "+d).tag(d)}
                }.frame(width:180).onChange(of:year){week = "season"}.onChange(of:season){week = "season"}
                Spacer()
                Link(destination:Archive.url(year,season)) {Label("Anime Trending",systemImage:"arrow.up.right.square")}
            }
            if busy {ProgressView().frame(maxWidth:.infinity)}
            else if !problem.isEmpty {Retry(message:problem) {retry += 1}}
            else {
                Text(L("Raqamlar arxivdagi o‘rinni ko‘rsatadi. Teng o‘rinlar birga berilgan. Anime ustiga bosib, Anixart’dan toping.", "Archive rankings include ties. Click an anime to find it on Anixart.", "Позиции из архива учитывают ничьи. Нажмите на аниме для поиска в Anixart.")).foregroundStyle(.secondary)
                LazyVGrid(columns:[GridItem(.adaptive(minimum:162,maximum:225),spacing:18)],alignment:.leading,spacing:24) {
                    ForEach(visible) { item in
                        Button { if let link = item.link {open(link.0)} else {selected = item} } label:{
                            VStack(alignment:.leading,spacing:8) {
                                Art(link:item.image).aspectRatio(0.7,contentMode:.fit).clipShape(RoundedRectangle(cornerRadius:14))
                                    .overlay(alignment:.topLeading) {
                                        Text("#\(item.rank)").font(.headline.bold()).padding(9)
                                            .background(item.rank < 4 ? coral:.black.opacity(0.83),in:Capsule()).padding(8)
                                    }
                                Text(item.link?.2 ?? item.name).font(.headline).lineLimit(2,reservesSpace:true).multilineTextAlignment(.leading)
                                if week == "season" {Text(L("Cho‘qqisi #\(item.peak)  ·  Top 10 da \(item.weeks) hafta", "Peak #\(item.peak) · Top 10 weeks \(item.weeks)", "Пик #\(item.peak) · недель в топ-10 \(item.weeks)")).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.82)}
                            }.contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }
            }
        }.task(id:"\(year)-\(season)-\(week)-\(retry)") {
            busy = true; problem = ""; rows = []
            defer {if !Task.isCancelled {busy = false}}
            do {
                let items = try await week == "season" ? Archive.load(year,season):Archive.weekly(week)
                try Task.checkCancellation()
                rows = items
            } catch {if !Task.isCancelled {problem = error.localizedDescription}}
        }.sheet(item:$selected) { entry in
            MatchView(entry:entry,year:year) {id in selected = nil; open(id)}
        }
    }
}
struct MatchView:View {
    let entry:Trend
    let year:Int
    let choose:(Int)->Void
    @Environment(\.dismiss) var dismiss
    @State private var query = ""
    @State private var results:[Show] = []
    @State private var busy = true
    @State private var problem = ""
    @State private var run = 0
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Text(entry.name).font(.title2.bold())
                Spacer()
                Button(L("Yopish", "Close", "Закрыть")) {dismiss()}.keyboardShortcut(.cancelAction)
            }
            Text(L("Anixart’dan mos faslni tanlang  ·  ", "Select the matching season on Anixart · ", "Выберите сезон в Anixart · ")+String(year)).foregroundStyle(.secondary)
            HStack {
                TextField(L("Anime nomi", "Anime title", "Название аниме"),text:$query).textFieldStyle(.roundedBorder).onSubmit {run += 1}
                Button(L("Qidirish", "Search", "Поиск")) {run += 1}
            }
            if busy {ProgressView()}
            else if results.isEmpty {Text(problem.isEmpty ? L("Boshqa nom bilan qidiring.", "Try another title.", "Попробуйте другое название."):problem)}
            ScrollView {
                LazyVStack {
                    ForEach(results) {item in
                        Button { choose(item.id) } label:{
                            HStack(spacing:14) {
                                Art(link:item.image).frame(width:56,height:78).clipShape(RoundedRectangle(cornerRadius:7))
                                VStack(alignment:.leading,spacing:5) {
                                    Text(item.title).font(.headline)
                                    Text(item.original).foregroundStyle(.secondary)
                                    Text(item.info).foregroundStyle(item.year.contains(String(year)) ? coral:Color.gray)
                                }
                                Spacer()
                                Image(systemName:"chevron.right")
                            }.padding(8).background(tile,in:RoundedRectangle(cornerRadius:12))
                        }.buttonStyle(.plain)
                    }
                }
            }
        }.padding(22).frame(width:680,height:550).task(id:run) {
            busy = true; results = []; problem = ""
            defer {if !Task.isCancelled {busy = false}}
            do {
                let terms = run == 0 ? entry.terms:[query]
                for term in terms where !term.isEmpty {
                    query = term
                    let (found,_) = try await API.load(term,page:0)
                    try Task.checkCancellation()
                    if !found.isEmpty {
                        results = found.sorted{$0.year.contains(String(year)) && !$1.year.contains(String(year))}
                        break
                    }
                }
            } catch {if !Task.isCancelled { problem = error.localizedDescription }}
        }
    }
}
