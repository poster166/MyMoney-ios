import SwiftUI
import WebKit
import AppIntents
import UIKit

private let quickQueueKey = "myMoneyQuickEntries"
private let syncNotification = Notification.Name("MyMoneySyncQuickEntries")

@main
struct MyMoneyApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
                    NotificationCenter.default.post(name: syncNotification, object: nil)
                }
        }
    }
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
        private var isReady = false

        override init() {
            super.init()
            NotificationCenter.default.addObserver(self, selector: #selector(syncPendingEntries), name: syncNotification, object: nil)
        }

        deinit { NotificationCenter.default.removeObserver(self) }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "nativeReady" else { return }
            isReady = true
            syncPendingEntries()
        }

        @objc private func syncPendingEntries() {
            guard isReady, let webView,
                  let queue = UserDefaults.standard.array(forKey: quickQueueKey) as? [[String: Any]], !queue.isEmpty,
                  let data = try? JSONSerialization.data(withJSONObject: queue),
                  let json = String(data: data, encoding: .utf8) else { return }

            webView.evaluateJavaScript("window.receiveNativeEntries ? window.receiveNativeEntries(\(json)) : -1;") { result, error in
                guard error == nil, let number = result as? NSNumber, number.intValue >= 0 else { return }
                let syncedIDs = Set(queue.compactMap { $0["id"] as? String })
                let latest = UserDefaults.standard.array(forKey: quickQueueKey) as? [[String: Any]] ?? []
                let remaining = latest.filter { !(syncedIDs.contains($0["id"] as? String ?? "")) }
                if remaining.isEmpty {
                    UserDefaults.standard.removeObject(forKey: quickQueueKey)
                } else {
                    UserDefaults.standard.set(remaining, forKey: quickQueueKey)
                }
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
    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Loan action")
    static var caseDisplayRepresentations: [LoanAction: DisplayRepresentation] = [
        .moneyLent: "Money lent", .moneyBorrowed: "Money borrowed",
        .repaymentMade: "Repayment made", .repaymentReceived: "Repayment received"
    ]
}

private let expenseCategories = [
    "College commute - Valsad Bardoli bus", "Local transport - auto/rikshaw",
    "College food - meals", "Tea/coffee/snacks", "Stationary/printing",
    "College projects/events", "Mobile recharge/data", "Personal care/grooming",
    "Friends/social outings", "Clothing/accesories", "Entertainment/games",
    "Health/medicines", "Subscriptions/apps", "Gifts/celebration",
    "Household/miscellanous", "Other"
]
private let incomeCategories = [
    "Allowance", "Salary", "Freelance", "Business", "Gift", "Interest",
    "Refund", "Investment return", "Other"
]

struct QuickCategoryOptions: DynamicOptionsProvider {
    @IntentParameterDependency<QuickAddIntent>(\.$entryType) var intent

    func results() async throws -> [String] {
        switch intent?.entryType {
        case .expense: return expenseCategories
        case .income: return incomeCategories
        default: return []
        }
    }
}

private func saveQuickEntry(type: String, amount: Double, category: String = "", person: String = "", discount: Double = 0, note: String = "") {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = .current
    formatter.dateFormat = "yyyy-MM-dd"

    let entry: [String: Any] = [
        "id": UUID().uuidString,
        "type": type,
        "amount": amount,
        "category": category,
        "person": person,
        "discount": discount,
        "note": note,
        "date": formatter.string(from: Date())
    ]

    var queue = UserDefaults.standard.array(forKey: quickQueueKey) as? [[String: Any]] ?? []
    queue.append(entry)
    UserDefaults.standard.set(queue, forKey: quickQueueKey)
    NotificationCenter.default.post(name: syncNotification, object: nil)
}

struct QuickAddIntent: AppIntent {
    static var title: LocalizedStringResource = "Quick Add to My Money"
    static var description = IntentDescription("Add an expense, income or loan entry to My Money.")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "Amount (₹)") var amount: Double?
    @Parameter(title: "Entry type") var entryType: QuickEntryKind?
    @Parameter(title: "Category", optionsProvider: QuickCategoryOptions()) var category: String?
    @Parameter(title: "Loan action") var loanAction: LoanAction?
    @Parameter(title: "Person") var person: String?
    @Parameter(title: "Discount (₹)") var discount: Double?
    @Parameter(title: "Note") var note: String?

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let amountValue = try await $amount.requestValue("What is the amount?")
        guard amountValue.isFinite, amountValue > 0 else {
            return .result(dialog: "Enter an amount greater than zero.")
        }

        let kind = try await $entryType.requestValue("Is this an expense, income or loan?")

        switch kind {
        case .expense, .income:
            let selectedCategory = try await $category.requestValue("Choose the appropriate category.")
            let allowed = kind == .expense ? expenseCategories : incomeCategories
            guard allowed.contains(selectedCategory) else {
                return .result(dialog: "Please choose a valid category for the selected entry type.")
            }
            let noteValue = try await $note.requestValue("Would you like to add an optional note? Say skip if you don't need one.")
            saveQuickEntry(type: kind.rawValue, amount: amountValue, category: selectedCategory, note: noteValue)

        case .loan:
            let action = try await $loanAction.requestValue("Is it money lent, money borrowed, repayment made or repayment received?")
            let name = try await $person.requestValue("Who is the person?")
            let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleanName.isEmpty else {
                return .result(dialog: "Please provide the person's name.")
            }

            let isRepayment = action == .repaymentMade || action == .repaymentReceived
            var discountValue = 0.0
            if isRepayment {
                let discountPrompt = action == .repaymentMade
                    ? "Enter the discount received, or say skip if there is none."
                    : "Enter the discount allowed, or say skip if there is none."
                let enteredDiscount = try await $discount.requestValue(IntentDialog(stringLiteral: discountPrompt))
                discountValue = enteredDiscount
                guard discountValue.isFinite, discountValue >= 0, discountValue <= amountValue else {
                    return .result(dialog: "Enter a valid discount amount no greater than the repayment amount.")
                }
            }

            let noteValue = try await $note.requestValue("Would you like to add an optional note? Say skip if you don't need one.")
            saveQuickEntry(type: action.rawValue, amount: amountValue, person: cleanName, discount: discountValue, note: noteValue)
        }

        return .result(dialog: "Saved to My Money.")
    }
}

struct MyMoneyShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: QuickAddIntent(),
            phrases: ["Quick add an entry in \(.applicationName)"],
            shortTitle: "Quick Add",
            systemImageName: "plus.circle"
        )
    }
}
