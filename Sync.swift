import Foundation

struct RemoteVisit {
    let show:Show
    let position,voice,source:Int
    init?(_ row:Row) {
        let release = row["release"] as? Row ?? row
        guard let item = Show(release) else {return nil}
        show = item
        let episode = release["last_view_episode"] as? Row ?? row["episode"] as? Row ?? row
        position = episode.number("position")
        let provider = episode["source"] as? Row ?? [:]
        source = max(provider.number("id"),episode.number("sourceId"))
        voice = (provider["type"] as? Row)?.number("id") ?? 0
    }
}
extension Account {
    func containsRelease(_ collection:Int,_ release:Int) async throws -> Bool {
        for page in 0..<500 {
            let data = try await load("collection/\(collection)/releases/\(page)")
            let rows = data.rows("content")
            if rows.contains(where:{$0.number("id") == release}) {return true}
            if rows.isEmpty || (page+1)*25 >= data.number("total_count") {break}
        }
        return false
    }
    func favorite(_ id:Int,adding:Bool) async {
        guard let user = profile?.id else {return}
        do {
            _ = try await load("collectionFavorite/"+(adding ? "add/":"delete/")+String(id))
            guard profile?.id == user else {return}
            await sync()
            if bookmarked.contains(where:{$0.id == id}) != adding {syncError = L("Kolleksiya o‘zgarishi tasdiqlanmadi", "Collection change not confirmed", "Изменение коллекции не подтверждено")}
        } catch {syncError = L("Kolleksiya saqlanmadi", "Collection not saved", "Коллекция не сохранена")}
    }
    func sync() async {
        guard let id = profile?.id else {return}
        generation += 1
        let run = generation
        syncing = true
        defer { if generation == run {syncing = false} }
        var errors:[String] = []
        if persist {
            do {try await refreshProfile()} catch {errors.append(L("Profil", "Profile", "Профиль"))}
            guard generation == run,profile?.id == id else {return}
        }
        for (key,name) in [("history",L("Tarix", "History", "История")),("collection/all/profile/\(id)",L("Kolleksiyalar", "Collections", "Коллекции")),("collectionFavorite/all",L("Saqlanganlar", "Saved", "Сохранённые"))] {
            do {
                var rows:[Row] = []
                var page = 0
                var seen = Set<Int>()
                while true {
                    let data = try await load("\(key)/\(page)")
                    guard generation == run, profile?.id == id else {return}
                    let list = data.rows("content")
                    let fresh = list.filter{r in seen.insert((r["release"] as? Row ?? r).number("id")).inserted}
                    rows += fresh
                    page += 1
                    let count = data.number("total_count")
                    if list.isEmpty || (count > 0 && page*25 >= count && page >= data.number("total_page_count")) || (count == 0 && list.count < 25 && page >= data.number("total_page_count")) {break}
                    guard !fresh.isEmpty, page < 500 else {throw ServiceError(L("Sahifa takrorlandi", "Repeated page", "Повтор страницы"))}
                }
                if key == "history" { history = rows.compactMap(RemoteVisit.init) }
                else if key == "collectionFavorite/all" { bookmarked = rows.compactMap(Shelf.init) }
                else { owned = rows.compactMap(Shelf.init) }
            } catch {
                guard generation == run, profile?.id == id else {return}
                errors.append(name)
            }
        }
        if errors.isEmpty { refreshed = Date() }
        syncError = errors.isEmpty ? "" : errors.joined(separator:", ")+L(" yangilanmadi", " failed to update", " не обновлено")
    }
    func uploadVisit(_ id:Int,_ source:Int,_ position:Int) async {
        guard let owner = profile?.id, source > 0, position > 0 else {return}
        do {
            _ = try await load("history/add/\(id)/\(source)/\(position)")
            guard owner == profile?.id else {return}
            await sync()
            guard owner == profile?.id else {return}
            if history.first(where:{$0.show.id == id})?.position != position {syncError = L("Qism tarixi serverda tasdiqlanmadi", "History not confirmed by server", "История не подтверждена сервером")}
        } catch {if profile?.id == owner {syncError = L("Qism tarixini saqlab bo‘lmadi", "Could not save episode history", "Не удалось сохранить историю серий")}}
    }
}

#if os(macOS)
import SwiftUI

struct SyncBar:View {
    @EnvironmentObject var account:Account
    var body:some View {
        HStack {
            if let profile = account.profile {
                Label(profile.name,systemImage:"icloud")
                Text(L("\(account.history.count) anime · \(account.owned.count) kolleksiya · \(account.bookmarked.count) saqlangan", "\(account.history.count) anime · \(account.owned.count) collections · \(account.bookmarked.count) saved", "\(account.history.count) аниме · коллекций \(account.owned.count) · сохранено \(account.bookmarked.count)")).foregroundStyle(.secondary)
                Spacer()
                if account.syncing {ProgressView().controlSize(.small)}
                else {
                    if let time = account.refreshed {Text(time,style:.time)}
                    Button(L("Yangilash", "Refresh", "Обновить")) {Task {await account.sync()}}
                }
            }
            if !account.syncError.isEmpty {Text(account.syncError).foregroundStyle(coral)}
            if !account.sessionError.isEmpty {Text(account.sessionError).foregroundStyle(coral)}
        }
    }
}
struct HistoryView:View {
    @EnvironmentObject var account:Account
    let open:(Int)->Void
    var body:some View {
        LazyVGrid(columns:[GridItem(.adaptive(minimum:155,maximum:225),spacing:18)],alignment:.leading,spacing:24) {
            ForEach(account.history,id:\.show.id) { v in
                Poster(item:v.show,last:v.position > 0 ? v.position:nil) {open(v.show.id)}
            }
        }
        if account.history.isEmpty && !account.syncing && account.syncError.isEmpty {Text(L("Anixart tarixi bo‘sh.", "Anixart history is empty.", "История Anixart пуста."))}
    }
}

#endif
