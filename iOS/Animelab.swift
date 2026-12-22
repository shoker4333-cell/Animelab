import SwiftUI
import Charts

let coral = Color(red:0.98,green:0.27,blue:0.36)

@main struct AnimelabApp:App {
    @StateObject private var account = Account()
    @StateObject private var library = Library()
    @AppStorage("interfaceLanguage") private var lang = "uz"
    var body:some Scene {
        WindowGroup {
            Root().id(lang).tint(coral).environmentObject(account).environmentObject(library)
                .task {await account.restore()}
                .task(id:account.profile?.id){await account.sync()}
        }
    }
}

struct Root:View {
    @State private var path:[Int] = []
    @State private var tab = 0
    @State private var filters = false
    @State private var settings = false
    @AppStorage("interfaceLanguage") private var lang = "uz"
    @EnvironmentObject var account:Account
    var body:some View {
        NavigationStack(path:$path) {
            TabView(selection:$tab){
                CatalogPage().tabItem{Label(L("Bosh sahifa","Home","Главная"),systemImage:"house")}.tag(0)
                CatalogPage(explore:true).tabItem{Label(L("Obzor","Explore","Обзор"),systemImage:"safari")}.tag(1)
                Schedule().tabItem{Label(L("Jadval","Schedule","Расписание"),systemImage:"calendar")}.tag(2)
                Collections().tabItem{Label(L("To‘plamlar","Saved","Закладки"),systemImage:"bookmark")}.tag(3)
                Profile().tabItem{Label(L("Profil","Profile","Профиль"),systemImage:"person")}.tag(4)
            }.navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.principal) {HStack {Image(systemName:"play.circle.fill");Text("Animelab")}.font(.title2.bold()).foregroundStyle(coral)}
                ToolbarItemGroup(placement:.topBarTrailing) {
                    Button {filters = true} label:{Image(systemName:"slider.horizontal.3")}
                    Button {settings = true} label:{Image(systemName:"gearshape")}
                }
            }
            #if DEBUG
            .onAppear {
                if let index = CommandLine.arguments.firstIndex(of:"--release"),let value = CommandLine.arguments.dropFirst(index+1).first,let id = Int(value),path.isEmpty {path = [id]}
            }
            #endif
            .navigationDestination(for:Int.self){id in Anime(id:id).id(id)}
            .sheet(isPresented:$filters){FilterPanel {id in filters = false;path.append(id)}}
            .sheet(isPresented:$settings){
                NavigationStack {
                    Form {
                        Picker("Til / Language / Язык",selection:$lang){
                            Text("O‘zbekcha").tag("uz");Text("English").tag("en");Text("Русский").tag("ru")
                        }
                        SkipSettings()
                        if account.profile != nil {Button(L("Chiqish","Sign out","Выйти"),role:.destructive){account.logout();settings = false}}
                    }.toolbar{Button(L("Yopish","Close","Закрыть")){settings = false}}
                }
            }
        }
    }
}
struct Cover:View {
    let x:Show
    var body:some View {
        NavigationLink(value:x.id){
            VStack(alignment:.leading,spacing:6) {
                Color.secondary.opacity(0.1).aspectRatio(0.68,contentMode:.fit)
                    .overlay {AsyncImage(url:URL(string:x.image)){image in image.resizable().scaledToFill()} placeholder:{ProgressView()}}
                    .clipShape(RoundedRectangle(cornerRadius:13))
                    .overlay(alignment:.topTrailing) {
                        if x.grade > 0 {Text(String(format:"★ %.2f",x.grade)).font(.caption.bold()).padding(5).foregroundStyle(.white).background(.black.opacity(0.8),in:Capsule()).padding(6)}
                    }
                Text(x.title).font(.subheadline.bold()).lineLimit(2,reservesSpace:true)
                Text(x.year).font(.caption).foregroundStyle(.secondary)
            }
        }.buttonStyle(.plain)
    }
}
struct Tiles:View {
    let shows:[Show]
    var body:some View {
        LazyVGrid(columns:[GridItem(.adaptive(minimum:103),spacing:11)],spacing:18) {
            ForEach(shows){x in Cover(x:x)}
        }
    }
}
struct CatalogPage:View {
    var explore = false
    @State var query = ""
    @State var term = ""
    @State private var groups:[[Show]] = []
    @State private var error = ""
    @State private var retry = 0
    @State private var busy = false
    var labels:[String] {
        if !term.isEmpty {return [term]}
        return explore ? [L("Hozir tomosha qilishyapti","Watching now","Смотрят сейчас"),"Ongoing · Top 20",L("Filmlar","Movies","Фильмы")]:[L("Oxirgi qo‘shilganlar","Recently added","Последнее"),"Dunhua"]
    }
    func load() async {
        error = "";groups = []; busy = true
        defer {if !Task.isCancelled {busy = false}}
        do {
            if !term.isEmpty {groups = [try await API.load(term,page:0).0];return}
            if explore {groups.append(try await API.load("",page:0).0)}
            let filters:[Row] = explore ? [["status_id":2,"sort":3],["category_id":2,"sort":3]]:[["sort":0],["sort":0,"country":"Китай"]]
            for f in filters {
                let rows = try await API.request("filter/0",f).rows("content").compactMap(Show.init)
                try Task.checkCancellation()
                groups.append(Array(rows.prefix(20)))
            }
        } catch {if !Task.isCancelled {self.error = error.localizedDescription}}
    }
    var body:some View {
        ScrollView {
            LazyVStack(alignment:.leading,spacing:18){
                HStack {
                    TextField(L("Anime qidirish","Search anime","Поиск аниме"),text:$query)
                        .submitLabel(.search).onSubmit{term = query;retry += 1}
                    if !query.isEmpty {Button {query = "";term = ""} label:{Image(systemName:"xmark.circle.fill")}}
                    Button {term = query;retry += 1} label:{Image(systemName:"magnifyingglass")}.buttonStyle(.borderedProminent)
                }.padding(10).background(.secondary.opacity(0.1),in:RoundedRectangle(cornerRadius:18))
                if explore {NavigationLink("Anime Trending · Top 20"){AnimeCharts()}.font(.headline)}
                ForEach(groups.indices,id:\.self){i in
                    if labels.indices.contains(i){Text(labels[i]).font(.title2.bold())}
                    if !term.isEmpty {Tiles(shows:groups[i])}
                    else {
                        ScrollView(.horizontal,showsIndicators:false){
                            LazyHStack(spacing:14) {
                                ForEach(Array(stride(from:0,to:groups[i].count,by:6)),id:\.self){n in
                                    LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:3),spacing:14) {
                                        ForEach(groups[i].dropFirst(n).prefix(6)){x in Cover(x:x)}
                                    }.containerRelativeFrame(.horizontal){size,_ in min(size,510)}
                                }
                            }.scrollTargetLayout()
                        }.scrollTargetBehavior(.viewAligned)
                    }
                }
                if busy {ProgressView()}
                else if !error.isEmpty {Button(error+" ↻"){retry += 1}}
                else if groups.joined().isEmpty {Text(L("Topilmadi","No results","Нет результатов"))}
            }.padding()
        }.task(id:"\(term)-\(retry)"){await load()}.refreshable{await load()}
    }
}
struct Schedule:View {
    @EnvironmentObject var account:Account
    @EnvironmentObject var library:Library
    @State private var day = (Calendar.current.component(.weekday,from:Date())+5)%7
    @State private var schedule:Row = [:]
    @State private var failure = ""
    let days = ["monday","tuesday","wednesday","thursday","friday","saturday","sunday"]
    func load() async {
        do {schedule = try await API.request("schedule");failure = ""} catch {failure = error.localizedDescription}
    }
    var body:some View {
        ScrollView {
            LazyVStack(alignment:.leading,spacing:18){
                Text(L("Oxirgi ko‘rganlarim","Recently watched","Недавно просмотренные")).font(.title2.bold())
                let recent = account.history.isEmpty ? library.visits.map(\.show):account.history.map(\.show)
                ScrollView(.horizontal){LazyHStack{ForEach(recent.prefix(15)){x in Cover(x:x).frame(width:110)}}}
                OfflineShelf()
                Picker("",selection:$day){
                    ForEach(days.indices,id:\.self){i in Text(Calendar.current.shortWeekdaySymbols[(i+1)%7]).tag(i)}
                }.pickerStyle(.segmented)
                if !failure.isEmpty {Button(failure+" ↻"){Task{await load()}}}
                Tiles(shows:schedule.rows(days[day]).compactMap(Show.init))
            }.padding()
        }.task{await load()}.refreshable{await load()}
    }
}
struct Collections:View {
    @EnvironmentObject var library:Library
    @EnvironmentObject var account:Account
    @State private var selected = 0
    @State private var shows:[Show] = []
    @State private var error = ""
    var body:some View {
        ScrollView {
            VStack(alignment:.leading){
                Picker(L("To‘plamlar","Collections","Коллекции"),selection:$selected){
                    Text(L("Saqlangan","Saved","Сохранённые")).tag(0)
                    ForEach(account.owned+account.bookmarked.filter{item in !account.owned.contains{$0.id == item.id}}){x in Text(x.title).tag(x.id)}
                }
                if !error.isEmpty {Text(error)}
                Tiles(shows:selected == 0 ? library.saved:shows)
            }.padding()
        }.task(id:selected){
            error = "";shows = []
            guard selected > 0 else {return}
            do {
                var page = 0
                var seen = Set<Int>()
                while true {
                    let data = try await account.load("collection/\(selected)/releases/\(page)")
                    let list = data.rows("content").compactMap(Show.init).filter{seen.insert($0.id).inserted}
                    try Task.checkCancellation()
                    shows += list
                    page += 1
                    if list.isEmpty || page >= data.number("total_page_count") {break}
                }
            } catch {if !Task.isCancelled {self.error = error.localizedDescription}}
        }.onChange(of:account.profile?.id){selected = 0;shows = []}
    }
}
struct SignIn:View {
    @State private var login = ""
    @State private var password = ""
    @State private var error = ""
    @State private var phone = false
    @State private var busy = false
    @EnvironmentObject var account:Account
    @Environment(\.dismiss) var dismiss
    var body:some View {
        ScrollView {
            VStack(spacing:16) {
                Text("Anixart").font(.title.bold())
                Picker("",selection:$phone){Text(L("Parol","Password","Пароль")).tag(false);Text("QR · Google / Telegram").tag(true)}.pickerStyle(.segmented)
                if phone {PhoneLogin()}
                else {
                    Text(L("Norasmiy ilova. Login va parol Anixart serveriga yuboriladi.","Unofficial client. Credentials go to Anixart.","Неофициальный клиент. Данные передаются Anixart.")).foregroundStyle(.secondary)
                    TextField("Login",text:$login).textInputAutocapitalization(.never).autocorrectionDisabled()
                    SecureField(L("Parol","Password","Пароль"),text:$password)
                    Button(L("Kirish","Sign in","Войти")){
                        busy = true
                        Task {
                            defer {busy = false;password = ""}
                            do {try await account.login(login,password)} catch {self.error = error.localizedDescription}
                        }
                    }.buttonStyle(.borderedProminent).disabled(busy || login.isEmpty || password.isEmpty)
                    Text(error)
                }
                Button(L("Yopish","Close","Закрыть")){dismiss()}
            }.padding().textFieldStyle(.roundedBorder)
        }.onChange(of:account.profile?.id){if account.profile != nil {dismiss()}}
    }
}
struct Profile:View {
    @EnvironmentObject var account:Account
    @State private var login = false
    var body:some View {
        ScrollView {
            VStack(spacing:16){
                if let person = account.profile {
                    AsyncImage(url:URL(string:person.avatar)){$0.resizable().scaledToFill()} placeholder:{Color.gray}.frame(width:92,height:92).clipShape(Circle())
                    Text(person.name).font(.title.bold())
                    Text(person.status)
                    if !person.hidden {
                        let data = person.numbers
                        Text("\(data.episodes) "+L("qism","episodes","серий")+" · \(data.minutes/60) h")
                        Chart(data.days,id:\.date){d in BarMark(x:.value("Day",d.date,unit:.day),y:.value("Episodes",d.count)).foregroundStyle(coral)}.frame(height:170)
                    }
                    Text(account.syncError+account.sessionError)
                    Text(L("Tarix","History","История")).font(.title2.bold())
                    Tiles(shows:account.history.map(\.show))
                } else {Button(L("Anixart’ga kirish","Sign in to Anixart","Войти в Anixart")){login = true}.buttonStyle(.borderedProminent)}
            }.padding()
        }.sheet(isPresented:$login){SignIn()}.refreshable{await account.sync()}
    }
}

