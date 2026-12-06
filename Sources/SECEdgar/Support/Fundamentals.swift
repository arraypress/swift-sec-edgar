//
//  Fundamentals.swift
//  SECEdgar
//
//  Created by David Sherlock on 2026.
//
//  The headline figures, picked out of thousands of facts.
//
//  Four traps, each handled here:
//
//  1. ONE FIGURE, SEVERAL CONCEPTS. Apple tagged revenue as `Revenues` until
//     2018 and `RevenueFromContractWithCustomerExcludingAssessedTax` since,
//     so every candidate is read and the latest period wins.
//  2. A 10-K REPEATS PRIOR YEARS under its own fiscal year, so a fact's `fy`
//     says which filing it came from, not which year it measures. Periods
//     are chosen by `end` and length, never by `fy`.
//  3. QUARTERS AND YEARS MIX. A 10-K's facts include its fourth quarter; a
//     year is a period of 340–390 days from an annual form.
//  4. US-GAAP OR IFRS. A foreign filer (SAP, 20-F) tags `ifrs-full` concepts
//     in its own currency (EUR); both are read, and the unit says which.
//

import Foundation

/// A company's latest annual results and balance sheet, from its filings.
public struct Fundamentals: Sendable, Codable, Equatable {

    /// One figure and where it came from.
    public struct Figure: Sendable, Codable, Equatable {
        public let value: Double
        /// `USD`, `EUR`, `USD/shares`, `shares`…
        public let unit: String
        /// The period's last day (or the balance's moment).
        public let end: Date
        /// The form it came from.
        public let form: String
        /// The concept it was read from, `us-gaap:NetIncomeLoss`.
        public let concept: String

        public init(value: Double, unit: String, end: Date, form: String, concept: String) {
            self.value = value
            self.unit = unit
            self.end = end
            self.form = form
            self.concept = concept
        }

        /// The currency part of the unit: `USD` from `USD/shares`.
        public var currency: String? {
            let head = unit.split(separator: "/").first.map(String.init) ?? unit
            return head == "shares" || head == "pure" ? nil : head
        }
    }

    // The latest fiscal year (flows).
    public let revenue: Figure?
    public let grossProfit: Figure?
    public let operatingIncome: Figure?
    public let netIncome: Figure?
    public let epsDiluted: Figure?
    public let epsBasic: Figure?
    public let operatingCashFlow: Figure?
    public let dividendsPerShare: Figure?
    // The year before, for growth.
    public let priorRevenue: Figure?
    public let priorEPSDiluted: Figure?
    // The latest balance sheet (any annual or quarterly report).
    public let assets: Figure?
    public let liabilities: Figure?
    public let equity: Figure?
    public let cash: Figure?
    public let longTermDebt: Figure?
    /// Shares outstanding from the latest cover page, every class summed.
    public let sharesOutstanding: Figure?

    /// Revenue against the year before, as a fraction (0.064 = +6.4%).
    public var revenueGrowth: Double? { Fundamentals.growth(revenue, priorRevenue) }
    /// Diluted EPS against the year before.
    public var epsGrowth: Double? { Fundamentals.growth(epsDiluted, priorEPSDiluted) }
    public var grossMargin: Double? { Fundamentals.ratio(grossProfit, revenue) }
    public var operatingMargin: Double? { Fundamentals.ratio(operatingIncome, revenue) }
    public var netMargin: Double? { Fundamentals.ratio(netIncome, revenue) }

    static func growth(_ now: Figure?, _ before: Figure?) -> Double? {
        guard let now, let before, before.value != 0, now.unit == before.unit else { return nil }
        return (now.value - before.value) / abs(before.value)
    }

    /// A margin, only when both figures cover the same period in the same unit.
    static func ratio(_ part: Figure?, _ whole: Figure?) -> Double? {
        guard let part, let whole, whole.value != 0, part.unit == whole.unit, part.end == whole.end else { return nil }
        return part.value / whole.value
    }

    // MARK: - Reading

    static let annualForms: Set<String> = ["10-K", "10-K/A", "20-F", "20-F/A", "40-F", "40-F/A", "10-KT"]
    static let reportForms: Set<String> = annualForms.union(["10-Q", "10-Q/A", "6-K", "6-K/A"])

