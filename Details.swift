import SwiftUI

struct Details:View {
    let id:Int
    let close:()->Void
    @EnvironmentObject var library:Library
    @EnvironmentObject var account:Account
    @State private var activeVisit:Visit?
    @State private var show:Show?
    @State private var details:Row = [:]
    @State private var franchise:[FranchiseItem] = []
    @State private var fetching = false
    @State private var attempt = 0
    var pictures:[String] {details["screenshot_images"] as? [String] ?? []}
    var labels:[String] {[L("Tafsilotlar", "Details", "Описание"),L("Qismlar", "Episodes", "Серии"),L("Franshiza", "Franchise", "Франшиза"),L("Kadrlar", "Screenshots", "Кадры"),L("Baholar", "Ratings", "Оценки"),L("O‘xshash anime", "Similar anime", "Похожее"),L("Izohlar", "Comments", "Комментарии")]}
    @State private var suggestions:[Show] = []
    @State private var section = 0
    @State private var provider = 0
    let next:(Int)->Void
    @State private var voices:[Option] = []
    @State private var sources:[Option] = []
    @State private var episodes:[Episode] = []
    @State private var voice = 0
    @State private var source = 0
    @State private var playing:Int?
    @State private var busy = true
    @State private var problem = ""
    @State private var reload = 0
    @State private var expanded = false
    var last:Visit? {
        if let activeVisit {return activeVisit}
        if account.profile != nil {
            guard let v = account.history.first(where:{$0.show.id == id}),v.position > 0 else {return nil}
            return Visit(show:v.show,voice:v.voice,source:v.source,episode:v.position)
        }
        return library.visits.first{$0.id == id}
    }
    var path:String { "\(voice)-\(source)-\(reload)" }
    func play(_ i:Int) {
        guard let show, episodes.indices.contains(i) else { return }
        playing = i
        let v = Visit(show:show,voice:voice,source:source,episode:episodes[i].id)
        activeVisit = v
        if account.profile == nil {library.remember(v)}
    }
    func fetch() async {
        busy = true
        problem = ""
        defer { if !Task.isCancelled { busy = false } }
        do {
            if show == nil {
                let row = try await API.request("release/\(id)?extended_mode=true")["release"] as? Row ?? [:]
                guard let info = Show(row), info.id == id else {throw ServiceError(L("Anime topilmadi", "Anime not found", "Аниме не найдено"))}
                show = info
                details = row; franchise = row.rows("related_releases").compactMap(FranchiseItem.init)
                suggestions = row.rows("recommended_releases").compactMap(Show.init).filter{$0.id != id}
            }
            if voices.isEmpty {
                let list = try await API.options("\(id)","types")
                try Task.checkCancellation()
                voices = list
                guard let first = list.first else { return }
                voice = list.first{$0.id == last?.voice}?.id ?? list.first{$0.id == 300}?.id ?? first.id
                return
            }
            if source == 0 {
                let list = try await API.options("\(id)/\(voice)","sources")
                try Task.checkCancellation()
                sources = list
                guard let first = list.first else { return }
                source = list.first{$0.id == last?.source && voice == last?.voice}?.id ?? list.first{$0.id == 300}?.id ?? first.id
                return
            }
            let list = try await API.episodes(id,voice,source)
            try Task.checkCancellation()
            episodes = list
        } catch {
            if !Task.isCancelled { problem = error.localizedDescription }
        }
    }
    func options(_ name:String, list:[Option], selected:Int, change:@escaping(Int)->Void) -> some View {
        HStack(spacing:14) {
            Text(name).fontWeight(.medium).foregroundStyle(.secondary).frame(width:68,alignment:.leading)
            ScrollView(.horizontal,showsIndicators:false) {
                HStack {
                    ForEach(list) { option in
                        Button { if selected != option.id { change(option.id) } } label:{
                            HStack {
                                Text(option.name)
                                if option.count > 0 { Text("\(option.count)").font(.caption).opacity(0.75) }
                            }
                        }.buttonStyle(Pill(active:option.id == selected))
                    }
                }
            }
        }
    }
    func heading(_ item:Show) -> some View {
        HStack(alignment:.top,spacing:26) {
            Art(link:item.image).frame(width:174,height:248).clipShape(RoundedRectangle(cornerRadius:16))
            VStack(alignment:.leading,spacing:11) {
                Text(item.title).font(.system(size:30,weight:.bold,design:.rounded)).textSelection(.enabled)
                if item.original != item.title { Text(item.original).font(.title3).foregroundStyle(.secondary).textSelection(.enabled) }
                HStack {
                    if item.grade > 0 { Label(String(format:"%.2f",item.grade),systemImage:"star.fill").foregroundStyle(.yellow) }
                    Text(L("\(details.number("vote_count")) ta baho", "\(details.number("vote_count")) ratings", "Оценок \(details.number("vote_count"))"))
                    Text("·")
                    Text(L("\(item.count) qism · \(details.number("duration")) daq.", "\(item.count) ep. · \(details.number("duration")) min", "\(item.count) эп. по \(details.number("duration")) мин"))
                    let season = details.number("season")
                    Text((1...4).contains(season) ? Ranking.seasons[season]+" "+item.year:item.year)
                    Text((details["status"] as? Row)?.string("name") ?? "")
                    let age = details.number("age_rating")
                    if (1...5).contains(age) {Text(["","0+","6+","12+","16+","18+"][age]).padding(4).overlay(RoundedRectangle(cornerRadius:5).stroke(.secondary))}
                }.foregroundStyle(.secondary)
                HStack {
                    Text(item.genres).font(.callout).foregroundStyle(.secondary)
                    Label("\(details.number("favorites_count"))",systemImage:"bookmark")
                    Label("\(details.number("comment_count"))",systemImage:"bubble.left")
                }.fontWeight(.medium)
                Text(item.summary).lineSpacing(3).font(.system(size:14)).lineLimit(expanded ? nil:4).foregroundStyle(.white.opacity(0.77))
                if item.summary.count > 260 {
                    Button(expanded ? L("Yig‘ish", "Collapse", "Свернуть"):L("Batafsil", "Read more", "Ещё")) { expanded.toggle() }.buttonStyle(.plain).foregroundStyle(coral)
                }
                HStack {
                    if !episodes.isEmpty {
                        let idx = episodes.firstIndex{$0.id == last?.episode} ?? 0
                        Button { play(idx) } label:{
                            Label(L("\(episodes[idx].id)-qismni ko‘rish", "Watch episode \(episodes[idx].id)", "Смотреть серию \(episodes[idx].id)"),systemImage:"play.fill")
                        }.buttonStyle(Pill(active:true))
                    }
                    let saved = library.contains(id)
                    Button { library.toggle(item) } label:{
                        Label(saved ? L("Saqlangan", "Saved", "Сохранено"):L("Saqlash", "Save", "Сохранить"),systemImage:saved ? "bookmark.fill":"bookmark")
                    }.buttonStyle(Pill())
                    AddMenu(item:item)
                }
                CloudMenu(item:item)
            }.frame(maxWidth:.infinity,alignment:.leading)
        }
    }
    var body:some View {
        ZStack {
            VStack(spacing:0) {
                HStack {
                    Button(action:close) { Label(L("Orqaga", "Back", "Назад"),systemImage:"chevron.left") }.buttonStyle(Pill()).keyboardShortcut(.escape,modifiers:[])
                    Spacer()
                    TransferBadge()
                    Link(destination:URL(string:"https://anixart-app.com/release/\(id)")!) {
                        Label("Anixart",systemImage:"arrow.up.right.square")
                    }.foregroundStyle(.secondary)
                }.padding(.horizontal,32).padding(.vertical,15)
                ScrollView {
                    VStack(alignment:.leading,spacing:16) {
                        if let show { heading(show) }
                        Divider().padding(.vertical,4)
                        if show != nil {
                            HStack {
                                ForEach(labels.indices,id:\.self) { n in
                                    Button(labels[n]) {section = n}.buttonStyle(Pill(active:section == n))
                                }
                            }
                        }
                        if let show, section != 1 {
                            if section == 0 || section == 3 {
                                if !pictures.isEmpty { Gallery(links:pictures) }
                                else if section == 3 {Text(L("Kadrlar mavjud emas.", "No screenshots.", "Нет кадров."))}
                                if !details.rows("video_banners").isEmpty {Clips(id:id)}
                            }
                            if section == 0 || section == 2 {
                                if !franchise.isEmpty {FranchisePanel(items:franchise,current:id,next:next)}
                                if fetching {ProgressView()}
                                else if franchise.count < details.number("related_count") {
                                    Button(L("To‘liq franshizani qayta yuklash", "Reload full franchise", "Загрузить всю франшизу")) {attempt += 1}
                                } else if section == 2 && franchise.isEmpty {Text(L("Franshiza mavjud emas.", "No franchise.", "Нет франшизы."))}
                            }
                            if section == 0 || section == 4 {RatingPanel(show:show,row:details)}
                        }
                        if section == 1 || show == nil {
                        if let show {
                            HStack {
                                Text(L("Variantlar","Variants","Варианты")).font(.headline)
                                ForEach(Array(["Anixart",Channel.jam.rawValue,Channel.dub.rawValue,L("Saqlangan · +","Saved · +","Сохранённые · +"),"↓ Torrent"].enumerated()),id:\.offset) { i,title in
                                    Button(title) {provider = i}.buttonStyle(Pill(active:provider == i))
                                }
                            }
                            if provider == 4 { DubPanel(item:show) } else if provider != 0 {
                                VariantPanel(show:show,channel:provider == 1 ? .jam : provider == 2 ? .dub : nil).id(provider)
                            }
                        }
                        if provider == 0 {
                        if !voices.isEmpty {
                            options(L("Tarjima", "Translation", "Перевод"),list:voices,selected:voice) { value in
                                episodes = []; sources = []; source = 0; voice = value
                            }
                        }
                        if !sources.isEmpty {
                            options(L("Manba", "Source", "Источник"),list:sources,selected:source) { value in
                                episodes = []; source = value
                            }
                        }
                        if busy { ProgressView().frame(maxWidth:.infinity).padding() }
                        else if !problem.isEmpty { Retry(message:problem) { reload += 1 } }
                        else if episodes.isEmpty { Text(L("Bu variantda qismlar yo‘q. Boshqa tarjimani tanlang.", "No episodes. Try another translation.", "Нет серий. Выберите другой перевод.")).foregroundStyle(.secondary) }
                        else {
                            SaveEpisodes(episodes:sources.first{$0.id == source}?.downloadAllowed == true ? episodes:[],title:(show?.title ?? "")+" · \(voice)").id(source)
                            Text(L("Qismlar", "Episodes", "Серии")).font(.title2.bold()).padding(.top,4)
                            LazyVGrid(columns:[GridItem(.adaptive(minimum:68),spacing:9)],spacing:9) {
                                ForEach(episodes.indices,id:\.self) { i in
                                    let ep = episodes[i]
                                    Button { play(i) } label:{
                                        Text("\(ep.id)").font(.system(size:15,weight:.semibold)).frame(maxWidth:.infinity,minHeight:41)
                                            .background(last?.episode == ep.id ? coral:tile,in:RoundedRectangle(cornerRadius:10))
                                            .contentShape(Rectangle())
                                    }.buttonStyle(.plain).help(ep.name)
                                }
                            }
                        }
                        }
                        }
                        if section == 6 || (section == 0 && show != nil) {
                            Divider().padding(.vertical,6)
                            Text(labels[6]).font(.title2.bold())
                            Discussion(release:id).id(id)
                        } else if section == 5 {
                            let list = suggestions
                            if list.isEmpty {Text(L("Boshqa anime topilmadi.", "No similar titles.", "Нет похожих аниме."))}
                            ShowGrid(items:list) { next($0) }
                        }
                    }.padding(.horizontal,32).padding(.vertical,15).padding(.bottom,30)
                }
            }.opacity(playing == nil ? 1:0).disabled(playing != nil).accessibilityHidden(playing != nil)
            if playing != nil, let show { Player(show:show,episodes:episodes,index:$playing,play:play,source:source) }
        }.background(ink).task(id:path) { await fetch() }
        .task(id:"\(details.number("id"))-\(attempt)") {
            guard !details.isEmpty else {return}
            fetching = true
            defer {if !Task.isCancelled {fetching = false}}
            if let all = try? await FranchiseItem.load(details), !Task.isCancelled {franchise = all}
        }
    }
}
