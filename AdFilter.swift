import WebKit

@MainActor enum AdFilter {
    // Apply only to embedded players. Never advance the episode to skip an ad.
    static var rules:String {
        let domains = ["doubleclick.net","googlesyndication.com","adfox.ru","adriver.ru","adnxs.com","adservice.google.com","videonow.ru","adwile.com"]
        var patterns = domains.map { "^https?://([^/]+\\.)?" + $0.replacingOccurrences(of:".",with:"\\.") + "/" }
        for segment in ["vast","vmap","preroll","pre-roll","video-ads","videoads"] {
            patterns.append("^https?://[^/]+/(.*/)?"+segment+"[./?_-]")
            patterns.append("^https?://[^/]+/(.*/)?"+segment+"$")
        }
        let rows = patterns.map {["trigger":["url-filter":$0],"action":["type":"block"]]}
        return String(decoding:try! JSONSerialization.data(withJSONObject:rows),as:UTF8.self)
    }
    static func compile() async throws -> WKContentRuleList {
        guard let rule = try await WKContentRuleListStore.default().compileContentRuleList(forIdentifier:"Animelab-ads-1",encodedContentRuleList:rules) else {throw URLError(.cannotDecodeContentData)}
        return rule
    }
    static let skip = #"""
    (() => {
        const clicked = new WeakSet();
        const scan = () => {
            if (!document.querySelector('video,iframe')) return;
            for (const el of document.querySelectorAll('button,[role="button"],.ima-skip-button,.videoAdUiSkipButton,.vjs-skip-button,.jw-skip,.vast-skip-button')) {
                if (clicked.has(el) || el.disabled || el.closest('a,[aria-disabled=true],form') || !el.getClientRects().length) continue;
                const style = getComputedStyle(el);
                if (style.visibility !== 'visible' || style.opacity === '0' || style.pointerEvents === 'none') continue;
                const text = (el.innerText || el.getAttribute('aria-label') || '').trim();
                if (!/^(пропустить рекламу|пропустить объявление|skip ads?|skip advertisement|reklamani o[‘'’ʻ]tkazish)\s*[»›>]*$/i.test(text)) continue;
                clicked.add(el);
                el.click();
                return;
            }
        };
        scan();
        setInterval(scan, 750);
    })();
    """#
}
