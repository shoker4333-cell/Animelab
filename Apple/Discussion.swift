import SwiftUI

struct Discussion:View {
    let release:Int
    @EnvironmentObject var account:Account
    @State private var text = ""
    @State private var spoiler = false
    @State private var reply:Row?
    @State private var sending = false
    @State private var notice = ""
    @State private var revision = 0
    @State private var login = false
    @FocusState private var writing:Bool

    func send() async {
        let message = text.trimmingCharacters(in:.whitespacesAndNewlines)
        guard let owner = account.profile?.id,!sending,!message.isEmpty,message.utf16.count <= 2000 else {return}
        sending = true
        defer {sending = false}
        var body:Row = ["message":message,"spoiler":spoiler]
        if let reply,let author = reply["profile"] as? Row {
            body["parentCommentId"] = reply.number("parent_comment_id") > 0 ? reply.number("parent_comment_id"):reply.number("id")
            body["replyToProfileId"] = author.number("id")
        }
        do {
            _ = try await account.load("release/comment/add/\(release)",body:body)
            guard account.profile?.id == owner else {return}
            text = ""; spoiler = false; reply = nil; writing = false
            notice = L("Yuborildi","Sent","Отправлено")
            revision += 1
        } catch {
            notice = L("Tasdiqlanmadi. Qayta yuborishdan oldin izohlarni yangilang.","Unconfirmed. Refresh before resending.","Нет подтверждения. Обновите перед повторной отправкой.")
        }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            if account.profile != nil {
                if let reply {
                    Button("↳ "+((reply["profile"] as? Row)?.string("login") ?? "")+"  ×") {self.reply = nil}
                }
                TextField(L("Anixart’da ochiq izoh yozing","Public comment on Anixart","Публичный комментарий в Anixart"),text:$text,axis:.vertical)
                    .lineLimit(2...6).textFieldStyle(.roundedBorder).focused($writing)
                HStack {
                    Toggle(L("Spoyler","Spoiler","Спойлер"),isOn:$spoiler).fixedSize()
                    Spacer()
                    Text("\(text.utf16.count)/2000").font(.caption).foregroundStyle(.secondary)
                    Button(L("Yuborish","Send","Отправить")) { Task {await send()} }
                        .buttonStyle(.borderedProminent).disabled(text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || text.utf16.count > 2000)
                }
            } else {
                Button(L("Yozish uchun Anixart’ga kiring","Sign in to comment","Войдите, чтобы написать")) {login = true}.sheet(isPresented:$login){SignIn()}
            }
            if !notice.isEmpty {Text(notice).font(.callout)}
            Button {revision += 1} label:{Label(L("Yangilash","Refresh","Обновить"),systemImage:"arrow.clockwise")}
            CommentPage(path:"all/\(release)",nested:false) { c in reply = c; writing = true }.id(revision)
        }.disabled(sending).onChange(of:account.profile?.id) {text = ""; reply = nil; notice = ""; spoiler = false}
    }
}

private struct CommentPage:View {
    let path:String
    let nested:Bool
    let respond:(Row)->Void
    @EnvironmentObject var account:Account
    @State private var rows:[Row] = []
    @State private var page = 0
    @State private var busy = false
    @State private var more = true
    @State private var failed = false
    @State private var expanded = Set<Int>()
    func fetch() async {
        guard more,!busy else {return}
        busy = true
        defer {busy = false}
        do {
            let data = try await API.request("release/comment/\(path)/\(page)?sort=0",nested ? [:]:nil)
            var seen = Set(rows.map{$0.number("id")})
            rows += data.rows("content").filter{$0["is_deleted"] as? Bool != true && seen.insert($0.number("id")).inserted}
            page += 1; more = page < data.number("total_page_count"); failed = false
        } catch {failed = !Task.isCancelled}
    }
    @ViewBuilder func comment(_ r:Row)->some View {
        let id = r.number("id")
        VStack(alignment:.leading,spacing:8) {
            HStack {
                Text(verbatim:(r["profile"] as? Row)?.string("login") ?? "Anixart").bold()
                Spacer()
                Text(Date(timeIntervalSince1970:Double(r.number("timestamp"))),style:.date).font(.caption).foregroundStyle(.secondary)
            }
            let content = Text(verbatim:r.string("message")).textSelection(.enabled)
            if r["is_spoiler"] as? Bool == true {DisclosureGroup(L("Spoyler","Spoiler","Спойлер")){content}} else {content}
            HStack {
                if account.profile != nil {Button(L("Javob berish","Reply","Ответить")){respond(r)}}
                if !nested,r.number("reply_count") > 0 {
                    Button(L("Javoblar","Replies","Ответы")+" · "+r.string("reply_count")) {
                        if !expanded.insert(id).inserted {expanded.remove(id)}
                    }
                }
            }.buttonStyle(.borderless)
            if !nested,expanded.contains(id) {
                AnyView(CommentPage(path:"replies/\(id)",nested:true,respond:respond)).padding(.leading,12)
            }
        }.padding(14).background(.secondary.opacity(0.09),in:RoundedRectangle(cornerRadius:14))
    }
    var body:some View {
        VStack(alignment:.leading,spacing:10) {
            ForEach(rows.indices,id:\.self){i in comment(rows[i])}
            if busy {ProgressView()}
            else if more {Button(failed ? L("Qayta urinish","Retry","Повторить"):L("Ko‘proq","More","Ещё")){Task{await fetch()}}}
            else if rows.isEmpty {Text(L("Hozircha izoh yo‘q","No comments yet","Пока нет комментариев"))}
        }.task {if page == 0 {await fetch()}}
    }
}
