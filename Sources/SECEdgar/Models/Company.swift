//
//  Company.swift
//  SECEdgar
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// A company in the SEC's ticker list: who files under which CIK.
public struct Company: Sendable, Codable, Equatable, Hashable {
    /// The Central Index Key, the SEC's id for a filer.
    public let cik: Int
    /// The exchange ticker, as the SEC writes it (`BRK-B`).
    public let ticker: String
    /// The registered name.
    public let name: String

    public init(cik: Int, ticker: String, name: String) {
        self.cik = cik
        self.ticker = ticker
        self.name = name
    }

    /// The CIK as EDGAR's URLs spell it: ten digits, zero-padded.
    public var paddedCIK: String { String(format: "%010d", cik) }
}
