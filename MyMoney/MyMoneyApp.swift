import SwiftUI
import WebKit
import AppIntents
import UIKit

@main struct MyMoneyApp: App { var body: some Scene { WindowGroup { ContentView() } } }
struct ContentView: View { var body: some View { NativeWebView().ignoresSafeArea(edges: .bottom).preferredColorScheme(.dark) } }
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
        if let url = Bundle.main.url(forResource: "MyMoney", withExtension: "html") { web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent()) }
        return web
    }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator() }
    final class Coordinator: NSObject, WKScriptMessageHandler {
        weak var webView: WKWebView?
        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "nativeReady", let queue = UserDefaults.standard.array(forKey: "myMoneyQuickEntries"), !queue.isEmpty,
                  let data = try? JSONSerialization.data(withJSONObject: queue), let json = String(data: data, encoding: .utf8) else { return }
            webView?.evaluateJavaScript("window.receiveNativeEntries ? window.receiveNativeEntries(\(json)) : -1;") { result, error in
                guard error == nil, let number = result as? NSNumber, number.intValue >= 0 else { return }
                UserDefaults.standard.removeObject(forKey: "myMoneyQuickEntries")
            }
        }
    }
}
enum ExpenseCategory: String, AppEnum {
    case collegeCommute = "College commute - Valsad Bardoli bus"
    case localTransport = "Local transport - auto/rikshaw"
    case collegeFood = "College food - meals"
    case teaCoffeeSnacks = "Tea/coffee/snacks"
    case stationaryPrinting = "Stationary/printing"
    case collegeProjectsEvents = "College projects/events"
    case mobileRechargeData = "Mobile recharge/data"
    case personalCareGrooming = "Personal care/grooming"
    case friendsSocialOutings = "Friends/social outings"
    case clothingAccessories = "Clothing/accesories"
    case entertainmentGames = "Entertainment/games"
    case healthMedicines = "Health/medicines"
    case subscriptionsApps = "Subscriptions/apps"
    case giftsCelebration = "Gifts/celebration"
    case householdMiscellaneous = "Household/miscellanous"
    case other = "Other"
    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Expense category")
    static var caseDisplayRepresentations: [ExpenseCategory: DisplayRepresentation] = [
        .collegeCommute: "College commute - Valsad Bardoli bus", .localTransport: "Local transport - auto/rikshaw",
        .collegeFood: "College food - meals", .teaCoffeeSnacks: "Tea/coffee/snacks", .stationaryPrinting: "Stationary/printing",
        .collegeProjectsEvents: "College projects/events", .mobileRechargeData: "Mobile recharge/data",
        .personalCareGrooming: "Personal care/grooming", .friendsSocialOutings: "Friends/social outings",
        .clothingAccessories: "Clothing/accesories", .entertainmentGames: "Entertainment/games",
        .healthMedicines: "Health/medicines", .subscriptionsApps: "Subscriptions/apps", .giftsCelebration: "Gifts/celebration",
        .householdMiscellaneous: "Household/miscellanous", .other: "Other"
    ]
}
enum IncomeCategory: String, AppEnum {
    case allowance = "Allowance"
    case salary = "Salary"
    case freelance = "Freelance"
    case business = "Business"
    case gift = "Gift"
    case interest = "Interest"
    case refund = "Refund"
    case investmentReturn = "Investment return"
    case other = "Other"
    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Income category")
    static var caseDisplayRepresentations: [IncomeCategory: DisplayRepresentation] = [
        .allowance: "Allowance", .salary: "Salary", .freelance: "Freelance", .business: "Business",
        .gift: "Gift", .interest: "Interest", .refund: "Refund", .investmentReturn: "Investment return", .other: "Other"
    ]
}
private func saveQuickEntry(type: String, amount: Double, category: String) {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = .current
    formatter.dateFormat = "yyyy-MM-dd"
    let entry: [String: Any] = ["id": UUID().uuidString, "type": type, "amount": amount, "category": category,
                                "person": "", "discount": 0, "note": "", "date": formatter.string(from: Date())]
    var queue = UserDefaults.standard.array(forKey: "myMoneyQuickEntries") as? [[String: Any]] ?? []
    queue.append(entry)
    UserDefaults.standard.set(queue, forKey: "myMoneyQuickEntries")
}
struct AddExpenseIntent: AppIntent {
    static var title: LocalizedStringResource = "Add Expense to My Money"
    static var description = IntentDescription("Record an expense using expense categories only.")
    static var openAppWhenRun: Bool = true
    @Parameter(title: "Amount (₹)") var amount: Double
    @Parameter(title: "Expense category") var category: ExpenseCategory
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard amount.isFinite, amount > 0 else { return .result(dialog: "Enter an amount greater than zero.") }
        saveQuickEntry(type: "Expense", amount: amount, category: category.rawValue)
        return .result(dialog: "Expense saved. My Money is opening to sync it.")
    }
}
struct AddIncomeIntent: AppIntent {
    static var title: LocalizedStringResource = "Add Income to My Money"
    static var description = IntentDescription("Record income using income categories only.")
    static var openAppWhenRun: Bool = true
    @Parameter(title: "Amount (₹)") var amount: Double
    @Parameter(title: "Income category") var category: IncomeCategory
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard amount.isFinite, amount > 0 else { return .result(dialog: "Enter an amount greater than zero.") }
        saveQuickEntry(type: "Income", amount: amount, category: category.rawValue)
        return .result(dialog: "Income saved. My Money is opening to sync it.")
    }
}
struct MyMoneyShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: AddExpenseIntent(), phrases: ["Add an expense in \(.applicationName)"], shortTitle: "Add Expense", systemImageName: "minus.circle")
        AppShortcut(intent: AddIncomeIntent(), phrases: ["Add income in \(.applicationName)"], shortTitle: "Add Income", systemImageName: "plus.circle")
    }
}