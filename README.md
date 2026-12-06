# swift-sec-edgar

SEC EDGAR from Swift: who a ticker is, what it filed, and the headline numbers in those filings.
Official, free, no API key — but the SEC requires **your** contact in every request, and this
package ships none.

```swift
import SECEdgar

let edgar = try EDGAR(contact: "you@example.com")       // yours; required by the SEC
let apple = try await edgar.company(ticker: "AAPL")       // CIK 320193
let f = try await edgar.fundamentals(cik: apple.cik)
f.revenue?.value          // 478834000000 (FY ending 2026-09-26)
f.revenueGrowth           // 0.1506
f.epsDiluted?.value       // 8.98
f.netMargin               // 0.276
f.sharesOutstanding       // 14532182000

let filings = try await edgar.submissions(cik: apple.cik).filings   // newest first, with URLs
```

## The contact

The SEC asks every automated client for a User-Agent naming the software and a contact email,
and at most 10 requests a second ([accessing EDGAR data](https://www.sec.gov/os/accessing-edgar-data)).
Without one it answers 403. A contact baked into a library would put every user's traffic under one
person's name, so `EDGAR(contact:)` takes the caller's own and throws `missingContact` when it holds
no `@`. Tools built on this should ask their user for it — the `market` CLI reads
`SEC_EDGAR_CONTACT` or `market auth login`.

## What you get

- `company(ticker:)` — the SEC's ticker list (~10,000 filers: US listings and foreign companies
  with US listings or ADRs — SAP, TSM; not `VOD.L`). `BRK.B` is read as the SEC's `BRK-B`.
- `submissions(cik:)` — profile (industry, fiscal year end, exchanges) and recent filings: form,
  dates, 8-K item numbers (`2.02` results, `5.02` an executive change), the document's URL.
- `facts(cik:)` — every tagged number, by taxonomy, concept and unit.
- `fundamentals(cik:)` / `Fundamentals(facts)` — the latest fiscal year's revenue, gross profit,
  operating income, net income, EPS, operating cash flow, dividends per share; the year before
  (growth); the latest balance sheet; shares outstanding. Each `Figure` keeps its unit, period end,
  form and concept, so nothing is a number without a source.

## Four traps, handled

1. **One figure, several concepts.** Apple tagged revenue `Revenues` until 2018 and
   `RevenueFromContractWithCustomerExcludingAssessedTax` since. Every candidate is read; the latest
   period wins.
2. **A 10-K repeats prior years under its own `fy`.** Periods are chosen by end date and length,
   never by `fy`.
3. **Quarters inside annual reports.** A 10-K tags its fourth quarter too; a year is 340–390 days
   from an annual form (10-K, 20-F, 40-F).
4. **US GAAP or IFRS.** SAP files a 20-F with `ifrs-full` concepts in EUR. Both are read; the unit
   says which currency. Margins and growth refuse to mix units or periods.

Shares outstanding come from the cover page, every class summed — but a company that tags its
classes as dimensions (Alphabet) has no cover-page count in company facts at all, so the balance
sheet's `CommonStockSharesOutstanding` stands in.

A new listing may have filed but tagged no statements yet: Anthropic (`ANT`, CIK 2130357) had only
filing-fee facts on 2026-12-06. `facts.hasFinancials` says so; its filings are still there.

## Tested

15 tests. Eleven offline on facts copied from data.sec.gov (Apple's repeated years and Q4, SAP's
IFRS, Alphabet's missing cover count, Anthropic's empty facts, filings zipped from parallel
arrays, status codes). Four live, given a contact:

```console
$ EDGAR_LIVE=1 SEC_EDGAR_CONTACT=you@example.com swift test --filter LiveTests
```

Passed 2026-12-06.

## Installation

```swift
.package(url: "https://github.com/arraypress/swift-sec-edgar.git", from: "0.1.0")
```

## Licence

MIT
