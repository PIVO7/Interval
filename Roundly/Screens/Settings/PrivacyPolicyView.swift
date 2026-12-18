import SwiftUI
import WebKit

/// In-app privacy policy (App Store Review Guideline 5.1.1(i)). Shows the same
/// pages as `docs/privacy-site/`, bundled with the app so it works offline.
struct PrivacyPolicyView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            PrivacyPolicyWebView(html: Self.html)
                .ignoresSafeArea(edges: .bottom)
                .background(AppTheme.background)
                .navigationTitle("Privacybeleid")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        ToolbarRoleButton(title: "Sluit", kind: .close) { dismiss() }
                    }
                }
        }
    }

    /// The page in the app's language, made self-contained: the stylesheet is
    /// inlined, and the web font and site navigation are dropped so opening
    /// the policy never contacts a third party.
    static let html: String = {
        let language = Bundle.main.preferredLocalizations.first?.prefix(2) ?? "nl"
        guard let url = Bundle.main.url(forResource: "privacy-roundly-\(language)", withExtension: "html")
                ?? Bundle.main.url(forResource: "privacy-roundly-nl", withExtension: "html"),
              let page = try? String(contentsOf: url, encoding: .utf8) else { return "" }
        let css = Bundle.main.url(forResource: "styles", withExtension: "css")
            .flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        let style = "<style>\(css)\n.site-header, .site-footer { display: none; }</style>"
        return page
            .components(separatedBy: .newlines)
            .filter { !$0.contains("<link rel=") }
            .joined(separator: "\n")
            .replacingOccurrences(of: "</head>", with: style + "</head>")
    }()
}

private struct PrivacyPolicyWebView: UIViewRepresentable {
    let html: String

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.loadHTMLString(html, baseURL: nil)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        /// Links (mail, Apple) open outside the app.
        func webView(_ webView: WKWebView,
                     decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
            guard navigationAction.navigationType == .linkActivated,
                  let url = navigationAction.request.url else { return .allow }
            await UIApplication.shared.open(url)
            return .cancel
        }
    }
}
