import SwiftUI
import Foundation

final class NoRedirect:NSObject,URLSessionTaskDelegate {
    func urlSession(_ session:URLSession,task:URLSessionTask,willPerformHTTPRedirection response:HTTPURLResponse,newRequest request:URLRequest,completionHandler:@escaping (URLRequest?)->Void) { completionHandler(nil) }
}
@MainActor final class Account:ObservableObject {
    @Published private(set) var profile:Person?
    @Published var revision = 0
    @Published var history:[RemoteVisit] = []
    @Published var owned:[Shelf] = []
    @Published var bookmarked:[Shelf] = []
    @Published var syncing = false
    @Published var syncError = ""
    @Published var sessionError = ""
    @Published var refreshed:Date?
    var generation = 0
    private var token = ""
    let persist:Bool
    private let session:URLSession
    init(config:URLSessionConfiguration = .ephemeral, persist:Bool = true) {
        self.persist = persist
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.timeoutIntervalForRequest = 20
        session = URLSession(configuration:config,delegate:NoRedirect(),delegateQueue:nil)
    }
    func submit(_ req:URLRequest) async throws -> Row {
        let data:Data
        let response:URLResponse
        do { (data,response) = try await session.data(for:req) }
        catch {throw ServiceError(L("Anixart bilan aloqa uzildi. Internetni tekshiring.", "Check your connection to Anixart.", "Проверьте соединение с Anixart."))}
        try Task.checkCancellation()
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let row = try? JSONSerialization.jsonObject(with:data) as? Row, let code = row["code"] as? Int else {
            throw ServiceError(L("Anixart so‘rovni qabul qilmadi.", "Request rejected.", "Запрос отклонён."))
        }
        if code == 1, req.url?.path.hasPrefix("/collection/all/profile/") == true, let list = row["content"] as? [Any],list.isEmpty {return row}
        if req.url?.path.hasPrefix("/auth/qr/") == true && code != 0 {
            switch code {
            case 2:throw ServiceError(L("QR muddati tugadi. Yangi QR oling.", "QR expired. Get a new code.", "Получите новый QR-код."))
            case 3:throw ServiceError(L("Telefonda kirish rad etildi.", "Sign-in declined on phone.", "Вход отклонён на телефоне."))
            case 4,6:throw ServiceError(L("Urinishlar ko‘paydi. Birozdan keyin qayta urinib ko‘ring.", "Too many attempts. Try again later.", "Слишком много попыток. Повторите позже."))
            default:throw ServiceError(L("Kirish tasdiqlanmadi.", "Sign-in not confirmed.", "Вход не подтверждён."))
            }
        }
        switch code {
        case 0:return row
        case 2 where req.url?.path == "/auth/signIn":throw ServiceError(L("Anixart bu loginni topmadi. Akkauntga bog‘langan email bilan ham kirish mumkin.", "Login not found. Try your email.", "Логин не найден. Попробуйте почту."))
        case 3 where req.url?.path == "/auth/signIn":throw ServiceError(L("Anixart parolni qabul qilmadi.", "Incorrect password.", "Неверный пароль."))
        case 401:throw ServiceError(L("Sessiya tugagan. Qaytadan kiring.", "Session expired. Sign in again.", "Сессия истекла. Войдите снова."))
        default:throw ServiceError(L("Anixart bu so‘rovni bajarmadi (\(code)).", "Anixart error (\(code))", "Ошибка Anixart (\(code))"))
        }
    }
    func login(_ name:String,_ password:String) async throws {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn:"-._~"))
        guard !name.isEmpty, !password.isEmpty, let u = name.addingPercentEncoding(withAllowedCharacters:allowed),
              let p = password.addingPercentEncoding(withAllowedCharacters:allowed) else {throw ServiceError(L("Login va parolni kiriting.", "Enter login and password.", "Введите логин и пароль."))}
        var req = URLRequest(url:URL(string:"https://api-s.anixsekai.com/auth/signIn")!)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded",forHTTPHeaderField:"Content-Type")
        req.httpBody = Data("login=\(u)&password=\(p)".utf8)
        let result = try await submit(req)
        try acceptLogin(result)
    }
    func acceptLogin(_ result:Row) throws {
        guard let person = Person(result["profile"] as? Row ?? [:]),
              let key = (result["profileToken"] as? Row)?["token"] as? String, !key.isEmpty else {
            throw ServiceError(L("Sessiya tasdiqlanmadi. Akkauntga kirilmadi.", "Session not verified.", "Сессия не подтверждена."))
        }
        sessionError = ""
        if persist && !SessionStore.save(person.id,key) {sessionError = L("Sessiyani Keychain’da saqlab bo‘lmadi", "Could not save session in Keychain", "Не удалось сохранить сессию в Связке ключей")}
        token = key
        profile = person
        revision += 1
    }
    func restore() async {
        guard profile == nil, let (id,key) = SessionStore.read() else {return}
        var url = URLComponents(string:"https://api-s.anixsekai.com/profile/\(id)")!
        url.queryItems = [URLQueryItem(name:"token",value:key)]
        do {
            let row = try await submit(URLRequest(url:url.url!))
            guard profile == nil, let p = Person(row["profile"] as? Row ?? [:]),p.id == id, row["is_my_profile"] as? Bool == true else {return}
            token = key;profile = p;revision += 1
        } catch {sessionError = L("Sessiyani tiklab bo‘lmadi. Qayta kiring.", "Could not restore session. Sign in again.", "Войдите заново.")}
    }
    func refreshProfile() async throws {
        guard let id = profile?.id else {return}
        let data = try await load("profile/\(id)")
        guard let person = Person(data["profile"] as? Row ?? [:]), person.id == id else {throw ServiceError(L("Profil mos kelmadi", "Profile mismatch", "Профиль не совпадает"))}
        profile = person
    }
    func logout() {
        if persist && !SessionStore.remove() {sessionError = L("Keychain sessiyasini o‘chirish amalga oshmadi", "Could not delete Keychain session", "Не удалось удалить сессию из Связки ключей")}
        generation += 1; syncing = false; history = []; owned = []; bookmarked = []; refreshed = nil; syncError = ""
        profile = nil; token = ""; revision += 1
    }
    func load(_ path:String,sort:Bool = false,releaseID:Int? = nil,body:Row? = nil) async throws -> Row {
        guard !token.isEmpty, let id = profile?.id else {throw ServiceError(L("Avval akkauntga kiring.", "Sign in first.", "Сначала войдите."))}
        var url = URLComponents()
        url.scheme = "https"; url.host = "api-s.anixsekai.com"; url.path = "/"+path
        url.queryItems = [URLQueryItem(name:"token",value:token)] + (sort ? [URLQueryItem(name:"sort",value:"1")]:[])
        if let releaseID {url.queryItems?.append(URLQueryItem(name:"release_id",value:String(releaseID)))}
        guard let target = url.url else {throw ServiceError(L("Manzil topilmadi.", "Address not found.", "Адрес не найден."))}
        var request = URLRequest(url:target)
        if let body {
            request.httpMethod = "POST"
            request.setValue("application/json",forHTTPHeaderField:"Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject:body)
        }
        let data = try await submit(request)
        guard profile?.id == id else {throw CancellationError()}
        return data
    }
}
#if os(macOS)
struct SignIn:View {
    @EnvironmentObject var account:Account
    @State private var phone = true
    @State private var login = ""
    @State private var password = ""
    @State private var busy = false
    @State private var error = ""
    @Environment(\.dismiss) var dismiss
    func signIn() {
        guard !busy else {return}
        busy = true
        error = ""
        Task {
            defer { password = ""; busy = false }
            do {try await account.login(login.trimmingCharacters(in:.whitespacesAndNewlines),password);dismiss()}
            catch {self.error = error.localizedDescription}
        }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:16) {
            Label(L("Anixart akkauntiga kirish", "Sign in to Anixart", "Вход в Anixart"),systemImage:"person.crop.circle").font(.title2.bold())
            Picker(L("Kirish usuli", "Sign-in method", "Способ входа"),selection:$phone) {
                Text(L("Telefon · Google / Telegram", "Phone · Google / Telegram", "Телефон · Google / Telegram")).tag(true)
                Text(L("Parol", "Password", "Пароль")).tag(false)
            }.labelsHidden().pickerStyle(.segmented)
            if phone {
                PhoneLogin()
                Button(L("Yopish", "Close", "Закрыть")) {dismiss()}.keyboardShortcut(.cancelAction)
            } else {
            Text(L("Norasmiy Mac klienti. Login va parol HTTPS orqali api-s.anixsekai.com serveriga yuboriladi. Parol diskka yozilmaydi. Sessiya Mac Keychain’da saqlanadi. Ko‘rilgan qismlar Anixart tarixiga yoziladi.", "Unofficial Mac client. Credentials are sent to api-s.anixsekai.com via HTTPS. The password is not saved. Keychain stores the session. Episodes are saved to Anixart history.", "Неофициальный клиент. Логин и пароль отправляются на api-s.anixsekai.com по HTTPS. Пароль не сохраняется. Сессия хранится в Связке ключей. Серии добавляются в историю Anixart.")).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            TextField(L("Login yoki email", "Login or email", "Логин или почта"),text:$login).textContentType(.username)
            SecureField(L("Parol", "Password", "Пароль"),text:$password).textContentType(.password).onSubmit(signIn)
            if !error.isEmpty {Text(error).foregroundStyle(coral)}
            HStack {
                Button(L("Bekor qilish", "Cancel", "Отмена")) {dismiss()}.keyboardShortcut(.cancelAction)
                Spacer()
                if busy {ProgressView().controlSize(.small)}
                Button(L("Kirish", "Sign in", "Войти"),action:signIn).buttonStyle(Pill(active:true)).disabled(login.isEmpty || password.isEmpty)
            }
            }
        }.textFieldStyle(.roundedBorder).controlSize(.large).padding(22).frame(width:456).disabled(busy).interactiveDismissDisabled(busy)
    }
}
struct CloudProfile:View {
    @EnvironmentObject var account:Account
    let profile:Person
    let open:(Int)->Void
    let viewShelf:(Shelf)->Void
    @State private var section = -1
    @State private var page = 0
    @State private var busy = false
    @State private var problem = ""
    @State private var more = false
    @State private var items:[Show] = []
    @State private var shelves:[Shelf] = []
    @State private var retry = 0
    let tabs = [L("Tanlanganlar", "Favorites", "Избранное"),L("Tarix", "History", "История"),L("Kolleksiyalar", "Collections", "Коллекции"),L("Saqlangan kolleksiyalar", "Saved collections", "Сохранённые коллекции")] + Extras.names
    func fetch() async {
        busy = true; problem = ""
        if page == 0 {items = []; shelves = []}
        defer { if !Task.isCancelled {busy = false} }
        if section == -1 || (1...3).contains(section) {more = false; return}
        let path:String
        switch section {
        case 0:path = "favorite/all/\(page)"
        case 1:path = "history/\(page)"
        case 2:path = "collection/all/profile/\(profile.id)/\(page)"
        case 3:path = "collectionFavorite/all/\(page)"
        default:path = "profile/list/all/\(section-3)/\(page)"
        }
        do {
            let row = try await account.load(path,sort:section == 0 || section >= 4)
            try Task.checkCancellation()
            let list = row.rows("content")
            var count = 0
            if section == 2 || section == 3 {
                var ids = Set(shelves.map(\.id))
                let fresh = list.compactMap(Shelf.init).filter{ids.insert($0.id).inserted}
                shelves += fresh; count = fresh.count
            } else {
                var ids = Set(items.map(\.id))
                let fresh = list.compactMap{Show($0["release"] as? Row ?? $0)}.filter{ids.insert($0.id).inserted}
                items += fresh; count = fresh.count
            }
            more = count > 0 && (page+1)*25 < row.number("total_count")
        } catch {if !Task.isCancelled {problem = error.localizedDescription}}
    }
    var body:some View {
        VStack(alignment:.leading,spacing:18) {
            HStack {
                Button(L("Statistika", "Statistics", "Статистика")) {section = -1}.buttonStyle(Pill(active:section == -1))
                Button(L("Tarix", "History", "История")) {section = 1}.buttonStyle(Pill(active:section == 1))
                Button(L("Kolleksiyalar", "Collections", "Коллекции")) {section = 3}.buttonStyle(Pill(active:section == 3))
                Picker("Anixart",selection:$section) {
                    Text(L("Statistika", "Statistics", "Статистика")).tag(-1)
                    ForEach(tabs.indices,id:\.self) { i in Text(tabs[i]).tag(i) }
                }.labelsHidden().frame(width:210)
                Spacer()
                Menu { Button(L("Chiqish", "Sign out", "Выйти"),role:.destructive) {account.logout()} } label: {Image(systemName:"gearshape")}.fixedSize()
            }.onChange(of:section) {page = 0}
            SyncBar()
            if section == -1 {
                ProfileStats(profile:profile) {section = $0}
                Divider()
                HStack {
                    Text(L("Tarix", "History", "История")).font(.title.bold())
                    Text(account.history.count.formatted()).foregroundStyle(.secondary)
                }
                HistoryView(open:open)
            } else {
            if section == 1 {HistoryView(open:open)} else {ShowGrid(items:items,open:open)}
            ForEach(section == 2 ? account.owned : section == 3 ? account.bookmarked : shelves) { shelf in
                Button {viewShelf(shelf)} label:{
                    HStack {Text(shelf.title);Spacer();Text(L("\(shelf.count) anime", "\(shelf.count) anime", "\(shelf.count) аниме"));Image(systemName:"chevron.right")}
                        .padding().background(tile,in:RoundedRectangle(cornerRadius:14))
                }.buttonStyle(.plain)
            }
            if busy {ProgressView()}
            else if !problem.isEmpty {Retry(message:problem) {retry += 1}}
            else if more {Button(L("Yana ko‘rsatish", "Show more", "Показать ещё")) {page += 1}}
            else if !(1...3).contains(section) && items.isEmpty && shelves.isEmpty {Text(L("Bu bo‘lim hozir bo‘sh.", "No items yet.", "Здесь пока пусто.")).foregroundStyle(.secondary)}
            }
        }.task(id:"\(section)-\(page)-\(retry)-\(account.revision)") {await fetch()}
    }
}
struct CloudMenu:View {
    let item:Show
    @EnvironmentObject var account:Account
    @State private var busy = false
    @State private var result = ""
    func change(_ choice:Int) {
        busy = true; result = ""
        Task {
            defer {busy = false}
            do {
                let path = choice == 0 ? "favorite/add/\(item.id)":"profile/list/add/\(choice)/\(item.id)"
                _ = try await account.load(path)
                let response = try await account.load("release/\(item.id)")
                let check = response["release"] as? Row ?? [:]
                let ok = choice == 0 ? (check["is_favorite"] as? Bool == true) : check.number("profile_list_status") == choice
                result = ok ? L("Anixart’da saqlandi", "Saved to Anixart", "Сохранено в Anixart"):L("O‘zgarish tasdiqlanmadi", "Change not confirmed", "Изменение не подтверждено")
                account.revision += 1
            } catch { result = error.localizedDescription }
        }
    }
    var body:some View {
        if account.profile != nil {
            HStack {
                Menu(L("Anixart’da saqlash", "Save to Anixart", "Сохранить в Anixart")) {
                    if !account.owned.isEmpty {
                        Menu(L("Kolleksiyaga qo‘shish", "Add to collection", "В коллекцию")) {
                            ForEach(account.owned) { shelf in
                                Button(shelf.title) {
                                    busy = true
                                    Task {
                                        defer {busy = false}
                                        do {
                                            _ = try await account.load("collectionMy/release/add/\(shelf.id)",releaseID:item.id)
                                            await account.sync()
                                            let confirmed = try await account.containsRelease(shelf.id,item.id)
                                            result = confirmed ? L("Kolleksiyada saqlandi", "Saved to collection", "Сохранено в коллекцию"):L("Saqlash tasdiqlanmadi", "Save not confirmed", "Сохранение не подтверждено")
                                        } catch {result = error.localizedDescription}
                                    }
                                }
                            }
                        }
                    }
                    Button(L("Tanlanganlarga qo‘shish", "Add to favorites", "В избранное")) { change(0) }
                    ForEach(Extras.names.indices,id:\.self) { i in Button(Extras.names[i]) {change(i+1)} }
                }.frame(width:170).disabled(busy)
                if busy {ProgressView().controlSize(.small)}
                Text(result).font(.caption)
            }
        }
    }
}

#endif
