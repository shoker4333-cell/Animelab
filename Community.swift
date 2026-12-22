import SwiftUI

struct Shelf:Identifiable,Codable {
    let id:Int
    let title,image,creator,summary:String
    let count:Int
    init?(_ row:Row) {
        id = row.number("id")
        title = row.string("title")
        image = row.string("image")
        summary = row.string("description")
        creator = (row["creator"] as? Row)?.string("login") ?? ""
        count = row.number("release_count")
        guard id > 0, !title.isEmpty, row["is_deleted"] as? Bool != true else {return nil}
    }
}
struct Person:Identifiable {
    let id:Int
    let name,avatar,status:String
    let numbers:ProfileNumbers
    let stats:[Int]
    let hidden:Bool
    init?(_ r:Row) {
        id = r.number("id")
        numbers = ProfileNumbers(r)
        name = r.string("login")
        avatar = r.string("avatar")
        status = r.string("status")
        hidden = r["is_counts_hidden"] as? Bool == true || r["is_stats_hidden"] as? Bool == true
        stats = ["collection_count","watching_count","plan_count","completed_count","hold_on_count","dropped_count"].map{r.number($0)}
        guard id > 0, !name.isEmpty else {return nil}
    }
}
#if os(macOS)
struct Box:Identifiable,Codable {
    var id = UUID()
    var name:String
    var items:[Show] = []
}
@MainActor final class Extras:ObservableObject {
    @Published var boxes:[Box] = read("boxes") { didSet { write(boxes,"boxes") } }
    @Published var pinned:[Shelf] = read("pinned") { didSet { write(pinned,"pinned") } }
    @Published var lists:[String:[Show]] = readMap() { didSet { write(lists,"lists") } }
    // Preserve the original storage keys across language changes.
    static let keys = ["Ko‘ryapman","Rejada","Ko‘rdim","Keyinroq","Tashladim"]
    static var names: [String] { [L("Ko‘ryapman", "Watching", "Смотрю"),L("Rejada", "Planned", "В планах"),L("Ko‘rdim", "Completed", "Просмотрено"),L("Keyinroq", "On hold", "Отложено"),L("Tashladim", "Dropped", "Брошено")] }
    static func readMap()->[String:[Show]] {
        (try? JSONDecoder().decode([String:[Show]].self,from:UserDefaults.standard.data(forKey:"lists") ?? Data())) ?? [:]
    }
    static func read<T:Codable>(_ key:String)->[T] {
        (try? JSONDecoder().decode([T].self,from:UserDefaults.standard.data(forKey:key) ?? Data())) ?? []
    }
    func write<T:Codable>(_ val:T,_ key:String) {
        UserDefaults.standard.set(try? JSONEncoder().encode(val),forKey:key)
    }
    func mark(_ item:Show,_ list:String) {
        var all = lists
        for key in Self.keys {all[key]?.removeAll{$0.id == item.id}}
        if !list.isEmpty {all[list,default:[]].insert(item,at:0)}
        lists = all
    }
    func toggle(_ item:Show,_ id:UUID) {
        guard let n = boxes.firstIndex(where:{$0.id == id}) else {return}
        if boxes[n].items.contains(where:{$0.id == item.id}) { boxes[n].items.removeAll{$0.id == item.id} }
        else { boxes[n].items.insert(item,at:0) }
    }
}
struct AddMenu:View {
    let item:Show
    @EnvironmentObject var extra:Extras
    @State private var creating = false
    @State private var title = ""
    var body:some View {
        let current = Extras.keys.indices.first{extra.lists[Extras.keys[$0]]?.contains(where:{$0.id == item.id}) == true}.map{Extras.names[$0]}
        Menu(current ?? L("Ro‘yxat", "List", "Список")) {
            ForEach(Extras.keys.indices,id:\.self) { i in Button(Extras.names[i]) { extra.mark(item,Extras.keys[i]) } }
            if current != nil { Button(L("Ro‘yxatdan chiqarish", "Remove from list", "Убрать из списка")) { extra.mark(item,"") } }
        }.frame(width:121)
        Menu(L("Kolleksiya", "Collection", "Коллекция")) {
            Button(L("Yangi kolleksiya", "New collection", "Новая коллекция")) { creating = true }
            ForEach(extra.boxes) { box in
                Button((box.items.contains{$0.id == item.id} ? "✓  ":"")+box.name) {extra.toggle(item,box.id)}
            }
        }.frame(width:121).alert(L("Yangi kolleksiya", "New collection", "Новая коллекция"),isPresented:$creating) {
            TextField(L("Nomi", "Name", "Название"),text:$title)
            Button(L("Bekor qilish", "Cancel", "Отмена"),role:.cancel) {title = ""}
            Button(L("Yaratish", "Create", "Создать")) {
                let name = title.trimmingCharacters(in:.whitespacesAndNewlines)
                if !name.isEmpty { extra.boxes.insert(Box(name:name,items:[item]),at:0) }
                title = ""
            }
        }
    }
}
struct ShowGrid:View {
    let items:[Show]
    let open:(Int)->Void
    var body:some View {
        LazyVGrid(columns:[GridItem(.adaptive(minimum:155,maximum:225),spacing:18)],alignment:.leading,spacing:24) {
            ForEach(items) { item in Poster(item:item,last:nil) { open(item.id) } }
        }
    }
}
struct Community:View {
    let tab:SectionID
    let open:(Int)->Void
    @EnvironmentObject var extra:Extras
    @EnvironmentObject var library:Library
    @EnvironmentObject var account:Account
    @State private var signIn = false
    @State private var local = false
    @AppStorage("profilePin") var pin = 0
    @State private var text = ""
    @State private var selection = 0
    @State private var userID = 0
    @State private var person:Person?
    @State private var people:[Person] = []
    @State private var shelf:Shelf?
    @State private var boxID:UUID?
    @State private var shelves:[Shelf] = []
    @State private var items:[Show] = []
    @State private var busy = true
    @State private var error = ""
    @State private var page = 0
    @State private var more = false
    @State private var retry = 0
    @State private var newName = ""
    @State private var removing:Box?
    @State private var renaming:Box?
    @State private var editName = ""
    @State private var saving:Set<Int> = []
    @State private var savedShelves:[Shelf] = []
    @State private var savedPage = 0
    @State private var savedMore = false
    @State private var returning = false
    @State private var schedule:Row = [:]
    static var days: [String] { [L("Du", "Mon", "Пн"),L("Se", "Tue", "Вт"),L("Ch", "Wed", "Ср"),L("Pa", "Thu", "Чт"),L("Ju", "Fri", "Пт"),L("Sh", "Sat", "Сб"),L("Ya", "Sun", "Вс")] }
    var box:Box? { extra.boxes.first{$0.id == boxID} }
    var query:String { text.trimmingCharacters(in:.whitespacesAndNewlines) }
    var key:String { "\(selection)/\(userID)/\(shelf?.id ?? 0)/\(page)/\(retry)/\(query)" }
    func load() async {
        busy = true; error = ""
        defer { if !Task.isCancelled { busy = false } }
        if returning {
            returning = false; shelves = savedShelves; items = []; more = savedMore; return
        }
        if page == 0 { items = []; shelves = []; people = [] }
        more = false
        do {
            let data:Row
            if let shelf {
                let path = "collection/\(shelf.id)/releases/\(page)"
                if account.profile != nil {data = try await account.load(path)} else {data = try await API.request(path)}
            } else if tab == .calendar {
                if schedule.isEmpty { schedule = try await API.request("schedule") }
                let key = ["monday","tuesday","wednesday","thursday","friday","saturday","sunday"][selection]
                items = schedule.rows(key).compactMap(Show.init)
                return
            } else if tab == .profile && userID > 0 {
                if person?.id != userID {
                    let info = try await API.request("profile/\(userID)")
                    try Task.checkCancellation()
                    guard let p = Person(info["profile"] as? Row ?? [:]) else { throw ServiceError(L("Profil topilmadi", "Profile not found", "Профиль не найден")) }
                    person = p
                }
                data = try await API.request(selection == 0 ? "collection/all/profile/\(userID)/\(page)" : "profile/list/all/\(userID)/\(selection)/\(page)?sort=0")
            } else if tab == .profile {
                guard !query.isEmpty else { return }
                try await Task.sleep(for:.milliseconds(350))
                if let id = Int(query.split(separator:"/").last ?? ""),id > 0 {
                    let response = try await API.request("profile/\(id)")
                    people = [response["profile"] as? Row ?? [:]].compactMap(Person.init)
                    return
                }
                data = try await API.request("search/profiles/\(page)",["query":query,"searchBy":0])
            } else {
                guard selection == 0 else {return}
                if query.isEmpty { data = try await API.request("collection/all/\(page)") }
                else {
                    try await Task.sleep(for:.milliseconds(350))
                    data = try await API.request("search/collections/\(page)",["query":query,"searchBy":0])
                }
            }
            try Task.checkCancellation()
            let rows = data.rows("content")
            var fresh = 0
            if shelf != nil || (userID > 0 && selection > 0) {
                var seen = Set(items.map(\.id))
                let results = rows.compactMap(Show.init).filter{seen.insert($0.id).inserted}
                items += results; fresh = results.count
            } else if tab == .profile && userID == 0 {
                var seen = Set(people.map(\.id))
                let results = rows.compactMap(Person.init).filter{seen.insert($0.id).inserted}
                people += results; fresh = results.count
            } else {
                var seen = Set(shelves.map(\.id))
                let results = rows.filter{$0["is_private"] as? Bool != true}.compactMap(Shelf.init).filter{seen.insert($0.id).inserted}
                shelves += results; fresh = results.count
            }
            more = fresh > 0 && ((page+1)*25 < data.number("total_count") || page+1 < data.number("total_page_count"))
        } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
    }
    func chips(_ labels:[String])->some View {
        HStack {
            ForEach(labels.indices,id:\.self) { i in
                Button(labels[i]) { selection = i; page = 0 }.buttonStyle(Pill(active:selection == i))
            }
        }
    }
    func search(_ title:String)->some View {
        HStack {
            Image(systemName:"magnifyingglass")
            TextField(title,text:$text).textFieldStyle(.plain).onChange(of:text) {page = 0}
            if !text.isEmpty { Button { text = "" } label:{ Image(systemName:"xmark.circle.fill") }.buttonStyle(.plain) }
        }.padding(12).background(tile,in:RoundedRectangle(cornerRadius:12)).frame(maxWidth:390)
    }
    func gallery(_ list:[Shelf])->some View {
        LazyVGrid(columns:[GridItem(.adaptive(minimum:250),spacing:18)],spacing:20) {
            ForEach(list) { entry in
                ZStack(alignment:.topTrailing) {
                    Button {
                        savedShelves = shelves; savedMore = more; savedPage = page
                        page = 0; shelf = entry
                    } label:{
                        VStack(alignment:.leading,spacing:7) {
                            Art(link:entry.image).frame(height:148).clipShape(RoundedRectangle(cornerRadius:14))
                            Text(entry.title).font(.headline).lineLimit(2,reservesSpace:true).multilineTextAlignment(.leading)
                            Text(L("\(entry.count) anime   ·   \(entry.creator)", "\(entry.count) anime · \(entry.creator)", "\(entry.count) аниме · \(entry.creator)")).foregroundStyle(.secondary).lineLimit(1)
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    let remote = account.profile != nil && !(tab == .collections && selection == 1)
                    let saved = (remote ? account.bookmarked:extra.pinned).contains{$0.id == entry.id}
                    Button {
                        if remote {
                            saving.insert(entry.id)
                            Task {
                                defer {saving.remove(entry.id)}
                                await account.favorite(entry.id,adding:!saved)
                            }
                        } else if saved { extra.pinned.removeAll{$0.id == entry.id} } else {extra.pinned.insert(entry,at:0)}
                    } label:{
                        Image(systemName:saved ? "bookmark.fill":"bookmark").foregroundStyle(saved ? coral:.white)
                            .frame(width:34,height:34).background(.black.opacity(0.7),in:Circle())
                    }.buttonStyle(.plain).padding(10).disabled(saving.contains(entry.id) || (remote && (account.syncing || account.refreshed == nil)))
                        .help(remote ? (saved ? L("Anixart saqlanganlaridan chiqarish", "Remove from Anixart saved items", "Убрать из сохранённых Anixart"):L("Anixart’da saqlash", "Save to Anixart", "Сохранить в Anixart")):L("Mac’da saqlash", "Save on Mac", "Сохранить на Mac"))
                }
            }
        }
    }
    @ViewBuilder var profileTop:some View {
        if let signed = account.profile {
            Picker(L("Profil", "Profile", "Профиль"),selection:$local) {
                Text("Anixart · "+signed.name).tag(false)
                Text(L("Mac va profil qidiruvi", "Mac and profile search", "Mac и поиск профиля")).tag(true)
            }.labelsHidden().pickerStyle(.segmented).frame(width:410)
        } else {
            HStack {
                Label(L("Shaxsiy Anixart profilingiz", "Your Anixart profile", "Ваш профиль Anixart"),systemImage:"person.crop.circle.fill").font(.title3.bold())
                Spacer()
                Button(L("QR yoki parol bilan kirish", "Sign in with QR or password", "Вход по QR или паролю")) {signIn = true}.buttonStyle(Pill(active:true))
            }.padding(18).background(tile,in:RoundedRectangle(cornerRadius:14))
            .sheet(isPresented:$signIn) { SignIn().environmentObject(account) }
        }
        if let signed = account.profile, !local {
            CloudProfile(profile:signed,open:open) {entry in
                savedShelves = [];savedMore = false;savedPage = 0;page = 0;shelf = entry
            }
        } else {
        if userID > 0 {
            HStack {
                Button(L("‹  Profilga qaytish", "‹ Back to profile", "‹ К профилю")) {userID = 0; person = nil; page = 0; selection = 0}.buttonStyle(Pill())
                if let person {
                    Art(link:person.avatar).frame(width:60,height:60).clipShape(Circle())
                    VStack(alignment:.leading) {
                        Text(person.name).font(.title2.bold())
                        Text(person.status).foregroundStyle(.secondary).lineLimit(2)
                    }
                    Spacer()
                    Button(pin == userID ? L("Profildan uzish", "Unlink profile", "Отвязать профиль"):L("Profilni biriktirish", "Link profile", "Привязать профиль")) {pin = pin == userID ? 0:userID}.buttonStyle(Pill(active:pin != userID))
                }
            }
            chips([L("Kolleksiyalar", "Collections", "Коллекции")]+Extras.names)
            if let person, !person.hidden, person.stats.indices.contains(selection) {
                Text(L("Jami \(person.stats[selection])", "Total \(person.stats[selection])", "Всего \(person.stats[selection])")).foregroundStyle(.secondary)
            }
        } else {
            HStack {
                search(L("Anixart profili, ID yoki havola", "Anixart profile, ID or link", "Профиль Anixart, ID или ссылка"))
                if pin > 0 { Button(L("Biriktirilgan profil", "Linked profile", "Связанный профиль")) { userID = pin; selection = 0; page = 0 }.buttonStyle(Pill(active:true)) }
                Spacer()
                Text(L("\(library.saved.count) tanlangan   ·   \(library.visits.count) tarixda", "\(library.saved.count) favorites · \(library.visits.count) in history", "В избранном \(library.saved.count) · в истории \(library.visits.count)")).foregroundStyle(.secondary)
            }
            if query.isEmpty {
                Text(L("Mac’dagi ro‘yxatlar", "Lists on Mac", "Списки на Mac")).font(.title2.bold())
                chips(Extras.names)
                let local = extra.lists[Extras.keys[min(selection,4)]] ?? []
                ShowGrid(items:local,open:open)
                if local.isEmpty { Text(L("Anime sahifasidagi «Ro‘yxat» tugmasi orqali qo‘shing.", "Use List on the anime page.", "Нажмите «Список» на странице аниме.")).foregroundStyle(.secondary) }
                Text(L("Yuqorida Anixart profilingizni topib, ochiq ro‘yxatlaringizni ko‘rishingiz mumkin. Mac’dagi o‘zgarishlar faqat shu qurilmada saqlanadi.", "Find your public Anixart lists above. Local changes are saved on this Mac only.", "Найдите открытые списки Anixart выше. Локальные изменения сохраняются только на этом Mac.")).foregroundStyle(.secondary)
            } else {
                ForEach(people) { p in
                    Button { userID = p.id; page = 0; selection = 0 } label:{
                        HStack(spacing:14) {
                            Art(link:p.avatar).frame(width:48,height:48).clipShape(Circle())
                            Text(p.name).font(.headline)
                            Text("#"+String(p.id)).foregroundStyle(.secondary)
                            Spacer()
                            Image(systemName:"chevron.right")
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
        }
    }
    }
    @ViewBuilder var localBoxes:some View {
        HStack {
            TextField(L("Kolleksiya nomi", "Collection name", "Название коллекции"),text:$newName).frame(width:270).textFieldStyle(.roundedBorder)
            Button(L("Yaratish", "Create", "Создать")) {
                extra.boxes.insert(Box(name:newName.trimmingCharacters(in:.whitespacesAndNewlines)),at:0)
                newName = ""
            }.disabled(newName.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
        }
        ForEach(extra.boxes) { b in
            Button { boxID = b.id } label:{
                HStack {
                    Image(systemName:"folder.fill").foregroundStyle(coral)
                    Text(b.name).font(.headline)
                    Spacer()
                    Text(L("\(b.items.count) anime", "\(b.items.count) anime", "\(b.items.count) аниме"))
                    Image(systemName:"chevron.right")
                }.padding().background(tile,in:RoundedRectangle(cornerRadius:12))
            }.buttonStyle(.plain).contextMenu {
                Button(L("Nomini o‘zgartirish", "Rename", "Переименовать")) { editName = b.name; renaming = b }
                Button(L("O‘chirish", "Delete", "Удалить"),role:.destructive) { removing = b }
            }
        }
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:20) {
                if let entry = shelf {
                    HStack {
                        Button(L("‹  Orqaga", "‹ Back", "‹ Назад")) { returning = true; shelf = nil; page = savedPage }.buttonStyle(Pill())
                        Text(entry.title).font(.title.bold())
                    }
                    Text(entry.summary).foregroundStyle(.secondary).lineLimit(5)
                } else if let box {
                    HStack {
                        Button(L("‹  Orqaga", "‹ Back", "‹ Назад")) {boxID = nil}.buttonStyle(Pill())
                        Text(box.name).font(.title.bold())
                    }
                    ShowGrid(items:box.items,open:open)
                    if box.items.isEmpty { Text(L("Anime sahifasidagi «Kolleksiya» menyusidan qo‘shing.", "Use Collection on the anime page.", "Нажмите «Коллекция» на странице аниме.")) }
                } else {
                    Text(tab.title).font(.title.bold())
                    if tab == .collections && selection < 3 && account.profile != nil {SyncBar()}
                    if tab == .profile {profileTop}
                    else if tab == .calendar {
                        let recent = account.history.isEmpty ? library.visits.map(\.show):account.history.map(\.show)
                        if !recent.isEmpty {
                            Text(L("Oxirgi ko‘rganlarim","Recently watched","Недавно просмотренные")).font(.title2.bold())
                            ScrollView(.horizontal) {HStack {
                                ForEach(recent.prefix(12)) { x in Poster(item:x,last:nil){open(x.id)}.frame(width:138) }
                            }}
                        }
                        OfflineShelf()
                        chips(Self.days)
                    }
                    else {
                        HStack {
                            chips(account.profile == nil ? ["Anixart",L("Saqlangan", "Saved", "Сохранено"),L("Mening kolleksiyalarim", "My collections", "Мои коллекции")]:[L("Ommaviy", "Public", "Публичные"),L("Mac · saqlangan", "Mac · Saved", "Mac · сохранённые"),L("Mac · shaxsiy", "Mac · Personal", "Mac · личные"),L("Profilim", "My profile", "Мой профиль"),L("Profil · saqlangan", "Profile · Saved", "Профиль · сохранённые")])
                            Spacer()
                            if selection == 0 {search(L("Kolleksiya qidirish", "Search collections", "Поиск коллекций"))}
                        }
                        if selection == 1 {
                            gallery(extra.pinned)
                            if extra.pinned.isEmpty { Text(L("Saqlangan kolleksiyalar shu yerda ko‘rinadi.", "Saved collections will appear here.", "Здесь появятся сохранённые коллекции.")) }
                        }
                        if selection == 2 {localBoxes}
                        if selection >= 3 && account.profile != nil {
                            SyncBar()
                            gallery(selection == 3 ? account.owned : account.bookmarked)
                        }
                    }
                }
                if !shelves.isEmpty { gallery(shelves) }
                if !items.isEmpty { ShowGrid(items:items,open:open) }
                if busy {ProgressView().frame(maxWidth:.infinity)}
                else if !error.isEmpty {Retry(message:error) { retry += 1 }}
                else if more {Button(L("Yana ko‘rsatish", "Show more", "Показать ещё")) {page += 1}.buttonStyle(Pill()).frame(maxWidth:.infinity)}
                else if items.isEmpty && shelves.isEmpty && people.isEmpty && (shelf != nil || tab == .calendar || (tab == .collections && selection == 0) || (tab == .profile && (userID != 0 || !query.isEmpty))) {
                    Text(L("Ochiq ma’lumot topilmadi.", "No public data.", "Нет открытых данных.")).foregroundStyle(.secondary)
                }
            }.frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,30).padding(.bottom,30)
        }.id("\(shelf?.id ?? 0)-\(userID)-\(selection)")
        .onChange(of:account.profile?.id) {
            local = false; userID = 0; page = 0; text = ""; person = nil; selection = 0; shelves = []; items = []
        }
        .task(id:key) { await load() }
        .alert(L("Kolleksiya nomi", "Collection name", "Название коллекции"),isPresented:Binding(get:{renaming != nil},set:{if !$0 {renaming = nil}}),presenting:renaming) { b in
            TextField(L("Nomi", "Name", "Название"),text:$editName)
            Button(L("Bekor qilish", "Cancel", "Отмена"),role:.cancel) {}
            Button(L("Saqlash", "Save", "Сохранить")) {
                let name = editName.trimmingCharacters(in:.whitespacesAndNewlines)
                if !name.isEmpty, let idx = extra.boxes.firstIndex(where:{$0.id == b.id}) {extra.boxes[idx].name = name}
            }
        }
        .alert(L("Kolleksiya o‘chirilsinmi?", "Delete collection?", "Удалить коллекцию?"),isPresented:Binding(get:{removing != nil},set:{if !$0 {removing = nil}}),presenting:removing) { b in
            Button(L("Bekor qilish", "Cancel", "Отмена"),role:.cancel) {}
            Button(L("O‘chirish", "Delete", "Удалить"),role:.destructive) {extra.boxes.removeAll{$0.id == b.id}}
        } message:{ b in Text(L("«\(b.name)» faqat shu Mac’dan o‘chiriladi.", "Remove «\(b.name)» from this Mac only.", "«\(b.name)» будет удалена только с этого Mac.")) }
    }
}

#endif