struct Anime:View {
    let id:Int
    @EnvironmentObject var account:Account
    @EnvironmentObject var library:Library
    @State private var data:Row = [:]
    @State private var voices:[Option] = []
    @State private var sources:[Option] = []
    @State private var episodes:[Episode] = []
    @State private var voice = 0
    @State private var source = 0
    @State private var error = ""
    @State private var selected:Episode?
    @State private var attempt = 0
    @State private var related:[Show] = []
    func load() async {
        do {
            error = ""
            data = try await API.request("release/\(id)?extended_mode=true")["release"] as? Row ?? [:]
            related = data.rows("related_releases").compactMap(Show.init)
            voices = try await API.options("\(id)","types")
            voice = voices.first{$0.id == 300}?.id ?? voices.first?.id ?? 0
            if let series = data["related"] as? Row,series.number("id") > 0,
               let r = try? await API.request("related/\(series.number("id"))/0") {
                related = r.rows("content").compactMap(Show.init)
            }
        } catch {if !Task.isCancelled {self.error = error.localizedDescription}}
    }
    func picker(_ label:String,_ selected:Binding<Int>,_ list:[Option])->some View {
        Picker(label,selection:selected){
            ForEach(list){x in Text(x.name+(x.count>0 ? " · \(x.count)":"")).tag(x.id)}
        }.pickerStyle(.menu)
    }
    @ViewBuilder func header(_ x:Show)->some View {
        HStack(alignment:.top,spacing:16){
            AsyncImage(url:URL(string:x.image)){$0.resizable().scaledToFill()} placeholder:{Color.gray}.frame(width:120,height:175).clipShape(RoundedRectangle(cornerRadius:14))
            VStack(alignment:.leading,spacing:10) {
                Text(x.title).font(.title2.bold())
                Text(x.original).font(.caption).foregroundStyle(.secondary)
                Text(x.info)
                Text("★ "+String(format:"%.2f",x.grade)+" · "+data.string("vote_count")).bold()
                Button {library.toggle(x)} label:{Image(systemName:library.contains(id) ? "bookmark.fill":"bookmark")}
            }
        }
        DisclosureGroup(L("Tafsilotlar","Details","Описание")) { Text(x.summary) }
    }
    @ViewBuilder func variants(_ x:Show)->some View {
        if !voices.isEmpty {
            Text(L("Variantlar","Variants","Варианты")).font(.title2.bold())
            picker(L("Tarjima","Dub","Озвучка"),$voice,voices)
            if !sources.isEmpty {picker(L("Manba","Source","Источник"),$source,sources)}
            if !episodes.isEmpty {
                SaveEpisodes(episodes:sources.first{$0.id == source}?.downloadAllowed == true ? episodes:[],title:x.title+" · \(voice)").id(source)
                LazyVGrid(columns:[GridItem(.adaptive(minimum:54))]) {
                    ForEach(episodes){ep in Button(String(ep.id)){selected = ep}.buttonStyle(.bordered)}
                }
            }
        }
    }
    @ViewBuilder func extras()->some View {
        if let pics = data["screenshot_images"] as? [String],!pics.isEmpty {
            Text(L("Kadrlar","Screenshots","Кадры")+" · \(pics.count)").font(.headline)
            ScrollView(.horizontal){LazyHStack{ForEach(pics,id:\.self){pic in
                AsyncImage(url:URL(string:pic)){$0.resizable().scaledToFit()} placeholder:{ProgressView()}.frame(width:245,height:140).clipShape(RoundedRectangle(cornerRadius:12))
            }}}
        }
        if related.count > 1 {
            DisclosureGroup(L("Franshiza","Franchise","Франшиза")+" · \(related.count)") {
                ForEach(related){x in NavigationLink(x.title+" · "+x.year,value:x.id).disabled(x.id == id).padding(.vertical,5)}
            }
        }
        DisclosureGroup(L("Baholar","Ratings","Оценки")){
            ForEach((1...5).reversed(),id:\.self){i in
                let count = data.number("vote_\(i)_count")
                HStack {Text("\(i) ★");ProgressView(value:Double(count),total:Double(max(1,count,data.number("vote_count"))));Text(String(count))}
            }
        }
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                if let x = Show(data){
                    header(x)
                    variants(x)
                    extras()
                    Text(L("Izohlar","Comments","Комментарии")).font(.title2.bold())
                    Discussion(release:id)
                    Tiles(shows:data.rows("recommended_releases").compactMap(Show.init))
                } else if error.isEmpty {ProgressView()}
                if !error.isEmpty {Button(error+" ↻"){attempt += 1}}
            }.padding()
        }.navigationBarTitleDisplayMode(.inline).task(id:attempt){await load()}
        .task(id:"\(voice)-\(attempt)"){
            sources = []; source = 0; episodes = []
            guard voice > 0 else {return}
            do {
                sources = try await API.options("\(id)/\(voice)","sources")
                source = sources.first?.id ?? 0
            } catch {if !Task.isCancelled {self.error = error.localizedDescription}}
        }.task(id:"\(voice)-\(source)-\(attempt)"){
            episodes = []
            guard source > 0,sources.contains(where:{$0.id == source}) else {return}
            do {episodes = try await API.episodes(id,voice,source)}
            catch {if !Task.isCancelled {self.error = error.localizedDescription}}
        }.fullScreenCover(item:$selected){ep in
            if let x = Show(data){Cinema(show:x,voice:voice,source:source,episodes:episodes,initial:ep)}
        }
    }
}

