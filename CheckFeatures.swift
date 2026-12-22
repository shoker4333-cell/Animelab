import AppKit
import Foundation
import CoreImage
final class Mock:URLProtocol {
    override class func canInit(with request:URLRequest)->Bool {true}
    override class func canonicalRequest(for request:URLRequest)->URLRequest {request}
    override func startLoading() {
        let url = request.url!
        precondition(url.host == "api-s.anixsekai.com")
        var data:Row = ["code":0]
        if url.path == "/auth/qr/status" {
            data["status"] = 2
            data["profile"] = ["id":15,"login":"Local example"]
            data["profileToken"] = ["token":"mock-session"]
        } else if url.path == "/auth/signIn" {
            precondition(url.query == nil && request.httpMethod == "POST")
            data["profile"] = ["id":15,"login":"Local example"]
            data["profileToken"] = ["token":"mock-session"]
        } else {
            precondition(url.query?.contains("token=mock-session") == true)
            if url.path == "/release/comment/add/2" {
                precondition(request.httpMethod == "POST" && request.value(forHTTPHeaderField:"Content-Type") == "application/json")
                data["comment"] = ["id":777]
            }
            let ep:Row = ["position":7,"source":["id":22,"type":["id":33]] as Row]
            let test:Row = ["id":2,"title_ru":"Test","last_view_episode":ep]
            data["content"] = [test]
            if url.path == "/collection/all/profile/15/0" {
                data["content"] = [["id":41,"title":"Private","is_private":true] as Row]
                data["total_page_count"] = 2
            }
            if url.path == "/collection/all/profile/15/1" {data["content"] = [["id":42,"title":"Page two"] as Row]}
            if url.path == "/collectionFavorite/all/0" {data["content"] = [["id":44,"title":"Favorite"] as Row]}
        }
        client?.urlProtocol(self,didReceive:HTTPURLResponse(url:url,statusCode:200,httpVersion:nil,headerFields:nil)!,cacheStoragePolicy:.notAllowed)
        client?.urlProtocol(self,didLoad:try! JSONSerialization.data(withJSONObject:data))
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}
@main struct CheckFeatures {
    @MainActor static func main() async {
        do {
            if CommandLine.arguments.contains("--dub-search") {
                let item = try await API.show(19939)
                for i in 0...2 {
                    do {let results = try await DubSearch.search(item,i);print("Dub",i,results.count)}
                    catch {print("Dub",i,error.localizedDescription)}
                }
                return
            }
            if CommandLine.arguments.contains("--variants") {
                let title = "Жизнь ниндзя и убийцы"
                for site in Channel.allCases {
                    let page = try await site.read(site.search(title))
                    guard let item = site.results(page,query:title).first, item.title.contains(title) else {exit(4)}
                    let result = site.detail(try await site.read(item.url),for:item)
                    print(site.rawValue,result.title,result.voices,result.downloads.count)
                    guard result.voices.contains(where:{$0.contains("SHIZA")}),site == .jam ? result.voices.count >= 7 : !result.downloads.isEmpty else {exit(5)}
                    if let link = result.downloads.first, Magnet.tool != nil {
                        let magnet = try await Magnet.resolve(link)
                        precondition(magnet.scheme == "magnet" && Choice.valid(magnet))
                        print("Torrent metadata to magnet OK")
                    }
                    let copy = try JSONDecoder().decode(Choice.self,from:JSONEncoder().encode(result))
                    precondition(copy.id == result.id)
                }
                return
            }
            if CommandLine.arguments.contains("--release-test") {
                let row = try await API.request("release/17269?extended_mode=true")["release"] as? Row ?? [:]
                let all = try await FranchiseItem.load(row)
                let links = row["screenshot_images"] as? [String] ?? []
                let votes = (1...5).map{row.number("vote_\($0)_count")}
                let blocks = try await API.request("video/release/17269").rows("blocks")
                print("Preview",row.rows("related_releases").count,"parts",all.map{$0.id},"grade",row.string("grade"),votes,votes.reduce(0,+),"video",blocks.map{$0.rows("videos").count})
                guard all.count >= 7, Set(all.map{$0.id}).count == all.count, all.contains(where:{$0.id == 17269}), links.count >= 8, votes.reduce(0,+) == row.number("vote_count"), votes.reduce(0,+)>0, blocks.count>=2 else {exit(3)}
                for link in links {
                    guard let url = URL(string:link),url.scheme == "https" else {exit(4)}
                    let (data,response) = try await URLSession.shared.data(from:url)
                    guard (response as? HTTPURLResponse)?.statusCode == 200,let image = NSBitmapImageRep(data:data),image.pixelsWide>0 else {exit(5)}
                    print(image.pixelsWide,image.pixelsHigh)
                }
                return
            }
            let config = URLSessionConfiguration.ephemeral
            config.protocolClasses = [Mock.self]
            let acc = Account(config:config,persist:false)
            try await acc.login("Test@example.invalid","not-a-real-password+%")
            precondition(acc.profile?.id == 15)
            let shows = try await acc.load("history/0").rows("content").compactMap(Show.init)
            precondition(shows.count == 1)
            await acc.sync()
            precondition(acc.owned.map(\.id) == [41,42] && acc.bookmarked.first?.id == 44)
            precondition(acc.history.first?.position == 7 && acc.history.first?.voice == 33 && acc.history.first?.source == 22)
            let sent = try await acc.load("release/comment/add/2",body:["message":"test","spoiler":true,"parentCommentId":1,"replyToProfileId":5])
            precondition((sent["comment"] as? Row)?.number("id") == 777)
            print("Mock public reply OK")
            await acc.uploadVisit(2,22,7)
            precondition(acc.syncError.isEmpty)
            print("Private, saved, pagination, episode and history readback OK")
            acc.logout()
            precondition(acc.history.isEmpty && acc.owned.isEmpty && acc.bookmarked.isEmpty)
            precondition(acc.profile == nil)
            do { _ = try await acc.load("history/0");exit(2) } catch {}
            print("Mock login, private request, logout OK")
            if CommandLine.arguments.contains("--offline") {
                precondition(!Choice.valid(URL(string:"javascript:alert(1)")!))
                precondition(!Choice.valid(URL(string:"magnet:?xt=bad")!))
                precondition(Choice.valid(URL(string:"magnet:?xt=urn:btih:"+String(repeating:"a",count:40))!))
                precondition(Channel.dub.results(#"<h2><a href="https://other.example/a.html">Test</a></h2>"#,query:"Test").isEmpty)
                let defaults = UserDefaults.standard
                let previous = defaults.volatileDomain(forName:UserDefaults.argumentDomain)
                defer {defaults.setVolatileDomain(previous,forName:UserDefaults.argumentDomain)}
                for (language,history,watching) in [("uz","Tarix","Ko‘ryapman"),("en","History","Watching"),("ru","История","Смотрю")] {
                    defaults.setVolatileDomain(["interfaceLanguage":language],forName:UserDefaults.argumentDomain)
                    precondition(SectionID.history.title == history && Extras.names.first == watching)
                    precondition(Extras.keys.first == "Ko‘ryapman")
                    print(language,history,watching)
                }
                return
            }
            let live = Account(persist:false)
            let ticket = try await live.beginPhoneLogin()
            let bitmap = CIImage(cgImage:try ticket.image())
            let reader = CIDetector(ofType:CIDetectorTypeQRCode,context:nil,options:[CIDetectorAccuracy:CIDetectorAccuracyHigh])!
            guard let feature = reader.features(in:bitmap).first as? CIQRCodeFeature,let text = feature.messageString, let link = URLComponents(string:text),link.host == "anixart-app.com",link.path == "/sign-in/qr",link.queryItems?.count == 1,link.queryItems?.first?.value == ticket.key else {print("QR decode failed");exit(5)}
            try await Task.sleep(for:.seconds(ticket.interval))
            let state = try await live.pollPhone(ticket)
            guard state == 0 else {print("Unexpected state");exit(6)}
            let fake = try PhoneSession(["key":"example","secret":"test","pin":"0001","expires_in":600])
            let confirm = try await acc.pollPhone(fake)
            precondition(confirm == 2 && acc.profile?.id == 15)
            acc.logout()
            print("Live QR generation, decoding, waiting and mock approval OK")
            var rank = Ranking()
            let list = try await rank.results(0)
            print("Ongoing",list.count,list.first?.title ?? "")
            rank.category = 1;rank.year = 2026;rank.season = 4;rank.sort = 1
            let chart = try await rank.results(0)
            print("Autumn",chart.count,chart.first?.title ?? "")
            rank.year = 2025;rank.season = 1
            let winter = try await rank.results(0)
            print("Winter",winter.count,winter.first?.title ?? "")
            guard list.count == 20 && chart.count == 20 && winter.count == 20 else {exit(3)}
        } catch { print(error);exit(1) }
    }
}
