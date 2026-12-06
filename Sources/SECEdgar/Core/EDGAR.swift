//
//  EDGAR.swift
//  SECEdgar
//
//  Created by David Sherlock on 2026.
//
//  SEC EDGAR, keyless: who a ticker is, what it filed, and the numbers in
//  those filings.
//
//  The SEC asks every automated client to say who it is: a User-Agent naming
//  the application and a contact email, and no more than 10 requests a
//  second. Requests without one are refused with 403. This library ships NO
//  contact — a shared address baked into a library would be every user's
//  traffic under one person's name — so `init` requires the caller's own.
//  See https://www.sec.gov/os/accessing-edgar-data.
//

import Foundation

public struct EDGAR: Sendable {

    /// Sends one request; replaceable so tests run offline.
    public typealias Transport = @Sendable (URLRequest) async throws -> (Data, HTTPURLResponse)

    /// The User-Agent sent: `"<application> <contact>"`, as the SEC asks.
    public let userAgent: String
    private let transport: Transport

    /// - Parameters:
    ///   - contact: Your email address (or "Name email"). Required by the SEC.
    ///   - application: Names the software in the User-Agent.
    /// - Throws: `EDGARError.missingContact` when `contact` holds no `@`.
    public init(contact: String, application: String = "swift-sec-edgar",
                transport: Transport? = nil) throws {
        let contact = contact.trimmingCharacters(in: .whitespacesAndNewlines)
        guard contact.contains("@") else { throw EDGARError.missingContact }
        self.userAgent = "\(application) \(contact)"
        self.transport = transport ?? { request in
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw EDGARError.malformed("not an HTTP response")
            }
            return (data, http)
        }
    }

    // MARK: - Companies

    /// Every company in the SEC's ticker list (about 10,000; ~200 KB).
    public func companies() async throws -> [Company] {
        let data = try await get("https://www.sec.gov/files/company_tickers.json")
        struct Row: Decodable { let cik_str: Int; let ticker: String; let title: String }
        let rows = try decode([String: Row].self, from: data)
        return rows.values
            .map { Company(cik: $0.cik_str, ticker: $0.ticker, name: $0.title) }
            .sorted { $0.cik == $1.cik ? $0.ticker < $1.ticker : $0.cik < $1.cik }
    }

    /// The company trading as `ticker`. Case does not matter, and Yahoo's
    /// class separator (`BRK.B`) is read as the SEC's (`BRK-B`).
    public func company(ticker: String) async throws -> Company {
        let wanted = EDGAR.normalise(ticker)
        guard let company = try await companies().first(where: { $0.ticker == wanted }) else {
            throw EDGARError.notFound("SEC filer with ticker '\(wanted)'")
        }
        return company
    }

    static func normalise(_ ticker: String) -> String {
        ticker.trimmingCharacters(in: .whitespaces).uppercased().replacingOccurrences(of: ".", with: "-")
    }

    // MARK: - Filings and facts

    /// A filer's profile and its recent filings, newest first.
    public func submissions(cik: Int) async throws -> Submissions {
        let data = try await get("https://data.sec.gov/submissions/CIK\(String(format: "%010d", cik)).json",
                                 missing: "filer with CIK \(cik)")
        return Submissions(raw: try decode(RawSubmissions.self, from: data))
    }

    /// Every number the company has tagged in its filings. A filer that has
    /// tagged none (a new listing) comes back with `hasFinancials == false`.
    public func facts(cik: Int) async throws -> CompanyFacts {
        let data = try await get("https://data.sec.gov/api/xbrl/companyfacts/CIK\(String(format: "%010d", cik)).json",
                                 missing: "XBRL facts for CIK \(cik)")
        return CompanyFacts(raw: try decode(RawFacts.self, from: data))
    }

    /// The headline annual figures and latest balance sheet.
    public func fundamentals(cik: Int) async throws -> Fundamentals {
        Fundamentals(try await facts(cik: cik))
    }

    // MARK: - Transport

    private func get(_ address: String, missing: String? = nil) async throws -> Data {
        guard let url = URL(string: address) else { throw EDGARError.malformed("bad URL \(address)") }
        var request = URLRequest(url: url)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await transport(request)
        switch response.statusCode {
        case 200: return data
        case 404: throw EDGARError.notFound(missing ?? url.path)
        case 403: throw EDGARError.forbidden
        case 429:
            throw EDGARError.rateLimited(retryAfter: response.value(forHTTPHeaderField: "Retry-After").flatMap(Int.init))
        default: throw EDGARError.http(response.statusCode)
        }
    }

    private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw EDGARError.malformed(error.localizedDescription)
        }
    }
}