struct Cinema:View {
    let show:Show
    let voice:Int
    let source:Int
    let episodes:[Episode]
    let initial:Episode
    @State private var next:Episode?
    @State private var failed = false
    @StateObject private var control = MediaControl()
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var library:Library
    @EnvironmentObject var account:Account
    @AppStorage("introSeconds") var seconds = 85
    @AppStorage("autoNext") var autoNext = false
    @AppStorage("blockPlayerAds") var blockAds = true
    var ep:Episode {next ?? initial}
    var body:some View {
        VStack {
            HStack {
                Button {dismiss()} label:{Image(systemName:"xmark.circle.fill")}
                Spacer()
                Text("#\(ep.id)  "+control.clock)
                Spacer()
                Button("+\(seconds) s"){control.skip(seconds)}
                if let following = episodes.first(where:{$0.id > ep.id}){
                    Button {next = following} label:{Image(systemName:"forward.end.fill")}
                }
            }.padding()
            if failed {Link(L("Brauzerda ochish","Open in browser","Открыть в браузере"),destination:ep.url)}
            WebPlayer(url:ep.url,embedded:ep.embedded,controls:control,failed:$failed,blockAds:blockAds).id(ep.id)
            Text(control.status)
        }.foregroundStyle(.white).background(.black).tint(.white)
        .onChange(of:ep.id,initial:true){
            control.reset();failed = false
            control.resumeKey = "user.\(account.profile?.id ?? 0).play.\(show.id).\(ep.id)"
        }.onChange(of:control.playingContent){
            guard control.playingContent else {return}
            let position = ep.id
            if account.profile != nil {Task{await account.uploadVisit(show.id,source,position)}}
            else {library.remember(Visit(show:show,voice:voice,source:source,episode:position))}
        }.onChange(of:control.ended){
            if control.ended,autoNext,let following = episodes.first(where:{$0.id > ep.id}) {next = following}
        }
    }
}

