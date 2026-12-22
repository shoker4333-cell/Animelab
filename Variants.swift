import SwiftUI
import UniformTypeIdentifiers

enum Channel:String,CaseIterable,Codable {
    case jam = "Jam Club", dub = "AniDUB · Torrent"
    var host:String {self == .jam ? "jam-club.tv":"tr.anidub.com"}
    func search(_ title:String)->URL {
        var parts = URLComponents(string:"https://\(host)/index.php")!
        parts.queryItems = [URLQueryItem(name:"do",value:"search"),URLQueryItem(name:"subaction",value:"search"),URLQueryItem(name:"story",value:String(title.prefix(60)))]
        parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of:"+",with:"%2B")
        return parts.url!
    }
    func read(_ url:URL) async throws -> String {
        guard url.host == host,url.scheme == "https" else {throw URLError(.badURL)}
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.timeoutIntervalForRequest = 15
        let session = URLSession(configuration:config,delegate:NoRedirect(),delegateQueue:nil)
        defer {session.finishTasksAndInvalidate()}
        let (data,response) = try await session.data(from:url)
        guard (response as? HTTPURLResponse)?.statusCode == 200, let text = String(data:data,encoding:.utf8) else {throw URLError(.badServerResponse)}
        return text
    }
    func matches(_ html:String,_ pattern:String)->[[String]] {
        guard let re = try? NSRegularExpression(pattern:pattern,options:[.caseInsensitive,.dotMatchesLineSeparators]) else {return []}
        let input = html as NSString
        return re.matches(in:html,range:NSRange(location:0,length:input.length)).map { match in
            (1..<match.numberOfRanges).map {input.substring(with:match.range(at:$0))}
        }
    }
    func clean(_ raw:String)->String {
        raw.replacingOccurrences(of:"<[^>]+>",with:"",options:.regularExpression)
            .replacingOccurrences(of:"&quot;",with:"\"").replacingOccurrences(of:"&amp;",with:"&")
            .replacingOccurrences(of:"&nbsp;",with:" ").replacingOccurrences(of:"\\s+",with:" ",options:.regularExpression)
            .trimmingCharacters(in:.whitespacesAndNewlines)
    }
    func results(_ html:String,query:String)->[Choice] {
        let pattern = self == .jam ? #"<a\b[^>]*class="[^"]*jamclub-item__title[^"]*"[^>]*href="([^"]+)"[^>]*>(.*?)</a>"# : #"<h2>\s*<a\s+href="([^"]+)"[^>]*>(.*?)</a>"#
        var seen = Set<URL>()
        var items:[Choice] = []
        for pair in matches(html,pattern) {
            let title = clean(pair[1])
            guard !title.isEmpty,let url = URL(string:pair[0],relativeTo:URL(string:"https://\(host)/"))?.absoluteURL,
                  url.scheme == "https",url.host == host,url.user == nil,url.password == nil,url.port == nil,
                  url.path.hasSuffix(".html"),seen.insert(url).inserted else {continue}
            let item = Choice(title:title,url:url)
            if title.localizedCaseInsensitiveContains(query) {items.insert(item,at:0)} else {items.append(item)}
        }
        return items
    }
    func detail(_ html:String,for item:Choice)->Choice {
        var result = item
        let pattern = self == .jam ? #"В переводе:</span>(.*?)</li>"# : #"Озвучивание:\s*</b>\s*<span>(.*?)</span>"#
        if let line = matches(html,pattern).first?.first {
            result.voices = clean(line).components(separatedBy:",").map{clean($0)}.filter{!$0.isEmpty}
        }
        if self == .dub {
            for pair in matches(html,#"href="(/engine/download\.php\?id=\d+)"[^>]*>(.*?)</a>"#) {
                if let url = URL(string:"https://\(host)"+pair[0]),!result.downloads.contains(url) { result.downloads.append(url) }
            }
        }
        return result
    }
}

