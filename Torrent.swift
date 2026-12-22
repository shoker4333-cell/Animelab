import SwiftUI

enum Magnet {
    static var tool:URL? {
        ["/opt/homebrew/bin/aria2c","/usr/local/bin/aria2c"].first{FileManager.default.isExecutableFile(atPath:$0)}.map{URL(fileURLWithPath:$0)}
    }
    static func resolve(_ url:URL) async throws -> URL {
        if url.scheme == "magnet",Choice.valid(url) {return url}
        guard let tool else {throw URLError(.unsupportedURL)}
        let file:URL
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+".torrent")
        defer {if fileExists(tmp) {try? FileManager.default.removeItem(at:tmp)}}
        if url.isFileURL {
            guard url.pathExtension.lowercased() == "torrent" else {throw URLError(.badURL)}
            file = url
        } else {
            guard url.scheme == "https",Choice.valid(url) else {throw URLError(.badURL)}
            let session = URLSession(configuration:.ephemeral,delegate:NoRedirect(),delegateQueue:nil)
            defer {session.finishTasksAndInvalidate()}
            let (bytes,response) = try await session.bytes(from:url)
            guard (response as? HTTPURLResponse)?.statusCode == 200,response.expectedContentLength < 8_388_608 else {throw URLError(.badServerResponse)}
            var data = Data()
            for try await byte in bytes {
                guard data.count < 8_388_608 else {throw URLError(.dataLengthExceedsMaximum)}
                data.append(byte)
            }
            guard data.first == 100 else {throw URLError(.cannotParseResponse)}
            try data.write(to:tmp,options:.withoutOverwriting)
            file = tmp
        }
        return try await Task.detached {
            let p = Process(), pipe = Pipe()
            p.executableURL = tool
            p.arguments = ["--no-conf","--show-files",file.path]
            p.environment = ["LC_ALL":"C","PATH":"/usr/bin:/bin"]
            p.standardOutput = pipe;p.standardError = FileHandle.nullDevice
            try p.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            p.waitUntilExit()
            let lines = String(decoding:data,as:UTF8.self).components(separatedBy:"\n")
            guard p.terminationStatus == 0,
                  let line = lines.last(where:{$0.hasPrefix("Magnet URI: magnet:?")}),
                  let magnet = URL(string:String(line.dropFirst("Magnet URI: ".count))), Choice.valid(magnet) else {throw URLError(.cannotParseResponse)}
            return magnet
        }.value
    }
    static func fileExists(_ url:URL)->Bool {FileManager.default.fileExists(atPath:url.path)}
    static func arguments(_ url:URL,_ dir:URL)->[String] {
        ["--no-conf","--stop-with-process=\(ProcessInfo.processInfo.processIdentifier)","--dir="+dir.path,
         "--seed-time=0","--file-allocation=none","--allow-overwrite=false","--auto-file-renaming=false",
         "--continue=true","--enable-color=false","--summary-interval=1","--console-log-level=warn",
         "--show-console-readout=true","--bt-save-metadata=true","--bt-load-saved-metadata=true",url.absoluteString]
    }
}

@MainActor final class Transfers:ObservableObject {
    static let shared = Transfers()
    @Published var running = false
    @Published var title = ""
    @Published var status = ""
    @Published var percent:Int?
    @Published var folder:URL?
    private var process:Process?
    private var cancelled = false
    func start(_ url:URL,title:String,dir:URL) {
        guard !running,Choice.valid(url),url.scheme == "magnet",let tool = Magnet.tool else {return}
        let p = Process(),pipe = Pipe()
        self.title = title;folder = dir;percent = nil;cancelled = false
        running = true;process = p
        status = L("Manbalar qidirilmoqda…","Finding peers…","Поиск пиров…")
        p.executableURL = tool
        p.arguments = Magnet.arguments(url,dir)
        p.standardOutput = pipe;p.standardError = pipe
        let pid = ObjectIdentifier(p)
        pipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            if data.isEmpty {handle.readabilityHandler = nil;return}
            let text = String(decoding:data,as:UTF8.self)
            guard let range = text.range(of:#"\d{1,3}(?=%)"#,options:[.regularExpression,.backwards]),let value = Int(text[range]) else {return}
            Task { @MainActor in
                guard let current = self.process,ObjectIdentifier(current) == pid else {return}
                self.percent = value
                self.status = L("Yuklanmoqda","Downloading","Загрузка")
            }
        }
        p.terminationHandler = { proc in
            let success = proc.terminationStatus == 0
            Task { @MainActor in
                guard self.process === proc else {return}
                self.process = nil;self.running = false
                self.status = self.cancelled ? L("To‘xtatildi","Stopped","Остановлено") : success ? L("Yuklandi","Downloaded","Загружено") : L("Yuklanmadi. Manba va diskni tekshiring.","Check source and disk space.","Проверьте источник и место на диске.")
                if success && !self.cancelled {self.percent = 100}
            }
        }
        do {try p.run()} catch {process = nil;running = false;status = error.localizedDescription}
    }
    func stop() {if let p = process,p.isRunning {cancelled = true;p.interrupt()}}
}