    public init(_ facts: CompanyFacts) {
        let flows = Reader(facts: facts)
        let revenues = flows.annual(
            us: ["RevenueFromContractWithCustomerExcludingAssessedTax", "Revenues", "SalesRevenueNet",
                 "RevenueFromContractWithCustomerIncludingAssessedTax"],
            ifrs: ["Revenue", "RevenueFromContractsWithCustomers"])
        self.revenue = revenues.latest
        self.priorRevenue = revenues.prior
        self.grossProfit = flows.annual(us: ["GrossProfit"], ifrs: ["GrossProfit"]).latest
        self.operatingIncome = flows.annual(us: ["OperatingIncomeLoss"],
                                            ifrs: ["ProfitLossFromOperatingActivities"]).latest
        self.netIncome = flows.annual(us: ["NetIncomeLoss", "ProfitLoss"],
                                      ifrs: ["ProfitLossAttributableToOwnersOfParent", "ProfitLoss"]).latest
        let diluted = flows.annual(us: ["EarningsPerShareDiluted", "EarningsPerShareBasicAndDiluted"],
                                   ifrs: ["DilutedEarningsLossPerShare"])
        self.epsDiluted = diluted.latest
        self.priorEPSDiluted = diluted.prior
        self.epsBasic = flows.annual(us: ["EarningsPerShareBasic", "EarningsPerShareBasicAndDiluted"],
                                     ifrs: ["BasicEarningsLossPerShare"]).latest
        self.operatingCashFlow = flows.annual(
            us: ["NetCashProvidedByUsedInOperatingActivities",
                 "NetCashProvidedByUsedInOperatingActivitiesContinuingOperations"],
            ifrs: ["CashFlowsFromUsedInOperatingActivities"]).latest
        self.dividendsPerShare = flows.annual(
            us: ["CommonStockDividendsPerShareDeclared", "CommonStockDividendsPerShareCashPaid"],
            ifrs: ["DividendsRecognisedAsDistributionsToOwnersPerShare"]).latest

        self.assets = flows.balance(us: ["Assets"], ifrs: ["Assets"])
        self.liabilities = flows.balance(us: ["Liabilities"], ifrs: ["Liabilities"])
        self.equity = flows.balance(
            us: ["StockholdersEquity", "StockholdersEquityIncludingPortionAttributableToNoncontrollingInterest"],
            ifrs: ["EquityAttributableToOwnersOfParent", "Equity"])
        self.cash = flows.balance(us: ["CashAndCashEquivalentsAtCarryingValue"], ifrs: ["CashAndCashEquivalents"])
        self.longTermDebt = flows.balance(us: ["LongTermDebt", "LongTermDebtNoncurrent"], ifrs: [])
        self.sharesOutstanding = flows.shares()
    }

    /// Picks periods out of one company's facts.
    struct Reader {
        let facts: CompanyFacts

        /// Every (concept, unit, fact) under the given names, both taxonomies.
        private func candidates(us: [String], ifrs: [String]) -> [(String, String, Fact)] {
            let names = us.map { ("us-gaap", $0) } + ifrs.map { ("ifrs-full", $0) }
            return names.flatMap { taxonomy, name -> [(String, String, Fact)] in
                guard let concept = facts.concept(taxonomy, name) else { return [] }
                return concept.units.flatMap { unit, list in list.map { ("\(taxonomy):\(name)", unit, $0) } }
            }
        }

        private func figure(_ c: (String, String, Fact)) -> Figure {
            Figure(value: c.2.value, unit: c.1, end: c.2.end, form: c.2.form, concept: c.0)
        }

        /// The latest fiscal year, and the one ending about a year before it
        /// in the same concept and unit.
        func annual(us: [String], ifrs: [String]) -> (latest: Figure?, prior: Figure?) {
            let years = candidates(us: us, ifrs: ifrs).filter {
                Fundamentals.annualForms.contains($0.2.form) && (340...390).contains($0.2.days ?? 0)
            }
            guard let latest = years.max(by: { Reader.earlier($0.2, $1.2) }) else { return (nil, nil) }
            let prior = years
                .filter { $0.0 == latest.0 && $0.1 == latest.1 }
                .filter { (330...400).contains(Int(latest.2.end.timeIntervalSince($0.2.end) / 86_400)) }
                .max(by: { Reader.earlier($0.2, $1.2) })
            return (figure(latest), prior.map(figure))
        }

        /// The latest balance-sheet value from any annual or quarterly report.
        func balance(us: [String], ifrs: [String]) -> Figure? {
            candidates(us: us, ifrs: ifrs)
                .filter { $0.2.start == nil && Fundamentals.reportForms.contains($0.2.form) }
                .max(by: { Reader.earlier($0.2, $1.2) })
                .map(figure)
        }

        /// Shares outstanding: the cover page's count, or the balance
        /// sheet's, whichever is later.
        ///
        /// A cover page with several classes reports one fact per class at
        /// the same date in the same filing; they are summed. But a company
        /// that tags its classes as dimensions (Alphabet: A, B, C) has NO
        /// cover-page count here at all — company facts carry only
        /// undimensioned values — so the balance sheet's
        /// `CommonStockSharesOutstanding` stands in.
        func shares() -> Figure? {
            var cover: Figure?
            if let list = facts.concept("dei", "EntityCommonStockSharesOutstanding")?.units["shares"],
               let latest = list.max(by: Reader.earlier) {
                let same = list.filter { $0.end == latest.end && $0.filed == latest.filed && $0.form == latest.form }
                cover = Figure(value: same.map(\.value).reduce(0, +), unit: "shares", end: latest.end,
                               form: latest.form, concept: "dei:EntityCommonStockSharesOutstanding")
            }
            let sheet = balance(us: ["CommonStockSharesOutstanding"], ifrs: [])
            guard let cover else { return sheet }
            guard let sheet else { return cover }
            return sheet.end > cover.end ? sheet : cover
        }

        /// Ordered by period end, then by filing date: a restatement filed
        /// later replaces the original.
        static func earlier(_ a: Fact, _ b: Fact) -> Bool {
            if a.end != b.end { return a.end < b.end }
            return (a.filed ?? .distantPast) < (b.filed ?? .distantPast)
        }
    }
}