struct Choice:Identifiable,Codable {
    var id:URL {url}
    let title:String
    let url:URL
    var voices:[String] = []
    var downloads:[URL] = []
    static func valid(_ url:URL)->Bool {
        if url.scheme == "https" {return url.host?.isEmpty == false && url.user == nil && url.password == nil}
        if url.scheme == "magnet" {
            return URLComponents(url:url,resolvingAgainstBaseURL:false)?.queryItems?.contains {
                $0.name == "xt" && $0.value?.range(of:#"^urn:(btih:([0-9a-f]{40}|[a-z2-7]{32})|btmh:1220[0-9a-f]{64})$"#,options:[.regularExpression,.caseInsensitive]) != nil
            } == true
        }
        return false
    }
}

struct VariantPanel:View {
    let show:Show
    let channel:Channel?
    @State private var query = ""
    @State private var items:[Choice] = []
    @State private var selected:Choice?
    @State private var saved:[Choice] = []
    @State private var name = ""
    @State private var link = ""
    @State private var busy = false
    @State private var message = ""
    @State private var viewer:Choice?
    @State private var confirm:Choice?
    @State private var request:Task<Void,Never>?
    var key:String {"externalVariants.\(show.id)"}
    func save(_ item:Choice,remove:Bool = false) {
        saved.removeAll{$0.id == item.id}
        if !remove {saved.insert(item,at:0)}
        if let data = try? JSONEncoder().encode(saved) {UserDefaults.standard.set(data,forKey:key)}
    }
    func search(_ site:Channel) {
        request?.cancel()
        let term = query.trimmingCharacters(in:.whitespacesAndNewlines)
        items = []; selected = nil; message = "";busy = !term.isEmpty
        guard busy else {return}
        request = Task {
            defer {if !Task.isCancelled {busy = false}}
            do {
                let html = try await site.read(site.search(term))
                try Task.checkCancellation()
                items = site.results(html,query:term)
                if items.isEmpty {message = L("Boshqa nom bilan qidiring.","Try a different title.","Попробуйте другое название.")}
                if let first = items.first,first.title.localizedCaseInsensitiveContains(term) {
                    try await load(site,first)
                }
            } catch {if !Task.isCancelled {message = L("Manba javob bermadi. Qayta urinib ko‘ring.","Source unavailable. Retry.","Источник недоступен. Повторите попытку.")}}
        }
    }
    func load(_ site:Channel,_ item:Choice) async throws {
        let html = try await site.read(item.url)
        try Task.checkCancellation()
        selected = site.detail(html,for:item)
    }
    func select(_ site:Channel,_ item:Choice) {
        request?.cancel();busy = true;message = "";selected = item
        request = Task {
            defer {if !Task.isCancelled {busy = false}}
            do {try await load(site,item)} catch {if !Task.isCancelled {message = L("Tarjimalar yuklanmadi.","Could not load translations.","Не удалось загрузить переводы.")}}
        }
    }
    func launch(_ item:Choice) {
        if item.url.scheme == "magnet" || item.url.pathExtension.lowercased() == "torrent" {confirm = item}
        else if item.url.host == Channel.dub.host {NSWorkspace.shared.open(item.url)}
        else {viewer = item}
    }
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            if let channel {
                HStack {
                    TextField(L("Anime nomi","Anime title","Название аниме"),text:$query).onSubmit{search(channel)}
                    Button(L("Qidirish","Search","Поиск")){search(channel)}
                    if !show.original.isEmpty {
                        Button(L("Asl nom","Original title","Оригинал")){query = show.original;search(channel)}
                    }
                    Link(channel.host,destination:channel.search(query))
                }
                if busy {ProgressView().controlSize(.small)}
                if let item = selected {
                    Text(item.title).font(.title3.bold()).textSelection(.enabled)
                    if !item.voices.isEmpty {Text(item.voices.joined(separator:"   •   ")).font(.headline).foregroundStyle(coral).textSelection(.enabled)}
                    HStack {
                        Button(channel == .jam ? L("Pleyerni ochish","Open player","Открыть плеер"):L("Trekerni ochish","Open tracker","Открыть трекер")) {launch(item)}.buttonStyle(Pill(active:true))
                        let exists = saved.contains{$0.id == item.id}
                        Button(exists ? L("Saqlangan","Saved","Сохранено"):L("Variantni saqlash","Save variant","Сохранить вариант")){save(item)}.disabled(exists || busy)
                        Link(L("Brauzerda ochish","Open in browser","В браузере"),destination:item.url)
                    }
                    if channel == .jam {Text(L("Tarjima va qismni Jam Club pleyerida tanlang.","Pick a dub and episode in the Jam Club player.","Выберите перевод и серию в плеере Jam Club.")).foregroundStyle(.secondary)}
                    if DubSearch.matches(item.voices.joined(separator:" ")+item.title) {
                    ForEach(item.downloads.indices,id:\.self){ i in
                        Button("↓  Magnet  ·  .torrent  ·  \(i+1)") {confirm = Choice(title:item.title,url:item.downloads[i])}
                    }
                }
                }
                ForEach(items.filter{$0.id != selected?.id}) {item in
                    Button {select(channel,item)} label:{HStack { Text(item.title).multilineTextAlignment(.leading);Spacer();Image(systemName:"chevron.right") }.padding(12).background(tile,in:RoundedRectangle(cornerRadius:10))}.buttonStyle(.plain)
                }
            } else {
                HStack {
                    TextField(L("Tarjima nomi","Variant name","Название перевода"),text:$name).frame(width:200)
                    TextField("https://…   /   magnet:?xt=…",text:$link)
                    Button(L("Qo‘shish","Add","Добавить")){
                        guard let u = URL(string:link.trimmingCharacters(in:.whitespacesAndNewlines)),Choice.valid(u) else {message = L("Havolani tekshiring.","Check the link.","Проверьте ссылку.");return}
                        save(Choice(title:name,url:u));name = "";link = "";message = ""
                    }.disabled(name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || link.isEmpty)
                    Button("+ .torrent"){
                        let panel = NSOpenPanel()
                        panel.allowedContentTypes = [UTType(filenameExtension:"torrent") ?? .data]
                        if panel.runModal() == .OK,let file = panel.url,file.pathExtension.lowercased() == "torrent" {save(Choice(title:file.lastPathComponent,url:file))}
                    }
                }
                ForEach(saved) { item in
                    HStack {
                        Button(item.title){launch(item)}.buttonStyle(Pill())
                        Text(item.url.host ?? item.url.scheme ?? "").foregroundStyle(.secondary)
                        Spacer()
                        Button {save(item,remove:true)} label:{Image(systemName:"minus.circle")}.help(L("Variantni olib tashlash","Remove variant","Убрать вариант"))
                    }
                }
            }
            if !message.isEmpty {Text(message).foregroundStyle(coral)}
        }.padding(16).background(tile,in:RoundedRectangle(cornerRadius:16))
        .onAppear {
            saved = ((try? JSONDecoder().decode([Choice].self,from:UserDefaults.standard.data(forKey:key) ?? Data())) ?? []).filter{Choice.valid($0.url) || ($0.url.isFileURL && $0.url.pathExtension.lowercased() == "torrent")}
            query = show.title
            if let channel {search(channel)}
        }.onDisappear{request?.cancel()}
        .sheet(item:$viewer){item in ExternalViewer(item:item)}
        .sheet(item:$confirm){item in TorrentSheet(item:item)}
    }
}