struct TransferBadge:View {
    @ObservedObject var job = Transfers.shared
    @State private var visible = false
    var body:some View {
        if !job.title.isEmpty {
            Button {visible.toggle()} label:{
                Image(systemName:"arrow.down.circle.fill").foregroundStyle(coral).font(.title2)
                if let value = job.percent {Text("\(value)%")}
            }.buttonStyle(.plain).popover(isPresented:$visible) {
                VStack(alignment:.leading,spacing:12){
                    Text(job.title).font(.headline).lineLimit(3)
                    Text(job.status)
                    if job.running {
                        ProgressView(value:job.percent.map{Double($0)},total:100)
                        Button(L("To‘xtatish","Stop","Остановить")){job.stop()}
                    }
                    if let folder = job.folder {Button(L("Papkani ochish","Open folder","Открыть папку")){NSWorkspace.shared.open(folder)}}
                }.padding().frame(width:320)
            }
        }
    }
}

struct TorrentSheet:View {
    let item:Choice
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var job = Transfers.shared
    @State private var magnet:URL?
    @State private var error = false
    var body:some View {
        VStack(alignment:.leading,spacing:16) {
            Text(item.title).font(.title2.bold()).lineLimit(3)
            Text(L("P2P tarmog‘ida IP manzilingiz ko‘rinadi va yuklash vaqtida fayl bo‘laklari ulashiladi. Faqat ruxsat berilgan materialni yuklang.","Peers can see your IP and receive pieces while you download. Download only content you have permission to use.","Участники сети видят ваш IP и получают части файлов при загрузке. Скачивайте только разрешённые материалы.")).foregroundStyle(.secondary)
            if Magnet.tool == nil {Text("Homebrew · brew install aria2").textSelection(.enabled)}
            if let magnet {
                Text(String(magnet.absoluteString.prefix(60))+"…").font(.caption.monospaced()).foregroundStyle(.secondary)
                Button(L("Magnet havolani nusxalash","Copy magnet link","Скопировать magnet")) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(magnet.absoluteString,forType:.string)
                }
                if job.running {Text(job.status+" · "+job.title).lineLimit(2)}
                Button(L("Papka tanlash va yuklash","Choose folder and download","Выбрать папку и скачать")) {
                    let panel = NSOpenPanel()
                    panel.canChooseDirectories = true;panel.canChooseFiles = false;panel.canCreateDirectories = true
                    if panel.runModal() == .OK,let dir = panel.url,!job.running {
                        job.start(magnet,title:item.title,dir:dir)
                        dismiss()
                    }
                }.buttonStyle(Pill(active:true)).disabled(job.running || Magnet.tool == nil)
            } else if error {Text(L("Magnet olinmadi. Manbani tekshiring.","Could not resolve magnet. Check the source.","Не удалось получить magnet. Проверьте источник."))}
            else {ProgressView().controlSize(.small)}
            HStack {
                Button(L("Yopish","Close","Закрыть")){dismiss()}.keyboardShortcut(.cancelAction)
                Spacer()
                if NSWorkspace.shared.urlForApplication(toOpen:item.url) != nil {
                    Button(L("Tashqarida ochish","Open externally","Открыть отдельно")){NSWorkspace.shared.open(item.url)}
                }
            }
        }.padding(24).frame(width:510)
        .task {do {magnet = try await Magnet.resolve(item.url)} catch {self.error = true}}
    }
}

