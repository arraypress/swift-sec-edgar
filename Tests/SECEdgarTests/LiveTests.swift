//
//  LiveTests.swift
//  SECEdgarTests
//
//  Created by David Sherlock on 2026.
//
//  The SEC needs a real contact, and this package ships none:
//
//      EDGAR_LIVE=1 SEC_EDGAR_CONTACT=you@example.com swift test --filter LiveTests
//

import Foundation
import XCTest
@testable import SECEdgar

final class LiveTests: XCTestCase {

    private func client() throws -> EDGAR {
        let env = ProcessInfo.processInfo.environment
        try XCTSkipUnless(env["EDGAR_LIVE"] == "1", "set EDGAR_LIVE=1 and SEC_EDGAR_CONTACT to run")
        return try EDGAR(contact: env["SEC_EDGAR_CONTACT"] ?? "", application: "swift-sec-edgar-tests")
    }

    func testAppleHasAYearOfFiguresThatAddUp() async throws {
        let edgar = try client()
        let apple = try await edgar.company(ticker: "AAPL")
        XCTAssertEqual(apple.cik, 320193)
        let f = try await edgar.fundamentals(cik: apple.cik)
        let revenue = try XCTUnwrap(f.revenue?.value)
        let net = try XCTUnwrap(f.netIncome?.value)
        XCTAssertGreaterThan(revenue, 100e9)
        XCTAssertLessThan(net, revenue)
        XCTAssertNotNil(f.epsDiluted)
        XCTAssertNotNil(f.priorRevenue)
        XCTAssertGreaterThan(try XCTUnwrap(f.sharesOutstanding?.value), 1e9)
    }

    func testAlphabetsShareClassesSum() async throws {
        let edgar = try client()
        let f = try await edgar.fundamentals(cik: try await edgar.company(ticker: "GOOGL").cik)
        XCTAssertGreaterThan(try XCTUnwrap(f.sharesOutstanding?.value), 10e9, "A + B + C, not one class")
    }

    func testSAPIsIFRSInEuros() async throws {
        let edgar = try client()
        let f = try await edgar.fundamentals(cik: try await edgar.company(ticker: "SAP").cik)
        XCTAssertEqual(f.revenue?.currency, "EUR")
        XCTAssertEqual(f.revenue?.concept.hasPrefix("ifrs-full:"), true)
    }

    func testAnthropicIsListedWithFilingsEvenBeforeItsFirstReport() async throws {
        let edgar = try client()
        let ant = try await edgar.company(ticker: "ANT")
        XCTAssertEqual(ant.name, "Anthropic, PBC")
        let submissions = try await edgar.submissions(cik: ant.cik)
        XCTAssertFalse(submissions.filings.isEmpty)
        XCTAssertNotNil(submissions.filings.first?.url)
        let facts = try await edgar.facts(cik: ant.cik)
        XCTAssertEqual(facts.cik, ant.cik)
    }
}