struct AnimeCharts:View {
    @State private var year = Calendar.current.component(.year,from:Date())
    @State private var season = (Calendar.current.component(.month,from:Date())-1)/3+1
    @State private var period = "season"
    @State private var rows:[Trend] = []
    @State private var error = ""
    @State private var match:Trend?
    var body:some View {
        List {
            Picker(L("Yil","Year","Год"),selection:$year){
                ForEach((2014...Calendar.current.component(.year,from:Date())).reversed(),id:\.self){y in Text(String(y)).tag(y)}
            }.onChange(of:year){period = "season"}
            Picker(L("Mavsum","Season","Сезон"),selection:$season){
                ForEach(1...4,id:\.self){s in Text(Archive.seasons[s].capitalized).tag(s)}
            }.onChange(of:season){period = "season"}
            Picker("Top 20",selection:$period){
                Text(L("Mavsumiy","Seasonal","Сезон")).tag("season")
                Text(L("Eng yangi hafta","Latest week","Последняя неделя")).tag("")
                ForEach(Array(Archive.dates(year,season).enumerated()),id:\.offset){i,d in Text("#\(i+1) · "+d).tag(d)}
            }
            if !error.isEmpty {Text(error)}
            else if rows.isEmpty {ProgressView()}
            ForEach(rows.prefix(20)){r in
                if let link = r.link {NavigationLink("#\(r.rank) · "+link.2,value:link.0)}
                else {Button("#\(r.rank) · "+r.name){match = r}}
            }
        }.navigationTitle("Anime Trending")
        .task(id:"\(year)-\(season)-\(period)"){
            rows = [];error = ""
            do {
                let items = try await period == "season" ? Archive.load(year,season):Archive.weekly(period)
                try Task.checkCancellation()
                rows = items
            } catch {if !Task.isCancelled {self.error = error.localizedDescription}}
        }.navigationDestination(item:$match){item in CatalogPage(query:item.terms.first ?? item.name,term:item.terms.first ?? item.name)}
    }
}