enum DubSearch {
    static func matches(_ text:String)->Bool {
        text.range(of:#"(?i)(?<![\p{L}\d])(?:дубляжная|dublyazhnaya|dublyajnaya|dubliajnaia)(?![\p{L}\d])"#,options:.regularExpression) != nil
    }
    static func hd(_ title:String)->Bool {
        title.range(of:#"(?i)(?<!\d)(720|1080|1440|2160|4320)p(?!\d)"#,options:.regularExpression) != nil
    }
    static func read(_ address:String,cp:Bool = false) async throws -> String {
        guard let url = URL(string:address) else {throw URLError(.badURL)}
        let session = URLSession(configuration:.ephemeral,delegate:NoRedirect(),delegateQueue:nil)
        defer {session.finishTasksAndInvalidate()}
        let (data,response) = try await session.data(for:URLRequest(url:url,timeoutInterval:12))
        guard (response as? HTTPURLResponse)?.statusCode == 200,let html = String(data:data,encoding:cp ? .windowsCP1251:.utf8) else {throw URLError(.badServerResponse)}
        return html
    }
    static func choice(_ title:String,_ html:String)->Choice? {
        guard let hash = Channel.dub.matches(html,#"href=.magnet:\?xt=urn:btih:([0-9a-f]{40})\b"#).first?.first,
              let url = URL(string:"magnet:?xt=urn:btih:"+hash.lowercased()),Choice.valid(url) else {return nil}
        return Choice(title:title,url:url)
    }
    static func parse(_ html:String,year:String,nyaa:Bool)->[Choice] {
        Channel.dub.matches(html,#"<tr\b[^>]*>(.*?)</tr>"#).compactMap { row in
            let title = Channel.dub.clean(row[0])
            guard matches(title),hd(title),year.isEmpty || title.range(of:#"\((19|20)[0-9]{2}\)"#,options:.regularExpression) == nil || title.contains(year) else {return nil}
            return choice((nyaa ? "Nyaa · ":"RuTor · ")+title,row[0])
        }
    }
    static func search(_ item:Show,_ source:Int) async throws -> [Choice] {
        let text = source == 0 || item.original.isEmpty ? item.title:item.original
        let term = String(text.prefix(while:{$0 != ":"})).trimmingCharacters(in:.whitespaces)
        guard !term.isEmpty,let q = term.addingPercentEncoding(withAllowedCharacters:.alphanumerics) else {return []}
        if source != 2 {
            let html = try await read(source == 0 ? "https://rutor.info/search/0/10/000/0/"+q:"https://nyaa.si/?f=0&c=1_0&q="+q)
            return parse(html,year:item.year,nyaa:source == 1)
        }
        let base = "https://nnmclub.to/forum/"
        let html = try await read(base+"tracker.php?nm="+q,cp:true)
        var output:[Choice] = []
        var checked = 0
        for row in Channel.dub.matches(html,#"<tr\b[^>]*>(.*?)</tr>"#) where row[0].contains("Аниме с озвучкой") {
            guard let pair = Channel.dub.matches(row[0],#"href="(viewtopic\.php\?t=\d+)"[^>]*>(.*?)</a>"#).first else {continue}
            let title = Channel.dub.clean(pair[1])
            guard hd(title),item.year.isEmpty || title.contains(item.year) else {continue}
            try Task.checkCancellation()
            if checked == 5 {break}
            checked += 1
            let page = try await read(base+pair[0],cp:true)
            guard let post = Channel.dub.matches(page,#"class="postbody[^"]*"[^>]*>(.*?)</td>"#).first?.first,
                  matches(Channel.dub.clean(post)),let result = choice("NNM-Club · "+title,page) else {continue}
            output.append(result)
        }
        return output
    }
}
struct DubPanel:View {
    let item:Show
    @State private var rows:[Choice] = []
    @State private var busy = false
    @State private var selected:Choice?
    @State private var done = false
    @State private var errors:[String] = []
    func reload() async {
        guard !busy else {return}
        busy = true;rows = [];errors = []
        defer {busy = false;done = true}
        await withTaskGroup(of:(Int,[Choice]?).self){group in
            for i in 0...2 {group.addTask{(i,try? await DubSearch.search(item,i))}}
            for await (index,list) in group {
                if let list {
                    for r in list where !rows.contains(where:{$0.id == r.id}) {rows.append(r)}
                } else {errors.append(["RuTor","Nyaa","NNM-Club"][index])}
            }
        }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text("RU · Дубляжная · 720p+").font(.headline)
                Button("↻") {Task{await reload()}}.disabled(busy)
                if busy {ProgressView().controlSize(.small)}
                Link("Дубляжная ↗",destination:URL(string:"https://t.me/dublyajnaya")!)
            }
            if !errors.isEmpty {Text(L("Ulanmadi","Unavailable","Недоступно")+" · "+errors.joined(separator:", ")).foregroundStyle(.secondary)}
            if done && !busy && rows.isEmpty {Text(L("Mos reliz topilmadi","No matching release","Нет подходящих раздач"))}
            ForEach(rows){r in Button {selected = r} label:{Label(r.title,systemImage:"arrow.down.circle").multilineTextAlignment(.leading)}}
        }.task{await reload()}.sheet(item:$selected){item in TorrentSheet(item:item)}
    }
}
