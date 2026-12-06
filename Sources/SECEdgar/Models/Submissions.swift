//
//  Submissions.swift
//  SECEdgar
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// A filer's profile and recent filings — `data.sec.gov/submissions`.
///
/// EDGAR sends the filings as parallel arrays (`form[i]`, `filingDate[i]`,
/// `accessionNumber[i]`…); they are zipped into `Filing`s here, newest first,
/// up to the last 1,000 or so.
public struct Submissions: Sendable, Codable, Equatable {
    public let cik: Int
    public let name: String
    public let tickers: [String]
    public let exchanges: [String]
    /// The industry, e.g. "Services-Prepackaged Software".
    public let industry: String?
    /// The fiscal year's last day as `MMDD` — Apple's is `0925`.
    public let fiscalYearEnd: String?
    public let filings: [Filing]

    public init(cik: Int, name: String, tickers: [String] = [], exchanges: [String] = [],
                industry: String? = nil, fiscalYearEnd: String? = nil, filings: [Filing] = []) {
        self.cik = cik
        self.name = name
        self.tickers = tickers
        self.exchanges = exchanges
        self.industry = industry
        self.fiscalYearEnd = fiscalYearEnd
        self.filings = filings
    }
}

/// The wire shape, zipped into `Submissions` by `init(raw:)`.
struct RawSubmissions: Decodable {
    struct Recent: Decodable {
        let accessionNumber: [String]
        let filingDate: [String]
        let reportDate: [String]?
        let form: [String]
        let items: [String]?
        let primaryDocument: [String]?
        let primaryDocDescription: [String]?
    }
    struct Filings: Decodable { let recent: Recent }

    let cik: String
    let name: String
    let tickers: [String]?
    let exchanges: [String?]?
    let sicDescription: String?
    let fiscalYearEnd: String?
    let filings: Filings
}

extension Submissions {
    init(raw: RawSubmissions) {
        let cik = Int(raw.cik) ?? 0
        let r = raw.filings.recent
        func at(_ list: [String]?, _ i: Int) -> String { list.map { i < $0.count ? $0[i] : "" } ?? "" }
        var filings: [Filing] = []
        for i in r.accessionNumber.indices {
            guard i < r.form.count, i < r.filingDate.count, let filed = Day.parse(r.filingDate[i]) else { continue }
            let document = at(r.primaryDocument, i)
            let description = at(r.primaryDocDescription, i)
            filings.append(Filing(
                accession: r.accessionNumber[i], form: r.form[i], filed: filed,
                reportDate: Day.parse(at(r.reportDate, i)),
                items: at(r.items, i).split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) },
                primaryDocument: document,
                documentDescription: description.isEmpty ? nil : description,
                url: Filing.documentURL(cik: cik, accession: r.accessionNumber[i], document: document)))
        }
        self.init(cik: cik, name: raw.name, tickers: raw.tickers ?? [],
                  exchanges: (raw.exchanges ?? []).compactMap { $0 },
                  industry: raw.sicDescription.flatMap { $0.isEmpty ? nil : $0 },
                  fiscalYearEnd: raw.fiscalYearEnd,
                  filings: filings.sorted { $0.filed > $1.filed })
    }
}

/// `YYYY-MM-DD`, at UTC midnight.
enum Day {
    private static let style = Date.ISO8601FormatStyle().year().month().day().dateSeparator(.dash)
    static func parse(_ text: String?) -> Date? {
        guard let text, text.count == 10 else { return nil }
        return try? style.parse(text)
    }
}
