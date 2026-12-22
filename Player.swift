import SwiftUI
import WebKit

struct WebPlayer:NSViewRepresentable {
    let url:URL
    let embedded:Bool
    let controls:MediaControl
    @Binding var failed:Bool
    class Delegate:NSObject,WKNavigationDelegate {
        let parent:WebPlayer
        init(_ parent:WebPlayer) { self.parent = parent }
        func webView(_ webView:WKWebView, decidePolicyFor action:WKNavigationAction,decisionHandler:@escaping (WKNavigationActionPolicy)->Void) {
            guard let target = action.targetFrame, let link = action.request.url else { decisionHandler(.cancel); return }
            if target.isMainFrame && link.absoluteString != "about:blank" && (link.scheme != "https" || (action.navigationType == .linkActivated && link.host != parent.url.host)) {
                decisionHandler(.cancel)
            } else { decisionHandler(.allow) }
        }
        func webView(_ webView:WKWebView,didFailProvisionalNavigation navigation:WKNavigation!,withError error:Error) {
            if (error as NSError).code != NSURLErrorCancelled { parent.failed = true }
        }
        func webView(_ webView:WKWebView,didFail navigation:WKNavigation!,withError error:Error) {
            if (error as NSError).code != NSURLErrorCancelled { parent.failed = true }
        }
        func webViewWebContentProcessDidTerminate(_ webView:WKWebView) { parent.failed = true }
    }
    func makeCoordinator()->Delegate { Delegate(self) }
    func makeNSView(context:Context)->WKWebView {
        let config = WKWebViewConfiguration()
        controls.install(config)
        config.preferences.isElementFullscreenEnabled = true
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        config.websiteDataStore = .nonPersistent()
        config.mediaTypesRequiringUserActionForPlayback = .all
        let web = WKWebView(frame:.zero,configuration:config)
        web.navigationDelegate = context.coordinator
        web.underPageBackgroundColor = .black
        if embedded {
            let src = url.absoluteString.replacingOccurrences(of:"&",with:"&amp;").replacingOccurrences(of:"\"",with:"&quot;").replacingOccurrences(of:"<",with:"&lt;")
            web.loadHTMLString("""
            <!doctype html><html><head><meta charset="utf-8">
            <style>body,iframe{margin:0;border:0;width:100vw;height:100vh;overflow:hidden;background:black}</style>
            </head><body><iframe src="\(src)" allow="autoplay; fullscreen; picture-in-picture" allowfullscreen></iframe></body></html>
            """,baseURL:nil)
        } else {
            web.load(URLRequest(url:url))
        }
        return web
    }
    func updateNSView(_ web:NSViewType,context:Context) {}
    static func dismantleNSView(_ web:WKWebView,coordinator:Delegate) {
        web.configuration.userContentController.removeScriptMessageHandler(forName:"media",contentWorld:MediaControl.world)
        web.navigationDelegate = nil
        web.pauseAllMediaPlayback()
        web.stopLoading()
    }
}
struct Player:View {
    let show:Show
    let episodes:[Episode]
    @Binding var index:Int?
    let play:(Int)->Void
    let source:Int
    @EnvironmentObject var account:Account
    @State private var reported:Int?
    @State private var failed = false
    @StateObject private var controls = MediaControl()
    @AppStorage("introSeconds") var seconds = 85
    @AppStorage("autoNext") var autoNext = false
    @State private var settings = false
    @State private var revision = 0
    var body:some View {
        if let i = index, episodes.indices.contains(i) {
            let ep = episodes[i]
            VStack(spacing:0) {
                HStack(spacing:16) {
                    Button { index = nil } label:{ Label(L("Qismlar", "Episodes", "Серии"),systemImage:"chevron.left") }.buttonStyle(Pill()).keyboardShortcut(.escape,modifiers:[])
                    Text(show.title).lineLimit(1).font(.title3.bold())
                    Spacer()
                    Text(controls.clock).font(.body.monospacedDigit()).foregroundStyle(.secondary)
                    Button { controls.skip(seconds) } label:{
                        Label("Opening +\(seconds)s",systemImage:"forward.fill").font(.system(size:14,weight:.bold))
                            .padding(.horizontal,12).frame(height:34).background(controls.ready ? coral:tile,in:Capsule())
                    }.keyboardShortcut(.rightArrow,modifiers:[.command,.shift]).help(L("Openingni o‘tkazish", "Skip intro", "Пропустить опенинг"))
                    Button { settings.toggle() } label:{ Image(systemName:"slider.horizontal.3") }
                        .popover(isPresented:$settings) { SkipSettings() }
                    Button { play(i-1) } label:{ Image(systemName:"backward.end.fill") }.disabled(i == 0).help(L("Oldingi qism", "Previous episode", "Предыдущая серия"))
                    Picker("",selection:Binding(get:{i},set:{play($0)})) {
                        ForEach(episodes.indices,id:\.self) { n in Text(L("\(episodes[n].id)-qism", "Ep. \(episodes[n].id)", "Серия \(episodes[n].id)")).tag(n) }
                    }.labelsHidden().frame(width:125)
                    Button { play(i+1) } label:{ Image(systemName:"forward.end.fill") }.disabled(i+1 == episodes.count).help(L("Keyingi qism", "Next episode", "Следующая серия"))
                    Button { failed = false; revision += 1 } label:{ Image(systemName:"arrow.clockwise") }.help(L("Qayta yuklash", "Reload", "Перезагрузить"))
                    if !ep.embedded { Link(destination:ep.url) { Image(systemName:"safari") }.help(L("Brauzerda ochish", "Open in browser", "Открыть в браузере")) }
                    Button { NSApp.keyWindow?.toggleFullScreen(nil) } label:{ Image(systemName:"arrow.up.left.and.arrow.down.right") }.help(L("To‘liq ekran", "Full screen", "На весь экран"))
                }.padding(.horizontal,22).padding(.vertical,14).buttonStyle(.plain).font(.title3)
                if failed {
                    Spacer()
                    Retry(message:L("Pleyer ochilmadi. Boshqa manbani ham sinab ko‘ring.", "Player unavailable. Try another source.", "Плеер недоступен. Выберите другой источник.")) { failed = false; revision += 1 }
                    Spacer()
                } else {
                    WebPlayer(url:ep.url,embedded:ep.embedded,controls:controls,failed:$failed).id("\(i)-\(revision)").frame(maxWidth:.infinity,maxHeight:.infinity)
                }
            }.background(Color.black).onChange(of:i) { controls.reset(); failed = false }
            .onChange(of:ep.url,initial:true) {
                let prefix = account.profile.map{"user.\($0.id)."} ?? ""
                controls.resumeKey = prefix+"play.\(show.id).\(ep.id)"
                reported = nil
            }
            .onChange(of:controls.playingContent) {
                guard controls.playingContent, reported != ep.id,account.profile != nil else {return}
                reported = ep.id
                Task {await account.uploadVisit(show.id,source,ep.id)}
            }
            .onChange(of:controls.ended) {
                if controls.ended && autoNext && i+1 < episodes.count { play(i+1) }
            }
            .onChange(of:revision) { controls.reset() }
            .overlay(alignment:.top) {
                if !controls.status.isEmpty {
                    Text(controls.status).font(.headline).padding(15).background(.black.opacity(0.85),in:Capsule()).padding(.top,82).allowsHitTesting(false)
                }
            }
        }
    }
}
