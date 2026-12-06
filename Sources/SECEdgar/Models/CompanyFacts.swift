//
//  CompanyFacts.swift
//  SECEdgar
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// Every number a company has tagged in its filings —
/// `data.sec.gov/api/xbrl/companyfacts`.
///
/// Facts sit under a taxonomy (`us-gaap` for US filers, `ifrs-full` for
/// foreign ones filing 20-Fs, `dei` for cover-page facts like shares
/// outstanding), then a concept (`NetIncomeLoss`), then a unit (`USD`,
/// `EUR`, `USD/shares`, `shares`).
public struct CompanyFacts: Sendable, Codable, Equatable {
    public let cik: Int
    public let name: String
    /// taxonomy → concept → its facts.
    public let taxonomies: [String: [String: Concept]]

    public init(cik: Int, name: String, taxonomies: [String: [String: Concept]]) {
        self.cik = cik
        self.name = name
        self.taxonomies = taxonomies
    }

    /// One concept's facts, by taxonomy and name.
    public func concept(_ taxonomy: String, _ name: String) -> Concept? {
        taxonomies[taxonomy]?[name]
    }

    /// Whether the company has tagged any financial statements at all. A new
    /// listing often has not: Anthropic's facts held only filing-fee data on
    /// 2026-12-06.
    public var hasFinancials: Bool {
        taxonomies.keys.contains("us-gaap") || taxonomies.keys.contains("ifrs-full")
    }
}

/// One concept: its label and its facts in each unit.
public struct Concept: Sendable, Codable, Equatable {
    public let label: String?
    /// unit → facts, e.g. `"USD": [...]`.
    public let units: [String: [Fact]]

    public init(label: String?, units: [String: [Fact]]) {
        self.label = label
        self.units = units
    }
}

/// One reported value.
public struct Fact: Sendable, Codable, Equatable {
    /// The period's first day; nil for a balance at a moment (`Assets`).
    public let start: Date?
    /// The period's last day, or the moment of a balance.
    public let end: Date
    public let value: Double
    /// The fiscal year and part (`FY`, `Q1`…) of the FILING — a 10-K also
    /// repeats prior years under its own `fy`, so read `end`, not this.
    public let fiscalYear: Int?
    public let fiscalPeriod: String?
    /// The form it came from: `10-K`, `10-Q`, `20-F`…
    public let form: String
    public let filed: Date?

    public init(start: Date? = nil, end: Date, value: Double, fiscalYear: Int? = nil,
                fiscalPeriod: String? = nil, form: String, filed: Date? = nil) {
        self.start = start
        self.end = end
        self.value = value
        self.fiscalYear = fiscalYear
        self.fiscalPeriod = fiscalPeriod
        self.form = form
        self.filed = filed
    }

    /// The period's length in days; nil for a balance.
    public var days: Int? {
        start.map { Int(end.timeIntervalSince($0) / 86_400) + 1 }
    }
}

// MARK: - Wire shape

struct RawFacts: Decodable {
    struct RawConcept: Decodable {
        let label: String?
        let units: [String: [RawFact]]
    }
    struct RawFact: Decodable {
        let start: String?
        let end: String
        let val: Double
        let fy: Int?
        let fp: String?
        let form: String
        let filed: String?
    }
    let cik: Int
    let entityName: String
    let facts: [String: [String: RawConcept]]?

    private enum CodingKeys: String, CodingKey { case cik, entityName, facts }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // A number for Apple, a string for Anthropic — the same endpoint.
        if let number = try? c.decode(Int.self, forKey: .cik) {
            cik = number
        } else if let text = try? c.decode(String.self, forKey: .cik), let number = Int(text) {
            cik = number
        } else {
            throw DecodingError.dataCorruptedError(forKey: .cik, in: c, debugDescription: "cik is neither a number nor a numeric string")
        }
        entityName = (try? c.decode(String.self, forKey: .entityName)) ?? ""
        facts = try c.decodeIfPresent([String: [String: RawConcept]].self, forKey: .facts)
    }
}

extension CompanyFacts {
    init(raw: RawFacts) {
        var taxonomies: [String: [String: Concept]] = [:]
        for (taxonomy, concepts) in raw.facts ?? [:] {
            var converted: [String: Concept] = [:]
            for (name, concept) in concepts {
                var units: [String: [Fact]] = [:]
                for (unit, facts) in concept.units {
                    units[unit] = facts.compactMap { fact in
                        guard let end = Day.parse(fact.end) else { return nil }
                        return Fact(start: Day.parse(fact.start), end: end, value: fact.val,
                                    fiscalYear: fact.fy, fiscalPeriod: fact.fp, form: fact.form,
                                    filed: Day.parse(fact.filed))
                    }
                }
                converted[name] = Concept(label: concept.label, units: units)
            }
            taxonomies[taxonomy] = converted
        }
        self.init(cik: raw.cik, name: raw.entityName, taxonomies: taxonomies)
    }
}
