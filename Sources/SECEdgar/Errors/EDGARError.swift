//
//  EDGARError.swift
//  SECEdgar
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// What can go wrong reading EDGAR.
public enum EDGARError: Error, LocalizedError, Sendable, Equatable {
    /// No contact was given. The SEC requires one in every request's
    /// User-Agent, and this library ships none: the caller supplies their own.
    case missingContact
    /// HTTP 403: the SEC refused the request — what it does to a missing or
    /// generic User-Agent, and to clients over its 10-requests-a-second limit.
    case forbidden
    /// HTTP 429, with the server's `Retry-After` in seconds when it sent one.
    case rateLimited(retryAfter: Int?)
    /// Any other status but 200 and 404.
    case http(Int)
    /// The body was not the shape this library reads.
    case malformed(String)
    /// No company or document by that name.
    case notFound(String)

    public var errorDescription: String? {
        switch self {
        case .missingContact:
            return "the SEC requires a contact (an email address) in every request; none was given"
        case .forbidden:
            return "the SEC refused the request (HTTP 403) — it blocks requests without a real contact, and clients over 10 requests a second"
        case .rateLimited(let after):
            return "the SEC is rate-limiting" + (after.map { " (retry after \($0)s)" } ?? "")
        case .http(let code): return "the SEC answered HTTP \(code)"
        case .malformed(let what): return "unexpected response shape: \(what)"
        case .notFound(let what): return "no such \(what)"
        }
    }
}
