import SwiftUI
import WebKit

@MainActor final class MediaControl: NSObject,ObservableObject, WKScriptMessageHandler {
    @Published var playingContent = false
    @Published var ready = false
    @Published var status = ""
    @Published var clock = ""
    @Published var ended = false
    var resumeKey = ""
    var mayResume = true
    private weak var view:WKWebView?
    private var frame:WKFrameInfo?
    private var clear:Task<Void,Never>?
    static let world = WKContentWorld.world(name:"MacMediaControls")
    static let observer = """
        const report = () => {
            const video = [...document.querySelectorAll('video')].find(v => v.readyState >= 1 && v.duration >= 60 && Number.isFinite(v.duration) && !v.ended);
            if (video && (!video.paused || video.currentTime > 0))
                window.webkit.messageHandlers.media.postMessage([video.currentTime,video.duration,video.paused ? 0 : 1]);
        };
        document.addEventListener('playing', report, true);
        document.addEventListener('ended', e => {
            if (e.target.tagName === 'VIDEO' && e.target.duration > 300)
                window.webkit.messageHandlers.media.postMessage('ended');
        }, true);
        setInterval(report, 1200);
        """
    func install(_ config:WKWebViewConfiguration) {
        let c = config.userContentController
        c.add(self,contentWorld:Self.world,name:"media")
        c.addUserScript(WKUserScript(source:Self.observer,injectionTime:.atDocumentEnd,forMainFrameOnly:false,in:Self.world))
    }
    func userContentController(_ controller:WKUserContentController,didReceive message:WKScriptMessage) {
        guard let web = message.webView, web.window != nil else { return }
        if message.body as? String == "ended", web == view {
            if !resumeKey.isEmpty { UserDefaults.standard.removeObject(forKey:resumeKey) }
            ended = true; return
        }
        guard let times = message.body as? [NSNumber], times.count == 3 else { return }
        let now = times[0].intValue, duration = times[1].intValue
        guard (0...86400).contains(now), duration > 0, duration < 86400 else { return }
        if times[2].boolValue && now >= 2 && duration >= 60 && !playingContent { playingContent = true }
        clock = String(format:"%02d:%02d",now/60,now%60)
        view = web
        frame = message.frameInfo
        if !ready { ready = true }
        if !resumeKey.isEmpty && duration > 300 {
            let saved = UserDefaults.standard.integer(forKey:resumeKey)
            if mayResume {
                mayResume = false
                if saved > 10 && saved < duration - 15 && now < 5 {
                    skip(saved-now)
                    return
                }
            }
            if now > 5 && abs(saved - now) >= 5 { UserDefaults.standard.set(now,forKey:resumeKey) }
        }
    }
    func reset() {
        playingContent = false; mayResume = true; clock = ""; ended = false
        frame = nil; view = nil; ready = false; status = ""
        clear?.cancel()
    }
    func toast(_ text:String) {
        status = text
        clear?.cancel()
        clear = Task { try? await Task.sleep(for:.seconds(3)); if !Task.isCancelled { status = "" } }
    }
    func skip(_ seconds:Int) {
        guard let web = view, let frame else { toast("Avval videoni ishga tushiring"); return }
        let code = """
            const v = [...document.querySelectorAll("video")].find(v => v.readyState >= 1 && v.duration >= 60 && Number.isFinite(v.duration) && !v.ended);
            if (!v) return null;
            const start = v.currentTime, dest = Math.min(start + seconds, v.duration - 0.25);
            if (dest <= start) return null;
            v.currentTime = dest;
            await new Promise(resolve => setTimeout(resolve, 450));
            return [start, v.currentTime];
            """
        web.callAsyncJavaScript(code,arguments:["seconds":seconds],in:frame,in:Self.world) { [weak self] result in
            guard let self else {return}
            if case let .success(value) = result, let pair = value as? [NSNumber], pair.count == 2, pair[1].doubleValue > pair[0].doubleValue + 2 {
                let first = Int(pair[0].doubleValue), last = Int(pair[1].doubleValue)
                toast(String(format:"%02d:%02d → %02d:%02d",first/60,first%60,last/60,last%60))
            } else { toast("Bu manbada o‘tkazib bo‘lmadi") }
        }
    }
}
struct SkipSettings:View {
    @AppStorage("blockPlayerAds") var blockAds = true
    @AppStorage("autoNext") var autoNext = false
    @AppStorage("introSeconds") var seconds = 85
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            Toggle(L("Reklamani bloklash","Block ads","Блокировать рекламу"),isOn:$blockAds)
            Divider()
            Text(L("Openingni o‘tkazish","Skip intro","Пропустить опенинг")).font(.headline)
            Stepper("\(seconds) soniya",value:$seconds,in:5...239)
            Slider(value:Binding(get:{Double(seconds)},set:{seconds = Int($0)}),in:5...239,step:1)
            Toggle(L("Keyingi qismni avtomatik ochish","Autoplay next episode","Следующая серия автоматически"),isOn:$autoNext)
            Button(L("85 soniyaga qaytarish","Reset to 85 seconds","Вернуть 85 секунд")) { seconds = 85 }
        }.padding(20).frame(width:275)
    }
}
