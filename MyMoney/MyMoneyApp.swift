import SwiftUI
import WebKit
import AppIntents
import UIKit

@main struct MyMoneyApp: App {
    var body: some Scene { WindowGroup { ContentView() } }
}
struct ContentView: View {
    var body: some View {
        NativeWebView().ignoresSafeArea(edges: .bottom).preferredColorScheme(.dark)
    }
}
struct NativeWebView: UIViewRepresentable {
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let controller = WKUserContentController()
        controller.add(context.coordinator, name: "nativeReady")
        config.userContentController = controller
        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = UIColor(red: 16/255, green: 17/255, blue: 20/255, alpha: 1)
        web.scrollView.backgroundColor = web.backgroundColor
        context.coordinator.webView = web
        if let url = Bundle.main.url(forResource: "MyMoney", withExtension: "html") {
            web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        }
        return web
    }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator() }
    final class Coordinator: NSObject, WKScriptMessageHandler {
        weak var webView: WKWebView?
        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "nativeReady",
                  let queue = UserDefaults.standard.array(forKey: "myMoneyQuickEntries"),
                  !queue.isEmpty,
                  let data = try? JSONSerialization.data(withJSONObject: queue),
                  let json = String(data: data, encoding: .utf8) else { return }
            webView?.evaluateJavaScript("window.receiveNativeEntries && window.receiveNativeEntries(\(json));") { _, error in
                if error == nil { UserDefaults.standard.removeObject(forKey: "myMoneyQuickEntries") }
            }
        }
    }
}
struct QuickAddIntent: AppIntent {
    static var title: LocalizedStringResource = "Quick Add to My Money"
    static var description = IntentDescription("Add an income or expense to My Money.")
    @Parameter(title: "Type", default: "Expense") var entryType: String
    @Parameter(title: "Amount (₹)") var amount: Double
    @Parameter(title: "Category", default: "Other") var category: String
    @Parameter(title: "Note", default: "") var note: String
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard amount.isFinite, amount > 0 else { return .result(dialog: "Enter an amount greater than zero.") }
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = .current
        df.dateFormat = "yyyy-MM-dd"
        let item: [String: Any] = ["id": Int(Date().timeIntervalSince1970 * 1000),
          "type": entryType.lowercased() == "income" ? "Income" : "Expense",
          "amount": amount, "category": category, "note": note, "date": df.string(from: Date())]
        var queue = UserDefaults.standard.array(forKey: "myMoneyQuickEntries") as? [[String: Any]] ?? []
        queue.append(item)
        UserDefaults.standard.set(queue, forKey: "myMoneyQuickEntries")
        return .result(dialog: "Saved. Open My Money to sync the entry.")
    }
}
struct MyMoneyShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: QuickAddIntent(), phrases: ["Add an entry in \(.applicationName)"],
                    shortTitle: "Quick Add", systemImageName: "indianrupeesign.circle")
    }
}