struct ExternalViewer:View {
    let item:Choice
    @Environment(\.dismiss) private var dismiss
    @StateObject private var controls = MediaControl()
    @State private var failed = false
    @AppStorage("blockPlayerAds") var blockAds = true
    @AppStorage("introSeconds") private var seconds = 85
    var body:some View {
        VStack {
            HStack {
                Button(L("Yopish","Close","Закрыть")) {dismiss()}.keyboardShortcut(.cancelAction)
                Text(item.url.host ?? "").bold()
                Spacer()
                Toggle(L("Reklamani bloklash","Block ads","Блокировать рекламу"),isOn:$blockAds)
                Button("Opening +\(seconds)s"){controls.skip(seconds)}.disabled(!controls.ready)
                Link(L("Brauzerda ochish","Open in browser","В браузере"),destination:item.url)
            }.padding()
            if failed {Text(L("Sahifa ochilmadi.","Page unavailable.","Страница недоступна."));Spacer()}
            else {WebPlayer(url:item.url,embedded:false,controls:controls,failed:$failed,blockAds:blockAds).id(blockAds)}
        }.onChange(of:blockAds){failed = false;controls.reset()}.frame(width:min(1060,(NSScreen.main?.visibleFrame.width ?? 1200)-110),height:min(690,(NSScreen.main?.visibleFrame.height ?? 860)-150))
    }
}
