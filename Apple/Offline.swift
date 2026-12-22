import SwiftUI
import AVKit
import UniformTypeIdentifiers

@MainActor final class OfflineStore:ObservableObject {
    static let shared = OfflineStore()
    @Published var files:[URL] = []
    @Published var progress = ""
    @Published var error = ""
    var directory:URL {
        FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("Animelab/Offline",isDirectory:true)
    }
    func refresh(){
        files = ((try? FileManager.default.contentsOfDirectory(at:directory,includingPropertiesForKeys:nil,options:.skipsHiddenFiles)) ?? []).sorted{$0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending}
    }
    func save(_ url:URL,name:String) async throws {
        let asset = AVURLAsset(url:url)
        guard let video = try await asset.loadTracks(withMediaType:.video).first,
            try await video.load(.naturalSize).height >= 720,
            try await !asset.loadTracks(withMediaType:.audio).isEmpty,
            try await asset.load(.isPlayable) else {throw ServiceError(L("Ovozli HD video kerak","Playable HD video with audio required","Нужно HD-видео со звуком"))}
        let fm = FileManager.default
        var dir = directory
        try fm.createDirectory(at:dir,withIntermediateDirectories:true)
        var flags = URLResourceValues(); flags.isExcludedFromBackup = true
        try dir.setResourceValues(flags)
        let file = String(name.prefix(56)).replacingOccurrences(of:"/",with:"-")
        let dest = dir.appendingPathComponent(file).appendingPathExtension(url.pathExtension)
        let temp = dir.appendingPathComponent("."+UUID().uuidString)
        try await Task.detached {
            defer {try? fm.removeItem(at:temp)}
            try fm.copyItem(at:url,to:temp)
            try fm.moveItem(at:temp,to:dest)
        }.value
        refresh()
    }
    func start(_ list:[Episode],title:String) async {
        guard progress.isEmpty else {return}
        error = ""
        defer {progress = ""}
        for (i,e) in list.enumerated(){
            progress = "\(i+1) / \(list.count) · \(title)"
            do {
                let (url,response) = try await URLSession.shared.download(from:e.url)
                defer {try? FileManager.default.removeItem(at:url)}
                guard (response as? HTTPURLResponse)?.statusCode == 200,response.url?.scheme == "https" else {throw URLError(.badServerResponse)}
                let file = url.appendingPathExtension(e.url.pathExtension)
                try FileManager.default.moveItem(at:url,to:file)
                defer {try? FileManager.default.removeItem(at:file)}
                try await save(file,name:"\(String(title.prefix(37))) · \(e.id)")
            } catch {self.error = error.localizedDescription;break}
        }
    }
}
struct SaveEpisodes:View {
    let episodes:[Episode]
    let title:String
    @ObservedObject private var store = OfflineStore.shared
    @State private var selected = Set<Int>()
    var eligible:[Episode] {episodes.filter{!$0.embedded && $0.downloadAllowed && ["mp4","mov","m4v"].contains($0.url.pathExtension.lowercased())}}
    var body:some View {
        DisclosureGroup(L("Oflayn ko‘rish","Offline","Офлайн")+" · HD") {
            if eligible.isEmpty {
                Text(L("Manbada bevosita yuklash yo‘q","No direct download available","Нет прямой загрузки")).font(.caption)
            } else {
                LazyVGrid(columns:[GridItem(.adaptive(minimum:65))]) {
                    ForEach(eligible){e in Button((selected.contains(e.id) ? "✓ ":"")+String(e.id)){if !selected.insert(e.id).inserted {selected.remove(e.id)}}}
                }
                Button(L("Yuklash","Download","Скачать")+" · \(selected.count)") {
                    let list = eligible.filter{selected.contains($0.id)}
                    Task{await store.start(list,title:title)}
                }.disabled(selected.isEmpty || !store.progress.isEmpty)
                Text(store.progress+store.error).font(.caption)
            }
            Link("Дубляжная ↗",destination:URL(string:"https://t.me/dublyajnaya")!)
            Link("MKV ↗",destination:URL(string:"https://t.me/+-k3685YNNy40ODUy")!)
        }
    }
}
struct OfflineShelf:View {
    @ObservedObject private var store = OfflineStore.shared
    @State private var importing = false
    @State private var player:AVPlayer?
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text(L("Oflayn ko‘rish","Offline","Офлайн")+" · \(store.files.count)").font(.headline)
                Spacer()
                Button("+ HD"){importing = true}
            }
            if !store.progress.isEmpty || !store.error.isEmpty {Text(store.progress+store.error).font(.caption)}
            ForEach(store.files,id:\.self){url in
                Button("▶  "+url.lastPathComponent){player = AVPlayer(url:url)}
            }
        }.onAppear{store.refresh()}
        .fileImporter(isPresented:$importing,allowedContentTypes:[.mpeg4Movie,.quickTimeMovie,.init(filenameExtension:"m4v")!]) { result in
            Task {
                do {
                    let file = try result.get()
                    let scoped = file.startAccessingSecurityScopedResource()
                    defer {if scoped {file.stopAccessingSecurityScopedResource()}}
                    store.error = ""
                    try await store.save(file,name:file.deletingPathExtension().lastPathComponent)
                } catch {store.error = error.localizedDescription}
            }
        }.sheet(isPresented:Binding(get:{player != nil},set:{if !$0 {player?.pause();player = nil}})){
            VStack {
                Button(L("Yopish","Close","Закрыть")){player?.pause();player = nil}
                VideoPlayer(player:player).onAppear{player?.play()}
            }.padding()
            #if os(macOS)
            .frame(width:820,height:510)
            #endif
        }
    }
}
