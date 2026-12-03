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
            webView?.evaluateJavaScript("window.receiveNativeEntries ? window.receiveNativeEntries(\(json)) : -1;") { result, error in
                guard error == nil, let count = result as? Int, count >= 0 else { return }
                UserDefaults.standard.removeObject(forKey: "myMoneyQuickEntries")
            }
        }
    }
}
enum QuickEntryKind: String, AppEnum {
    case expense = "Expense"
    case income = "Income"
    case loan = "Loan"
    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Entry type")
    static var caseDisplayRepresentations: [QuickEntryKind: DisplayRepresentation] = [
        .expense: "Expense", .income: "Income", .loan: "Loan"
    ]
}

enum LoanAction: String, AppEnum {
    case moneyLent = "Money lent"
    case moneyBorrowed = "Money borrowed"
    case repaymentMade = "Repayment made"
    case repaymentReceived = "Repayment received"
    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Loan activity")
    static var caseDisplayRepresentations: [LoanAction: DisplayRepresentation] = [
        .moneyLent: "Money lent", .moneyBorrowed: "Money borrowed",
        .repaymentMade: "Repayment made", .repaymentReceived: "Repayment received"
    ]
}

enum QuickCategory: String, AppEnum {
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
    case allowance = "Allowance"
    case salary = "Salary"
    case freelance = "Freelance"
    case business = "Business"
    case gift = "Gift"
    case interest = "Interest"
    case refund = "Refund"
    case investmentReturn = "Investment return"
    case other = "Other"
    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Category")
    static var caseDisplayRepresentations: [QuickCategory: DisplayRepresentation] = [
        .collegeCommute: "College commute - Valsad Bardoli bus", .localTransport: "Local transport - auto/rikshaw",
        .collegeFood: "College food - meals", .teaCoffeeSnacks: "Tea/coffee/snacks",
        .stationaryPrinting: "Stationary/printing", .collegeProjectsEvents: "College projects/events",
        .mobileRechargeData: "Mobile recharge/data", .personalCareGrooming: "Personal care/grooming",
        .friendsSocialOutings: "Friends/social outings", .clothingAccessories: "Clothing/accesories",
        .entertainmentGames: "Entertainment/games", .healthMedicines: "Health/medicines",
        .subscriptionsApps: "Subscriptions/apps", .giftsCelebration: "Gifts/celebration",
        .householdMiscellaneous: "Household/miscellanous", .allowance: "Allowance",
        .salary: "Salary", .freelance: "Freelance", .business: "Business", .gift: "Gift",
        .interest: "Interest", .refund: "Refund", .investmentReturn: "Investment return", .other: "Other"
    ]
}

struct QuickAddIntent: AppIntent {
    static var title: LocalizedStringResource = "Quick Add to My Money"
    static var description = IntentDescription("Add an income, expense, or loan activity to My Money.")

    @Parameter(title: "Amount (₹)") var amount: Double
    @Parameter(title: "Entry type") var entryType: QuickEntryKind
    @Parameter(title: "Category") var category: QuickCategory?
    @Parameter(title: "Person") var person: String?
    @Parameter(title: "Loan activity") var loanAction: LoanAction?
    @Parameter(title: "Discount (₹)") var discount: Double?

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard amount.isFinite, amount > 0 else {
            return .result(dialog: "Enter an amount greater than zero.")
        }

        let savedType: String
        let savedCategory: String
        var savedPerson = ""
        var savedDiscount = 0.0

        switch entryType {
        case .expense, .income:
            let selectedCategory = try await $category.requestValue(IntentDialog("Choose a category."))
            let incomeCategories = ["Allowance", "Salary", "Freelance", "Business", "Gift", "Interest", "Refund", "Investment return", "Other"]
            let expenseCategories = ["College commute - Valsad Bardoli bus", "Local transport - auto/rikshaw",
                "College food - meals", "Tea/coffee/snacks", "Stationary/printing",
                "College projects/events", "Mobile recharge/data", "Personal care/grooming",
                "Friends/social outings", "Clothing/accesories", "Entertainment/games",
                "Health/medicines", "Subscriptions/apps", "Gifts/celebration",
                "Household/miscellanous", "Other"]
            let validCategories = entryType == .income ? incomeCategories : expenseCategories
            guard validCategories.contains(selectedCategory.rawValue) else {
                throw $category.needsValueError(IntentDialog("Choose a category for the selected entry type."))
            }
            savedType = entryType == .income ? "Income" : "Expense"
            savedCategory = selectedCategory.rawValue
        case .loan:
            let selectedPerson = try await $person.requestValue(IntentDialog("Who is this loan activity with?"))
            let selectedAction = try await $loanAction.requestValue(IntentDialog("Choose the loan activity."))
            savedPerson = selectedPerson
            savedType = selectedAction.rawValue
            savedCategory = ""
            if selectedAction == .repaymentMade || selectedAction == .repaymentReceived {
                let selectedDiscount = try await $discount.requestValue(IntentDialog("Enter the discount amount, or enter zero if there is no discount."))
                guard selectedDiscount.isFinite, selectedDiscount >= 0 else {
                    return .result(dialog: "Discount cannot be negative.")
                }
                savedDiscount = selectedDiscount
            }
        }

        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = .current
        df.dateFormat = "yyyy-MM-dd"
        let item: [String: Any] = [
            "id": Int(Date().timeIntervalSince1970 * 1000),
            "type": savedType, "amount": amount, "category": savedCategory,
            "person": savedPerson, "discount": savedDiscount,
            "note": "", "date": df.string(from: Date())
        ]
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