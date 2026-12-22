import SwiftUI

let coral = Color(red:1,green:0.32,blue:0.35)
let ink = Color(nsColor:.windowBackgroundColor)
let tile = Color.primary.opacity(0.075)
struct Art:View {
    let link:String
    var body:some View {
        GeometryReader { g in
            ZStack {
                Color(white:0.14)
                AsyncImage(url:URL(string:link)) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else { Image(systemName:"film").foregroundStyle(.secondary).font(.largeTitle) }
                }
            }.frame(width:g.size.width,height:g.size.height).clipped()
        }
    }
}
struct Pill:ButtonStyle {
    var active = false
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(.system(size:14,weight:.semibold))
            .padding(.horizontal,16).frame(height:38)
            .background(active ? coral : tile,in:Capsule())
            .opacity(configuration.isPressed ? 0.6 : 1)
            .contentShape(Capsule())
    }
}
struct Retry: View {
    var message:String
    var retry:()->Void
    var body:some View {
        VStack(spacing:16) {
            Image(systemName:"wifi.exclamationmark").font(.largeTitle)
            Text(message).foregroundStyle(.secondary)
            Button(L("Qayta urinish", "Retry", "Повторить"),action:retry).buttonStyle(Pill(active:true))
        }.frame(maxWidth:.infinity).padding(32)
    }
}
struct Hero:View {
    let banners:[Banner]
    let open:(Int)->Void
    @State private var index = 0
    var body:some View {
        let i = index % banners.count
        let b = banners[i]
        ZStack(alignment:.bottomLeading) {
            Art(link:b.image).id(b.image)
            LinearGradient(colors:[Color.black.opacity(0.94),Color.black.opacity(0.56),.clear],startPoint:.leading,endPoint:.trailing)
            LinearGradient(colors:[.clear,.black.opacity(0.44)],startPoint:.center,endPoint:.bottom)
            VStack(alignment:.leading,spacing:12) {
                Text(L("ANIXART  /  TAVSIYA", "ANIXART  /  FEATURED", "ANIXART  /  РЕКОМЕНДУЕМ")).tracking(2).font(.system(size:11,weight:.bold)).foregroundStyle(.white.opacity(0.8))
                Text(b.title).font(.system(size:38,weight:.bold,design:.rounded)).lineLimit(2).minimumScaleFactor(0.7)
                Text(b.description).font(.system(size:15)).lineLimit(2).foregroundStyle(.white.opacity(0.84))
                Button { open(b.id) } label:{ Label(L("Qismlarni ko‘rish", "View episodes", "К сериям"),systemImage:"play.fill") }.buttonStyle(Pill(active:true)).padding(.top,7)
            }.frame(maxWidth:520,alignment:.leading).padding(30)
            HStack(spacing:12) {
                Spacer()
                Text("\(i+1) / \(banners.count)").monospacedDigit().fontWeight(.medium)
                ForEach([-1,1],id:\.self) { delta in
                    Button { index = (i+banners.count+delta)%banners.count } label:{
                        Image(systemName:delta < 0 ? "chevron.left" : "chevron.right").fontWeight(.bold)
                            .frame(width:36,height:36).background(.black.opacity(0.52),in:Circle())
                    }.buttonStyle(.plain)
                }
            }.padding(24)
        }.foregroundStyle(.white).frame(height:288).clipShape(RoundedRectangle(cornerRadius:22))
    }
}
struct Poster:View {
    let item:Show
    let last:Int?
    let open:()->Void
    @EnvironmentObject var library:Library
    @State private var hover = false
    var body:some View {
        ZStack(alignment:.topTrailing) {
            Button(action:open) {
                VStack(alignment:.leading,spacing:6) {
                    Art(link:item.image).aspectRatio(0.7,contentMode:.fit)
                        .overlay(alignment:.bottomLeading) {
                            if let last {
                                Text(L("\(last)-qism", "Ep. \(last)", "Серия \(last)")).fontWeight(.bold).padding(7).background(coral,in:Capsule()).padding(9)
                            } else if item.grade > 0 {
                                HStack(spacing:4) {
                                    Image(systemName:"star.fill").foregroundStyle(.yellow)
                                    Text(String(format:"%.1f",item.grade)).foregroundStyle(.white)
                                }.font(.system(size:12,weight:.bold)).padding(.horizontal,9).padding(.vertical,6).background(.black.opacity(0.78),in:Capsule()).padding(9)
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius:14))
                        .overlay(RoundedRectangle(cornerRadius:14).strokeBorder(hover ? coral:.clear,lineWidth:2))
                        .padding(.bottom,4)
                    Text(item.title).font(.system(size:15,weight:.semibold)).lineLimit(2,reservesSpace:true).multilineTextAlignment(.leading)
                    Text(item.info).lineLimit(1).foregroundStyle(.secondary).font(.system(size:12))
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            let saved = library.contains(item.id)
            Button { library.toggle(item) } label:{
                Image(systemName:saved ? "bookmark.fill":"bookmark").foregroundStyle(saved ? coral:.white)
                    .frame(width:32,height:32).background(.black.opacity(0.68),in:Circle())
            }.buttonStyle(.plain).padding(8).help(saved ? L("Tanlanganlardan olib tashlash", "Remove from favorites", "Убрать из избранного"):L("Saqlash", "Save", "Сохранить"))
        }.onHover { hover = $0 }
    }
}
enum SectionID:String,CaseIterable {
    case main = "Bosh sahifa", discover = "Obzor", collections = "Kolleksiyalar", calendar = "Jadval", saved = "Tanlanganlar", history = "Tarix", profile = "Profil"
    var title:String { switch self {
        case .main: return L("Bosh sahifa", "Home", "Главная")
        case .discover: return L("Obzor", "Explore", "Обзор")
        case .collections: return L("Kolleksiyalar", "Collections", "Коллекции")
        case .calendar: return L("Jadval", "Schedule", "Расписание")
        case .saved: return L("Tanlanganlar", "Favorites", "Избранное")
        case .history: return L("Tarix", "History", "История")
        case .profile: return L("Profil", "Profile", "Профиль")
    }}
    var icon:String { switch self { case .discover:return "safari.fill"; case .collections:return "square.stack.fill"; case .profile:return "person.crop.circle"; case .calendar:return "calendar"; case .main:return "house.fill"; case .saved:return "bookmark.fill"; case .history:return "clock" } }
}
@MainActor final class Feed:ObservableObject {
    @Published var items:[Show] = []
    @Published var banners:[Banner] = []
    @Published var busy = false
    @Published var error = ""
    @Published var more = false
    var page = 0
    var task:Task<Void,Never>?
    func load(_ q:String, next:Bool = false) {
        task?.cancel()
        if !next { page = 0; items = []; more = false }
        busy = true
        error = ""
        task = Task {
            defer { if !Task.isCancelled { busy = false } }
            do {
                if !q.isEmpty && !next { try await Task.sleep(for:.milliseconds(380)) }
                let (result,hasNext) = try await API.load(q,page:page)
                try Task.checkCancellation()
                var ids = Set(items.map(\.id))
                let fresh = result.filter { ids.insert($0.id).inserted }
                items += fresh
                page += 1
                more = hasNext && !fresh.isEmpty
            } catch {
                if !Task.isCancelled { self.error = error.localizedDescription }
            }
        }
    }
}
struct Home:View {
    @EnvironmentObject var account:Account
    @State private var phoneLogin = false
    @State private var filters = false
    @State private var macHistory = false
    @StateObject private var feed = Feed()
    @EnvironmentObject var library:Library
    @State private var tab:SectionID = .main
    @State private var query = ""
    @State private var detail:Int?
    @State private var trail:[Int] = []
    @FocusState private var typing:Bool
    var term:String { query.trimmingCharacters(in:.whitespacesAndNewlines) }
    var shows:[Show] {
        switch tab {
        case .discover, .collections, .calendar, .profile:return []
        case .main:return feed.items
        case .saved:return library.saved
        case .history:return library.visits.map(\.show)
        }
    }
    func select(_ t:SectionID) { typing = false; query = ""; tab = t }
    func open(_ id:Int) { typing = false; detail = id }
    @AppStorage("interfaceLanguage") private var language = "uz"
    var header:some View {
        HStack(spacing:8) {
            Button { select(.main) } label:{
                HStack(spacing:7) {
                    Image(systemName:"play.circle.fill").foregroundStyle(coral).font(.system(size:28))
                    Text("Animelab").font(.system(size:23,weight:.bold,design:.rounded))
                }
            }.buttonStyle(.plain).padding(.trailing,4)
            ForEach(SectionID.allCases,id:\.self) { t in
                Button { select(t) } label:{
                    Text(t.title).font(.system(size:14,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.8).padding(.horizontal,6)
                        .frame(height:35).background(tab == t ? tile:.clear,in:Capsule()).foregroundStyle(tab == t ? .primary:Color.primary.opacity(0.68))
                }.buttonStyle(.plain)
            }
            Spacer(minLength:2)
            Button { filters = true } label: { Image(systemName:"slider.horizontal.3") }
                .help(L("Filtr","Filter","Фильтр")).sheet(isPresented:$filters) {
                    FilterPanel { id in filters = false; open(id) }.frame(width:680,height:610).padding()
                }
            TransferBadge()
            Menu {
                ForEach(["uz","en","ru"],id:\.self) { code in
                    Button {
                        UserDefaults.standard.set(code,forKey:"interfaceLanguage")
                        language = code
                    } label:{
                        Label(["uz":"O‘zbekcha","en":"English","ru":"Русский"][code]!,systemImage:language == code ? "checkmark":"globe")
                    }
                }
            } label:{Image(systemName:"globe")}.menuStyle(.borderlessButton).fixedSize().help("Til / Language / Язык")
            HStack {
                Image(systemName:"magnifyingglass").foregroundStyle(.secondary)
                TextField(L("Anime qidirish", "Search anime", "Поиск аниме"),text:$query).textFieldStyle(.plain).focused($typing)
                    .onSubmit { tab = .main; feed.load(term) }
                if !query.isEmpty {
                    Button { query = "" } label:{ Image(systemName:"xmark.circle.fill") }.buttonStyle(.plain)
                } else { Text("⌘F").foregroundStyle(.secondary).font(.caption) }
            }.padding(.horizontal,13).frame(minWidth:125,maxWidth:230,minHeight:36).background(tile,in:Capsule())
        }.padding(.horizontal,30).padding(.vertical,15)
    }
    var body:some View {
        ZStack {
            VStack(spacing:0) {
                header
                if tab == .discover { Discover(open:open) } else if [.collections,.profile,.calendar].contains(tab) {
                    Community(tab:tab,open:open).id(tab)
                } else {
                ScrollView {
                    VStack(alignment:.leading,spacing:22) {
                        if tab == .main && term.isEmpty {
                            if !feed.banners.isEmpty { Hero(banners:feed.banners,open:open) }
                            HomeRail(china:false,open:open)
                            HomeRail(china:true,open:open)
                        }
                        HStack {
                            Text(tab == .main ? (term.isEmpty ? L("Hozir tomosha qilishyapti", "Watching now", "Сейчас смотрят"):L("Qidiruv natijalari", "Search results", "Результаты поиска")) : tab.title)
                                .font(.system(size:23,weight:.bold,design:.rounded))
                            Spacer()
                            if tab == .main {
                                Button { feed.load(term) } label:{ Image(systemName:"arrow.clockwise").font(.title3) }.buttonStyle(.plain).help(L("Yangilash", "Refresh", "Обновить")).keyboardShortcut("r")
                            }
                        }
                        if tab == .history && account.profile != nil {
                            SyncBar()
                            Picker(L("Tarix", "History", "История"),selection:$macHistory) {
                                Text("Anixart").tag(false); Text("Mac").tag(true)
                            }.pickerStyle(.segmented).frame(width:260)
                        }
                        if tab == .history && account.profile != nil && !macHistory { HistoryView(open:open) } else {
                        LazyVGrid(columns:[GridItem(.adaptive(minimum:155,maximum:225),spacing:18)],alignment:.leading,spacing:24) {
                            ForEach(shows) { item in
                                Poster(item:item,last:tab == .history ? library.visits.first{$0.id == item.id}?.episode:nil) { open(item.id) }
                                    .contextMenu {
                                        if tab == .history { Button(L("Tarixdan o‘chirish", "Remove from history", "Убрать из истории")) { library.visits.removeAll{$0.id == item.id}
                                            for key in UserDefaults.standard.dictionaryRepresentation().keys where key.hasPrefix("play.\(item.id).") { UserDefaults.standard.removeObject(forKey:key) } } }
                                        Button(library.contains(item.id) ? L("Tanlanganlardan olib tashlash", "Remove from favorites", "Убрать из избранного"):L("Saqlash", "Save", "Сохранить")) { library.toggle(item) }
                                    }
                            }
                        }
                        if tab == .main && feed.busy { ProgressView().frame(maxWidth:.infinity) }
                        else if tab == .main && !feed.error.isEmpty { Retry(message:feed.error) { feed.load(term,next:!feed.items.isEmpty) } }
                        else if shows.isEmpty {
                            Text(tab == .main ? L("Anime topilmadi. Boshqa nom bilan qidiring.", "No results. Try another title.", "Попробуйте другое название.") : tab == .saved ? L("Posterdagi xatcho‘pni bosib, animeni shu yerga saqlang.", "Use the bookmark on a poster to save anime here.", "Нажмите закладку на постере, чтобы сохранить аниме.") : L("Ochilgan qismlar shu yerda ko‘rinadi.", "Episodes you open will appear here.", "Здесь появятся открытые серии."))
                                .foregroundStyle(.secondary).font(.title3).frame(maxWidth:.infinity).padding(40)
                        } else if tab == .main && feed.more {
                            Button(L("Yana ko‘rsatish", "Show more", "Показать ещё")) { feed.load(term,next:true) }.buttonStyle(Pill()).frame(maxWidth:.infinity)
                        }
                    }
                    }.padding(.horizontal,30).padding(.vertical,10).padding(.bottom,28)
                }.id(tab.rawValue+term)
                }
            }.id(language).disabled(detail != nil).opacity(detail == nil ? 1:0).accessibilityHidden(detail != nil)
            if let id = detail {
                Details(id:id,close:{detail = trail.popLast()},next:{ trail.append(id); detail = $0 }).id(id)
            }
        }.background(ink).tint(coral)
        .frame(minWidth:1010,minHeight:620)
        .background(Button("") { if detail == nil { typing = true } }.keyboardShortcut("f").hidden())
        .sheet(isPresented:$phoneLogin) { SignIn().environmentObject(account) }
        .onChange(of:account.profile?.id) { if account.profile != nil { phoneLogin = false } }
        .task {
            if let i = CommandLine.arguments.firstIndex(of:"--release"),
               let value = CommandLine.arguments.dropFirst(i+1).first,
               let release = Int(value), release > 0 {open(release)}
            await account.restore()
            if CommandLine.arguments.contains("--profile") {tab = .profile}
            if CommandLine.arguments.contains("--phone-login") {
                tab = .profile
                phoneLogin = account.profile == nil
            }
        }
        .task(id:account.profile?.id) {
            guard account.profile != nil else {return}
            while !Task.isCancelled {
                if !account.syncing {await account.sync()}
                do {try await Task.sleep(for:.seconds(180))} catch {break}
            }
        }
        .onReceive(NotificationCenter.default.publisher(for:NSApplication.didBecomeActiveNotification)) { _ in
            if account.profile != nil && !account.syncing && Date().timeIntervalSince(account.refreshed ?? .distantPast) > 15 {Task {await account.sync()}}
        }
        .onChange(of:term) { _,q in
            if !q.isEmpty { tab = .main }
            feed.load(q)
        }
        .task {
            feed.load("")
            feed.banners = (try? await API.banners()) ?? []
        }
    }
}
struct HomeRail:View {
    let china:Bool
    let open:(Int)->Void
    @State private var items:[Show] = []
    @State private var failed = false
    @State private var retry = 0
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            Text(china ? "Dunhua":L("Oxirgi qo‘shilganlar","Recently added","Последнее")).font(.title2.bold())
            if failed {Button("↻"){retry += 1}}
            else if items.isEmpty {ProgressView()}
            else {
                ScrollView(.horizontal) {
                    LazyHGrid(rows:[GridItem(.fixed(266)),GridItem(.fixed(266))],spacing:16) {
                        ForEach(items){x in Poster(item:x,last:nil){open(x.id)}.frame(width:132)}
                    }.scrollTargetLayout()
                }.scrollTargetBehavior(.viewAligned)
            }
        }.task(id:retry){
            failed = false
            do {
                var body:Row = ["sort":0]
                if china {body["country"] = "Китай"}
                items = try await API.request("filter/0",body).rows("content").compactMap(Show.init)
                failed = items.isEmpty
            } catch {failed = !Task.isCancelled}
        }
    }
}

@main struct MainWindow:App {
    @StateObject private var library = Library()
    @StateObject private var extra = Extras()
    @StateObject private var account = Account()
    var body:some Scene {
        Window("Animelab",id:"home") { Home().environmentObject(library).environmentObject(extra).environmentObject(account) }
            .defaultSize(width:1160,height:780).windowStyle(.hiddenTitleBar)
    }
}
