//
//  Filing.swift
//  SECEdgar
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// One document a company filed: a 10-K, an 8-K, an insider's Form 4…
public struct Filing: Sendable, Codable, Equatable, Identifiable {
    /// The accession number, `0001628280-26-075973`.
    public let accession: String
    /// The form type: `10-K`, `10-Q`, `8-K`, `4`, `S-1`, `20-F`…
    public let form: String
    /// The day it was filed.
    public let filed: Date
    /// The period it reports on, when it has one.
    public let reportDate: Date?
    /// An 8-K's item numbers — `2.02` is results, `5.02` an executive change.
    public let items: [String]
    /// The main document's file name.
    public let primaryDocument: String
    /// The SEC's description of the main document, often empty.
    public let documentDescription: String?
    /// The main document's URL on sec.gov.
    public let url: URL?

    public var id: String { accession }

    public init(accession: String, form: String, filed: Date, reportDate: Date? = nil,
                items: [String] = [], primaryDocument: String, documentDescription: String? = nil,
                url: URL? = nil) {
        self.accession = accession
        self.form = form
        self.filed = filed
        self.reportDate = reportDate
        self.items = items
        self.primaryDocument = primaryDocument
        self.documentDescription = documentDescription
        self.url = url
    }

    /// The sec.gov URL of a filing's main document.
    static func documentURL(cik: Int, accession: String, document: String) -> URL? {
        guard !document.isEmpty else { return nil }
        let folder = accession.replacingOccurrences(of: "-", with: "")
        return URL(string: "https://www.sec.gov/Archives/edgar/data/\(cik)/\(folder)/\(document)")
    }
}
