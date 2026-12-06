//
//  SECEdgarTests.swift
//  SECEdgarTests
//
//  Created by David Sherlock on 2026.
//
//  Offline, on facts copied from data.sec.gov on 2026-12-06. The traps
//  pinned: a 10-K repeating prior years under its own `fy`, a fourth
//  quarter inside a 10-K, a concept retired for another, IFRS in EUR, and a
//  new listing with no financials at all.
//

import Foundation
import XCTest
@testable import SECEdgar

final class SECEdgarTests: XCTestCase {

    private final class Recorder: @unchecked Sendable {
        var requests: [URLRequest] = []
        let bodies: [String: (Int, String)]
        init(_ bodies: [String: (Int, String)]) { self.bodies = bodies }
        var transport: EDGAR.Transport {
            { [self] request in
                requests.append(request)
                let (status, body) = bodies.first { request.url!.absoluteString.contains($0.key) }?.value ?? (404, "")
                return (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: status,
                                                         httpVersion: nil, headerFields: [:])!)
            }
        }
    }

    private func edgar(_ bodies: [String: (Int, String)]) throws -> (EDGAR, Recorder) {
        let recorder = Recorder(bodies)
        return (try EDGAR(contact: "dev@example.com", application: "test-app", transport: recorder.transport), recorder)
    }

    private func day(_ text: String) -> Date { Day.parse(text)! }

    /// Apple's facts as filed: the FY2026 10-K repeats FY2024 and FY2025 with
    /// `fy: 2026`; `Revenues` stopped in 2018 and includes a Q4 quarter.
    private let appleFacts = """
    { "cik": 320193, "entityName": "Apple Inc.", "facts": {
      "dei": { "EntityCommonStockSharesOutstanding": { "label": "Shares", "units": { "shares": [
        {"end":"2026-07-17","val":14594180000,"fy":2026,"fp":"Q3","form":"10-Q","filed":"2026-07-31"},
        {"end":"2026-10-23","val":14532182000,"fy":2026,"fp":"FY","form":"10-K","filed":"2026-11-03"} ] } } },
      "us-gaap": {
        "Revenues": { "label": "Revenues", "units": { "USD": [
          {"start":"2017-10-01","end":"2018-09-29","val":265595000000,"fy":2018,"fp":"FY","form":"10-K","filed":"2018-11-05"},
          {"start":"2018-07-01","end":"2018-09-29","val":62900000000,"fy":2018,"fp":"FY","form":"10-K","filed":"2018-11-05"} ] } },
        "RevenueFromContractWithCustomerExcludingAssessedTax": { "label": "Revenue", "units": { "USD": [
          {"start":"2023-10-01","end":"2024-09-28","val":391035000000,"fy":2026,"fp":"FY","form":"10-K","filed":"2026-11-03"},
          {"start":"2024-09-29","end":"2025-09-27","val":416161000000,"fy":2026,"fp":"FY","form":"10-K","filed":"2026-11-03"},
          {"start":"2025-09-28","end":"2026-09-26","val":478834000000,"fy":2026,"fp":"FY","form":"10-K","filed":"2026-11-03"},
          {"start":"2026-06-28","end":"2026-09-26","val":102466000000,"fy":2026,"fp":"FY","form":"10-K","filed":"2026-11-03"} ] } },
        "GrossProfit": { "label": "Gross", "units": { "USD": [
          {"start":"2025-09-28","end":"2026-09-26","val":233602000000,"fy":2026,"fp":"FY","form":"10-K","filed":"2026-11-03"} ] } },
        "NetIncomeLoss": { "label": "Net", "units": { "USD": [
          {"start":"2025-09-28","end":"2026-09-26","val":132175000000,"fy":2026,"fp":"FY","form":"10-K","filed":"2026-11-03"} ] } },
        "EarningsPerShareDiluted": { "label": "EPS", "units": { "USD/shares": [
          {"start":"2023-10-01","end":"2024-09-28","val":6.08,"fy":2026,"fp":"FY","form":"10-K","filed":"2026-11-03"},
          {"start":"2024-09-29","end":"2025-09-27","val":7.46,"fy":2026,"fp":"FY","form":"10-K","filed":"2026-11-03"},
          {"start":"2025-09-28","end":"2026-09-26","val":8.98,"fy":2026,"fp":"FY","form":"10-K","filed":"2026-11-03"},
          {"start":"2026-06-28","end":"2026-09-26","val":1.85,"fy":2026,"fp":"FY","form":"10-K","filed":"2026-11-03"} ] } },
        "Assets": { "label": "Assets", "units": { "USD": [
          {"end":"2026-03-28","val":371082000000,"fy":2026,"fp":"Q2","form":"10-Q","filed":"2026-05-01"},
          {"end":"2026-09-26","val":404548000000,"fy":2026,"fp":"FY","form":"10-K","filed":"2026-11-03"},
          {"end":"2026-09-26","val":404548000000,"fy":2026,"fp":"FY","form":"8-K","filed":"2026-11-20"} ] } }
      } } }
    """

    /// SAP, a 20-F filer: IFRS concepts in EUR, last year repeated.
    private let sapFacts = """
    { "cik": 1000184, "entityName": "SAP SE", "facts": { "ifrs-full": {
      "Revenue": { "label": "Revenue", "units": { "EUR": [
        {"start":"2024-01-01","end":"2024-12-31","val":34176000000,"fy":2024,"fp":"FY","form":"20-F","filed":"2025-02-27"},
        {"start":"2024-01-01","end":"2024-12-31","val":34176000000,"fy":2025,"fp":"FY","form":"20-F","filed":"2026-02-26"},
        {"start":"2025-01-01","end":"2025-12-31","val":36800000000,"fy":2025,"fp":"FY","form":"20-F","filed":"2026-02-26"} ] } },
      "DilutedEarningsLossPerShare": { "label": "EPS", "units": { "EUR/shares": [
        {"start":"2024-01-01","end":"2024-12-31","val":2.65,"fy":2025,"fp":"FY","form":"20-F","filed":"2026-02-26"},
        {"start":"2025-01-01","end":"2025-12-31","val":6.1,"fy":2025,"fp":"FY","form":"20-F","filed":"2026-02-26"} ] } } } } }
    """

    /// Anthropic two weeks after listing: filing-fee facts only.
    private let anthropicFacts = """
    { "cik": "2130357", "entityName": "Anthropic, PBC", "facts": { "ffd": { "NetFeeAmt": { "label": "", "units": { "USD": [
      {"end":"2026-10-20","val":87000,"fy":null,"fp":null,"form":"S-1","filed":"2026-10-26"} ] } } } } }
    """

    // MARK: Contact

    func testAContactIsRequiredAndNoneIsShipped() throws {
        XCTAssertThrowsError(try EDGAR(contact: "")) { XCTAssertEqual($0 as? EDGARError, .missingContact) }
        XCTAssertThrowsError(try EDGAR(contact: "  not an email ")) { XCTAssertEqual($0 as? EDGARError, .missingContact) }
        XCTAssertEqual(try EDGAR(contact: " dev@example.com\n", application: "market").userAgent, "market dev@example.com")
    }

    func testEveryRequestCarriesTheContact() async throws {
        let (client, recorder) = try edgar(["company_tickers.json": (200, #"{"0":{"cik_str":320193,"ticker":"AAPL","title":"Apple Inc."}}"#)])
        _ = try await client.companies()
        XCTAssertEqual(recorder.requests.first?.value(forHTTPHeaderField: "User-Agent"), "test-app dev@example.com")
    }

    // MARK: Companies

    func testTickersResolveCaseAndClassSeparatorInsensitively() async throws {
        let (client, _) = try edgar(["company_tickers.json": (200, """
        {"0":{"cik_str":320193,"ticker":"AAPL","title":"Apple Inc."},
         "1":{"cik_str":1067983,"ticker":"BRK-B","title":"BERKSHIRE HATHAWAY INC"},
         "2":{"cik_str":2130357,"ticker":"ANT","title":"Anthropic, PBC"}}
        """)])
        let apple = try await client.company(ticker: "aapl")
        XCTAssertEqual(apple, Company(cik: 320193, ticker: "AAPL", name: "Apple Inc."))
        XCTAssertEqual(apple.paddedCIK, "0000320193")
        let berkshire = try await client.company(ticker: "BRK.B")
        XCTAssertEqual(berkshire.cik, 1067983, "Yahoo's BRK.B is the SEC's BRK-B")
        do { _ = try await client.company(ticker: "VOD.L"); XCTFail() } catch EDGARError.notFound {}
    }

    // MARK: Fundamentals

    func testTheLatestYearIsChosenByPeriodNotByTheFilingsFiscalYear() throws {
        let facts = CompanyFacts(raw: try JSONDecoder().decode(RawFacts.self, from: Data(appleFacts.utf8)))
        let f = Fundamentals(facts)

        XCTAssertEqual(f.revenue?.value, 478_834_000_000, "not 2018's Revenues, not the Q4 quarter")
        XCTAssertEqual(f.revenue?.concept, "us-gaap:RevenueFromContractWithCustomerExcludingAssessedTax")
        XCTAssertEqual(f.revenue?.end, day("2026-09-26"))
        XCTAssertEqual(f.priorRevenue?.value, 416_161_000_000, "the year before, from the same 10-K")
        XCTAssertEqual(f.revenueGrowth!, 0.1506, accuracy: 0.0001)

        XCTAssertEqual(f.epsDiluted?.value, 8.98, "the year, not the quarter's 1.85")
        XCTAssertEqual(f.epsDiluted?.currency, "USD")
        XCTAssertEqual(f.priorEPSDiluted?.value, 7.46)
        XCTAssertEqual(f.epsGrowth!, 0.2038, accuracy: 0.0001)

        XCTAssertEqual(f.grossMargin!, 0.4879, accuracy: 0.0001)
        XCTAssertEqual(f.netMargin!, 0.2760, accuracy: 0.0001)
        XCTAssertNil(f.operatingMargin, "not tagged here")

        XCTAssertEqual(f.assets?.value, 404_548_000_000)
        XCTAssertEqual(f.assets?.form, "10-K", "an 8-K repeating it is not a report form")
        XCTAssertEqual(f.sharesOutstanding?.value, 14_532_182_000)
        XCTAssertNil(f.sharesOutstanding?.currency)
    }

    func testSharesOfEveryClassAreSummed() throws {
        let json = """
        { "cik": 1652044, "entityName": "Alphabet Inc.", "facts": { "dei": { "EntityCommonStockSharesOutstanding": {
          "label": "", "units": { "shares": [
            {"end":"2026-10-20","val":5800000000,"form":"10-Q","filed":"2026-10-29"},
            {"end":"2026-10-20","val":860000000,"form":"10-Q","filed":"2026-10-29"},
            {"end":"2026-10-20","val":5400000000,"form":"10-Q","filed":"2026-10-29"},
            {"end":"2026-07-20","val":99,"form":"10-Q","filed":"2026-07-29"} ] } } } } }
        """
        let f = Fundamentals(CompanyFacts(raw: try JSONDecoder().decode(RawFacts.self, from: Data(json.utf8))))
        XCTAssertEqual(f.sharesOutstanding?.value, 12_060_000_000)
    }

    func testWithNoCoverPageCountTheBalanceSheetsStandsIn() throws {
        // Alphabet's real shape: classes as dimensions, so dei has no count.
        let json = """
        { "cik": 1652044, "entityName": "Alphabet Inc.", "facts": {
          "dei": { "EntityPublicFloat": { "label": "", "units": { "USD": [
            {"end":"2026-06-30","val":2.0e12,"form":"10-K","filed":"2026-02-04"} ] } } },
          "us-gaap": { "CommonStockSharesOutstanding": { "label": "", "units": { "shares": [
            {"end":"2026-06-30","val":12230000000,"form":"10-Q","filed":"2026-07-23"},
            {"end":"2026-09-30","val":12294000000,"form":"10-Q","filed":"2026-10-29"} ] } } } } }
        """
        let f = Fundamentals(CompanyFacts(raw: try JSONDecoder().decode(RawFacts.self, from: Data(json.utf8))))
        XCTAssertEqual(f.sharesOutstanding?.value, 12_294_000_000)
        XCTAssertEqual(f.sharesOutstanding?.concept, "us-gaap:CommonStockSharesOutstanding")
    }

    func testIFRSFilersReadInTheirOwnCurrency() throws {
        let f = Fundamentals(CompanyFacts(raw: try JSONDecoder().decode(RawFacts.self, from: Data(sapFacts.utf8))))
        XCTAssertEqual(f.revenue?.value, 36_800_000_000)
        XCTAssertEqual(f.revenue?.currency, "EUR")
        XCTAssertEqual(f.revenue?.concept, "ifrs-full:Revenue")
        XCTAssertEqual(f.priorRevenue?.value, 34_176_000_000)
        XCTAssertEqual(f.epsDiluted?.value, 6.1)
        XCTAssertEqual(f.epsDiluted?.unit, "EUR/shares")
    }

    func testANewListingHasNoFinancialsAndSaysSo() throws {
        let facts = CompanyFacts(raw: try JSONDecoder().decode(RawFacts.self, from: Data(anthropicFacts.utf8)))
        XCTAssertEqual(facts.name, "Anthropic, PBC")
        XCTAssertEqual(facts.cik, 2130357, "sent as a STRING for this filer, a number for Apple")
        XCTAssertFalse(facts.hasFinancials)
        let f = Fundamentals(facts)
        XCTAssertNil(f.revenue)
        XCTAssertNil(f.sharesOutstanding)
    }

    func testMarginsNeedTheSamePeriodAndUnit() {
        let a = Fundamentals.Figure(value: 50, unit: "USD", end: day("2026-09-26"), form: "10-K", concept: "x")
        let b = Fundamentals.Figure(value: 200, unit: "USD", end: day("2026-09-26"), form: "10-K", concept: "y")
        let other = Fundamentals.Figure(value: 200, unit: "USD", end: day("2025-09-26"), form: "10-K", concept: "y")
        let euro = Fundamentals.Figure(value: 200, unit: "EUR", end: day("2026-09-26"), form: "10-K", concept: "y")
        XCTAssertEqual(Fundamentals.ratio(a, b), 0.25)
        XCTAssertNil(Fundamentals.ratio(a, other))
        XCTAssertNil(Fundamentals.ratio(a, euro))
        XCTAssertNil(Fundamentals.growth(a, euro))
    }

    // MARK: Filings

    func testFilingsZipTheParallelArraysNewestFirst() async throws {
        let (client, recorder) = try edgar(["submissions/CIK0002130357.json": (200, """
        { "cik": "2130357", "name": "Anthropic, PBC", "tickers": ["ANT"], "exchanges": ["Nasdaq"],
          "sicDescription": "Services-Prepackaged Software", "fiscalYearEnd": "1231",
          "filings": { "recent": {
            "accessionNumber": ["0001628280-26-075973", "0002158002-26-000003"],
            "filingDate": ["2026-11-25", "2026-12-01"],
            "reportDate": ["2026-11-19", ""],
            "form": ["8-K", "4"],
            "items": ["1.01,3.02,5.03", ""],
            "primaryDocument": ["ant-20261119.htm", "xslF345X06/form4.xml"],
            "primaryDocDescription": ["8-K", ""] }, "files": [] } }
        """)])
        let s = try await client.submissions(cik: 2130357)
        XCTAssertEqual(recorder.requests.first?.url?.absoluteString, "https://data.sec.gov/submissions/CIK0002130357.json")
        XCTAssertEqual(s.name, "Anthropic, PBC")
        XCTAssertEqual(s.industry, "Services-Prepackaged Software")
        XCTAssertEqual(s.filings.map(\.form), ["4", "8-K"], "newest first")
        let eightK = s.filings[1]
        XCTAssertEqual(eightK.items, ["1.01", "3.02", "5.03"])
        XCTAssertEqual(eightK.reportDate, day("2026-11-19"))
        XCTAssertEqual(eightK.url?.absoluteString,
                       "https://www.sec.gov/Archives/edgar/data/2130357/000162828026075973/ant-20261119.htm")
        XCTAssertEqual(s.filings[0].items, [])
        XCTAssertNil(s.filings[0].reportDate)
    }

    // MARK: Errors

    func testStatusesMapToErrors() async throws {
        for (status, expected) in [(403, EDGARError.forbidden), (429, .rateLimited(retryAfter: nil)), (500, .http(500))] {
            let (client, _) = try edgar(["submissions": (status, "")])
            do { _ = try await client.submissions(cik: 1); XCTFail() } catch let error as EDGARError {
                XCTAssertEqual(error, expected)
            }
        }
        let (client, _) = try edgar([:])
        do { _ = try await client.facts(cik: 1); XCTFail() } catch let error as EDGARError {
            XCTAssertEqual(error, .notFound("XBRL facts for CIK 1"))
        }
    }
}
