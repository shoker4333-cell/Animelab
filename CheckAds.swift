import WebKit
import AppKit
@main @MainActor struct CheckAds {
    static func main() async throws {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let rule = try await AdFilter.compile()
        let cfg = WKWebViewConfiguration()
        cfg.userContentController.add(rule)
        cfg.userContentController.addUserScript(WKUserScript(source:AdFilter.skip,injectionTime:.atDocumentEnd,forMainFrameOnly:false,in:.defaultClient))
        let view = WKWebView(frame:NSRect(x:0,y:0,width:600,height:300),configuration:cfg)
        let win = NSWindow(contentRect:view.frame,styleMask:.borderless,backing:.buffered,defer:false)
        win.contentView = view
        defer {withExtendedLifetime(win){}}
        view.load(URLRequest(url:URL(string:CommandLine.arguments[1])!))
        for _ in 0..<30 {
            try await Task.sleep(for:.milliseconds(200))
            let status = try? await view.evaluateJavaScript("document.body.dataset.result || ''") as? String
            if status == "ok" {
                let ok = try await view.evaluateJavaScript("window.main === true && window.ad !== true && !window.episodeSkipped") as? Bool
                guard ok == true else {exit(2)}
                print("WebKit filter, ad skip and untouched episode controls OK");return
            }
        }
        exit(3)
    }
}
