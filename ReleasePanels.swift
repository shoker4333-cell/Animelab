import SwiftUI

struct FranchiseItem:Identifiable {
    let show:Show
    let category:String
    var id:Int {show.id}
    init?(_ row:Row) {
        guard let value = Show(row) else {return nil}
        show = value
        category = (row["category"] as? Row)?.string("name") ?? ""
    }
    static func load(_ row:Row) async throws -> [Self] {
        let preview = row.rows("related_releases").compactMap(Self.init)
        guard let group = row["related"] as? Row,group.number("id")>0 else {return preview}
        var items:[Self] = []
        var seen = Set<Int>()
        for page in 0..<100 {
            let data = try await API.request("related/\(group.number("id"))/\(page)")
            let fresh = data.rows("content").compactMap(Self.init).filter{seen.insert($0.id).inserted}
            items += fresh
            if fresh.isEmpty || items.count >= max(row.number("related_count"),data.number("total_count")) {break}
        }
        return items.isEmpty ? preview : items
    }
}
struct FranchisePanel:View {
    let items:[FranchiseItem]
    let current:Int
    let next:(Int)->Void
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            Text(L("Franshiza  ·  \(items.count)", "Franchise · \(items.count)", "Франшиза · \(items.count)")).font(.title2.bold())
            LazyVStack(spacing:0) {
                ForEach(items) { part in
                    let chosen = part.id == current
                    Button { next(part.id) } label:{
                        HStack(spacing:16) {
                            VStack(spacing:4) {
                                Rectangle().fill(part.id == items.first?.id ? .clear:Color.gray.opacity(0.4)).frame(width:2)
                                Circle().fill(chosen ? coral:Color.gray).frame(width:10,height:10)
                                Rectangle().fill(part.id == items.last?.id ? .clear:Color.gray.opacity(0.4)).frame(width:2)
                            }.frame(width:15,height:105)
                            Art(link:part.show.image).frame(width:58,height:85).clipShape(RoundedRectangle(cornerRadius:8))
                            VStack(alignment:.leading,spacing:7) {
                                Text(part.show.title).font(.system(size:16,weight:.semibold)).fixedSize(horizontal:false,vertical:true)
                                Text([part.category,part.show.year].filter{!$0.isEmpty}.joined(separator:"  ·  ")).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if chosen {Label(L("Hozir ochiq", "Current", "Открыто"),systemImage:"checkmark.circle.fill").foregroundStyle(coral)}
                            else {Image(systemName:"chevron.right").foregroundStyle(.secondary)}
                        }.padding(.horizontal,18).background(chosen ? coral.opacity(0.1):.clear).contentShape(Rectangle())
                    }.buttonStyle(.plain).disabled(chosen)
                }
            }.background(tile,in:RoundedRectangle(cornerRadius:18))
        }
    }
}
struct Still:View {
    let link:String
    @State private var retry = 0
    var body:some View {
        AsyncImage(url:URL(string:link)) { phase in
            if let image = phase.image {image.resizable().scaledToFit()}
            else if phase.error != nil {Button(L("Qayta yuklash", "Reload", "Перезагрузить")) {retry += 1}}
            else {ProgressView()}
        }.id(retry).frame(maxWidth:.infinity,maxHeight:.infinity).background(Color.black)
    }
}
struct Gallery:View {
    let links:[String]
    @State private var index = 0
    @State private var enlarged = false
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            Text(L("Kadrlar  ·  \(links.count)", "Screenshots · \(links.count)", "Кадры · \(links.count)")).font(.title2.bold())
            LazyVGrid(columns:[GridItem(.adaptive(minimum:215),spacing:12)],spacing:12) {
                ForEach(links.indices,id:\.self) { i in
                    Button {index = i; enlarged = true} label:{
                        Art(link:links[i]).aspectRatio(16/9,contentMode:.fit).clipShape(RoundedRectangle(cornerRadius:12))
                    }.buttonStyle(.plain).accessibilityLabel(L("Kadr \(i+1)", "Screenshot \(i+1)", "Кадр \(i+1)"))
                }
            }
        }.sheet(isPresented:$enlarged) {
            VStack {
                Still(link:links[index]).id(index)
                HStack(spacing:20) {
                    Button {index = (index+links.count-1)%links.count} label:{Image(systemName:"chevron.left")}.keyboardShortcut(.leftArrow,modifiers:[])
                    Text("\(index+1) / \(links.count)").monospacedDigit()
                    Button {index = (index+1)%links.count} label:{Image(systemName:"chevron.right")}.keyboardShortcut(.rightArrow,modifiers:[])
                    Spacer()
                    Button(L("Yopish", "Close", "Закрыть")) {enlarged = false}.keyboardShortcut(.cancelAction)
                }.padding()
            }.frame(width:min(940,(NSScreen.main?.visibleFrame.width ?? 1060)-110),height:min(600,(NSScreen.main?.visibleFrame.height ?? 760)-145))
        }
    }
}
struct RatingPanel:View {
    let show:Show
    let row:Row
    @EnvironmentObject var account:Account
    @State private var personal:Row = [:]
    @State private var pending = 0
    @State private var sending = false
    @State private var error = ""
    var votes:Row { personal["vote_count"] == nil ? row:personal }
    let colors:[Color] = [.green,.purple,.indigo,.yellow,.red]
    var counts:[Int] { ["watching_count","plan_count","completed_count","hold_on_count","dropped_count"].map{votes.number($0)} }
    func refresh() async throws {
        let data = try await account.load("release/\(show.id)")
        guard let r = data["release"] as? Row,r.number("id") == show.id else {throw ServiceError(L("Bahoni tekshirib bo‘lmadi.", "Could not verify rating.", "Не удалось проверить оценку."))}
        personal = r
    }
    func send(_ n:Int) {
        sending = true;error = ""
        Task {
            defer {sending = false}
            do {
                _ = try await account.load("release/vote/add/\(show.id)/\(n)")
                try await refresh()
                if personal.number("your_vote") != n {error = L("Baho tasdiqlanmadi. Qayta tekshiring.", "Rating not confirmed. Check again.", "Оценка не подтверждена. Проверьте снова.")}
            } catch {self.error = error.localizedDescription}
        }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            Text(L("Baholar va ro‘yxatlar", "Ratings and lists", "Оценки и списки")).font(.title2.bold())
            VStack(spacing:16) {
                HStack(spacing:36) {
                    VStack(alignment:.leading,spacing:4) {
                        Text(String(format:"%.2f",Double(votes.string("grade")) ?? show.grade)).font(.system(size:46,weight:.bold,design:.rounded))
                        Text(L("\(votes.number("vote_count")) ta baho", "\(votes.number("vote_count")) ratings", "Оценок \(votes.number("vote_count"))")).foregroundStyle(.secondary)
                    }.frame(minWidth:160)
                    VStack(spacing:8) {
                        ForEach([5,4,3,2,1],id:\.self) {n in
                            let value = votes.number("vote_\(n)_count")
                            HStack {
                                Text("\(n)").monospacedDigit()
                                GeometryReader { geo in
                                    Capsule().fill(.gray.opacity(0.3)).overlay(alignment:.leading){
                                        Capsule().fill(coral).frame(width:geo.size.width*min(1,CGFloat(value)/CGFloat(max(1,votes.number("vote_count")))))
                                    }
                                }.frame(height:8)
                                Text("\(value)").monospacedDigit().frame(width:75,alignment:.trailing)
                            }
                        }
                    }
                }
                Divider()
                HStack {
                    Text(L("Sizning bahoyingiz", "Your rating", "Ваша оценка")).font(.headline)
                    Spacer()
                    if account.profile == nil {Text(L("Baholash uchun profilga kiring", "Sign in to rate", "Войдите для оценки")).foregroundStyle(.secondary)}
                    ForEach(1...5,id:\.self) { n in
                        Button {pending = n} label:{
                            Image(systemName:n <= personal.number("your_vote") ? "star.fill":"star").font(.title2).foregroundStyle(.yellow)
                        }.buttonStyle(.plain).disabled(account.profile == nil || sending).help(L("\(n) yulduz", "\(n) stars", "Звёзд \(n)"))
                    }
                }
                if !error.isEmpty {Text(error).foregroundStyle(coral)}
                Divider()
                HStack { Text(L("Ro‘yxatlarda", "In lists", "В списках")).font(.headline);Spacer();Text("\(counts.reduce(0,+))").bold() }
                GeometryReader { g in
                    HStack(spacing:0) {
                        ForEach(0..<5,id:\.self) { n in colors[n].frame(width:g.size.width*CGFloat(counts[n])/CGFloat(max(1,counts.reduce(0,+)))) }
                    }.clipShape(Capsule())
                }.frame(height:11)
                HStack {
                    ForEach(0..<5,id:\.self) { n in
                        Circle().fill(colors[n]).frame(width:9,height:9)
                        Text(Extras.names[n]+"  "+counts[n].formatted()).font(.callout)
                        if n < 4 {Spacer()}
                    }
                }
            }.padding(22).background(tile,in:RoundedRectangle(cornerRadius:18))
        }.task(id:account.profile?.id) {
            personal = [:]
            if account.profile != nil {
                do {try await refresh()} catch {self.error = L("Shaxsiy baho yuklanmadi.", "Could not load your rating.", "Не удалось загрузить вашу оценку.")}
            }
        }.alert(L("Anixart’da \(pending) yulduz qo‘yilsinmi?", "Rate \(pending) stars on Anixart?", "Поставить \(pending) из 5 в Anixart?"),isPresented:Binding(get:{pending != 0},set:{if !$0 {pending = 0}}),presenting:pending) { n in
            Button(L("Bekor qilish", "Cancel", "Отмена"),role:.cancel){}
            Button(L("Baholash", "Rate", "Оценить")) {if (1...5).contains(n) {send(n)}}
        } message:{ _ in Text(show.title) }
    }
}
struct Clips:View {
    let id:Int
    @State private var blocks:[Row] = []
    @State private var error = false
    @State private var retry = 0
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            if error {Button(L("Videolarni qayta yuklash", "Reload videos", "Загрузить видео снова")) {retry += 1}}
            ForEach(blocks.indices,id:\.self) {n in
                let block = blocks[n]
                Text((block["category"] as? Row)?.string("name") ?? L("Video", "Video", "Видео")).font(.title2.bold())
                ScrollView(.horizontal) {
                    HStack(spacing:12) {
                        ForEach(block.rows("videos"),id:\.selfID) { clip in
                            if let link = URL(string:clip.string("url")),link.scheme == "https" {
                                Link(destination:link) {
                                    Art(link:clip.string("image").replacingOccurrences(of:"http://",with:"https://")).frame(width:225,height:126)
                                        .overlay(alignment:.bottomLeading) {
                                            Label(clip.string("title"),systemImage:"play.fill").lineLimit(2).padding(9).background(.black.opacity(0.72)).foregroundStyle(.white)
                                        }.clipShape(RoundedRectangle(cornerRadius:12))
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }.task(id:retry) {
            error = false
            do {blocks = try await API.request("video/release/\(id)").rows("blocks")} catch {self.error = true}
        }
    }
}
extension Dictionary where Key == String,Value == Any {var selfID:Int {number("id")}}
