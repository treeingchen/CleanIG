import SwiftUI
import UIKit
import WebKit

struct ContentView: View {
    var body: some View {
        InstagramWebView()
            .ignoresSafeArea(.keyboard)
            .background(Color(uiColor: .systemBackground).ignoresSafeArea())
    }
}

// MARK: - 過濾規則（以後要微調，主要改這裡）

enum ReelsFilter {
    static let home = URL(string: "https://www.instagram.com/")!

    /// 路徑中有一段剛好是 reel 或 reels 才算，不會誤傷 /reels_fan/ 這種帳號
    static func isReels(_ url: URL) -> Bool {
        isInstagram(url) && url.pathComponents.contains { $0 == "reels" || $0 == "reel" }
    }

    static func isInstagram(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        return host == "instagram.com" || host.hasSuffix(".instagram.com")
    }

    static let script = #"""
    (() => {
      'use strict';
      if (window.__cleanIG) return;
      window.__cleanIG = true;

      const HOME = 'https://www.instagram.com/';
      const MARK = 'data-cleanig-hidden';
      const EXPLORE = 'data-cleanig-explore';
      // 只有探索首頁和搜尋畫面；標籤、地點、關鍵字結果頁不算
      const EXPLORE_PATH = /^\/explore(\/search)?\/?$/;
      const REELS_PATH = /(^|\/)reels?(\/|$)/;

      // 要隱藏的東西。發現漏網之魚時，在這裡加一行選擇器。
      const SELECTORS = [
        'a[href*="/reels/"]',
        'a[href$="/reels"]',
        `html:not([${EXPLORE}]) a[href*="/reel/"]:not(article a)`,
      ].join(',');
      // :has 放進 CSS 會讓瀏覽器在每次畫面變動時重算，所以只在掃描時使用
      const SCAN = `${SELECTORS}, a:has(svg[aria-label="Reels" i])`;

      // 隱藏首頁動態牆的影片貼文（想看回影片就改成 false）
      const HIDE_FEED_VIDEOS = true;

      // 隱藏探索頁的推薦內容，只留搜尋（想看回推薦就改成 false）
      const HIDE_EXPLORE = true;

      // 探索頁用隱形而不是移除：版面高度不變，IG 才不會以為沒內容而一直載入
      const CSS = `
        ${SELECTORS}, [${MARK}] { display: none !important; }
        html[${EXPLORE}] :is(a[href*="/p/"], a[href*="/reel/"]),
        html[${EXPLORE}] :is(a[href*="/p/"], a[href*="/reel/"]) * {
          visibility: hidden !important;
        }`;

      function markPage() {
        document.documentElement?.toggleAttribute(
          EXPLORE, HIDE_EXPLORE && EXPLORE_PATH.test(location.pathname));
      }

      function addStyle() {
        if (document.getElementById('cleanig-style')) return;
        const root = document.head || document.documentElement;
        if (!root) return;
        const style = document.createElement('style');
        style.id = 'cleanig-style';
        style.textContent = CSS;
        root.appendChild(style);
      }

      // IG 會卸載捲出畫面的影片，所以要記住哪些貼文是影片，否則會忽隱忽現
      const videoPosts = new Set();

      function isVideoPost(article) {
        const link = article.querySelector('a[href*="/p/"], a[href*="/reel/"]');
        const id = link?.pathname.match(/\/(?:p|reel)\/([^/]+)/)?.[1];
        // li 裡的影片屬於多張輪播貼文，保留不藏
        const hasVideo = !!article.querySelector('a[href*="/reel/"]') ||
          [...article.querySelectorAll('video')].some((v) => !v.closest('li'));
        if (hasVideo && id) videoPosts.add(id);
        return hasVideo || (id ? videoPosts.has(id) : article.hasAttribute(MARK));
      }

      // 導覽列按鈕外層常包著空殼，一起藏起來才不會留下空格
      function sweep() {
        addStyle();
        markPage();
        const keep = new Set();
        document.querySelectorAll(SCAN).forEach((link) => {
          let el = link;
          for (let i = 0; i < 4; i++) {
            const p = el.parentElement;
            if (!p || p.childElementCount !== 1) break;
            if (p.matches('body, main, nav, section, article, [role="main"]')) break;
            el = p;
          }
          keep.add(el);
        });
        // 只處理首頁；從個人檔案點開的單篇影片仍可觀看
        if (HIDE_FEED_VIDEOS && location.pathname === '/') {
          document.querySelectorAll('article').forEach((article) => {
            if (!isVideoPost(article)) return;
            keep.add(article);
            article.querySelectorAll('video').forEach((v) => { if (!v.paused) v.pause(); });
          });
        }
        document.querySelectorAll(`[${MARK}]`).forEach((el) => {
          if (!keep.has(el)) el.removeAttribute(MARK);
        });
        keep.forEach((el) => {
          if (!el.hasAttribute(MARK)) el.setAttribute(MARK, '');
        });
      }

      let leaving = false;
      function checkURL() {
        markPage();
        if (leaving || !REELS_PATH.test(location.pathname)) return;
        leaving = true;
        location.replace(HOME);
      }

      // IG 是 SPA：換頁不會觸發原生攔截，所以要在這裡攔
      for (const name of ['pushState', 'replaceState']) {
        const original = history[name];
        history[name] = function (...args) {
          const result = original.apply(this, args);
          checkURL();
          return result;
        };
      }
      window.addEventListener('popstate', checkURL);
      window.addEventListener('pageshow', () => { leaving = false; checkURL(); });

      // 點到 Reels 連結時直接當作沒點
      document.addEventListener('click', (event) => {
        const link = event.target.closest?.('a[href]');
        if (link && REELS_PATH.test(link.pathname) &&
            /(^|\.)instagram\.com$/.test(link.hostname)) {
          event.preventDefault();
          event.stopImmediatePropagation();
        }
      }, true);

      // 滑動時畫面變動很頻繁，最多每 150 毫秒掃描一次，避免卡頓
      const SWEEP_INTERVAL = 150;
      let queued = false;
      let lastSweep = 0;
      new MutationObserver(() => {
        if (queued) return;
        queued = true;
        const wait = Math.max(0, SWEEP_INTERVAL - (performance.now() - lastSweep));
        setTimeout(() => requestAnimationFrame(() => {
          queued = false;
          lastSweep = performance.now();
          sweep();
        }), wait);
      }).observe(document, {
        childList: true, subtree: true, attributes: true, attributeFilter: ['href'],
      });

      setInterval(checkURL, 500);
      sweep();
      checkURL();
    })();
    """#
}

// MARK: - WebView

struct InstagramWebView: UIViewRepresentable {
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()  // 保留登入狀態
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        // 接在系統預設 UA 後面，看起來就像手機版 Safari
        config.applicationNameForUserAgent = "Version/18.5 Mobile/15E148 Safari/604.1"
        config.userContentController.addUserScript(
            WKUserScript(source: ReelsFilter.script,
                         injectionTime: .atDocumentStart,
                         forMainFrameOnly: true)
        )

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        #if DEBUG
        if #available(iOS 16.4, *) {
            webView.isInspectable = true  // 可用 Mac Safari 的「開發」選單檢查
        }
        #endif

        let refresh = UIRefreshControl()
        refresh.addTarget(context.coordinator,
                          action: #selector(Coordinator.refresh(_:)),
                          for: .valueChanged)
        webView.scrollView.refreshControl = refresh
        context.coordinator.webView = webView

        webView.load(URLRequest(url: ReelsFilter.home))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        weak var webView: WKWebView?

        @objc func refresh(_ control: UIRefreshControl) {
            if webView?.url == nil {
                webView?.load(URLRequest(url: ReelsFilter.home))
            } else {
                webView?.reload()
            }
            control.endRefreshing()
        }

        func webView(_ webView: WKWebView,
                     decidePolicyFor navigationAction: WKNavigationAction)
            async -> WKNavigationActionPolicy {
            guard let url = navigationAction.request.url else { return .cancel }

            // 擋掉 instagram:// 之類會跳去官方 App 的連結
            let scheme = url.scheme?.lowercased() ?? ""
            guard ["https", "http", "about", "blob", "data"].contains(scheme) else {
                return .cancel
            }

            // 只處理主頁面；targetFrame 為 nil（開新視窗）交給下面的 createWebViewWith
            guard navigationAction.targetFrame?.isMainFrame == true else { return .allow }

            if ReelsFilter.isReels(url) {
                webView.load(URLRequest(url: ReelsFilter.home))
                return .cancel
            }
            if navigationAction.navigationType == .linkActivated, opensOutside(url) {
                await UIApplication.shared.open(url)
                return .cancel
            }
            return .allow
        }

        // 網頁想開新視窗時：IG 自己的頁面在原處開，外部網站交給 Safari
        func webView(_ webView: WKWebView,
                     createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction,
                     windowFeatures: WKWindowFeatures) -> WKWebView? {
            guard let url = navigationAction.request.url,
                  ["https", "http"].contains(url.scheme?.lowercased() ?? "") else { return nil }
            if opensOutside(url) {
                UIApplication.shared.open(url)
            } else {
                webView.load(navigationAction.request)
            }
            return nil
        }

        // 網頁程序被系統回收時會變白畫面，自動重新載入
        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            webView.reload()
        }

        private func opensOutside(_ url: URL) -> Bool {
            let host = url.host?.lowercased() ?? ""
            if host == "l.instagram.com" { return true }  // IG 的外部連結轉址
            if host == "facebook.com" || host.hasSuffix(".facebook.com") { return false }  // FB 登入
            return !ReelsFilter.isInstagram(url)
        }
    }
}

#Preview {
    ContentView()
}
