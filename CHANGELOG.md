# Changelog

## [1.0.2] - 2026-12-31

### Security

- Security fixes. Please update to 1.0.2.

## [1.0.1] - 2026-12-30

### Changed

- The README's first bulk example saves the results and stops with an error when the job did not complete. Only the
  version number changes in the code.

## [1.0.0] - 2026-12-30

### Added

- The first release of the Objective-C SDK: validate, credits, usage, status, bulk create, get, start, cancel,
  results (whole, range and stream), wait and download, webhook verification and signing, and the vocabulary as
  string constants.
- Synchronous calls that return nil or NO with an `NSError`, an `EVACancellationToken` for every call, and a
  per-call `requestTimeout`.
- One error family, `EVAError` in `EVAErrorDomain`, with kind, status, code, message, request id and Retry-After;
  argument mistakes come back as `EVAArgumentErrorDomain` errors before any request.
- The built-in `EVAURLSessionTransport` (ephemeral, no redirects, a fresh session for every non-GET request) and the
  `EVATransport` protocol for your own HTTP layer, bounded by the client too.
- Retries of our 429 and 503 answers for every method and of GET requests without an answer, with Retry-After in
  seconds or as an HTTP date.
- Bulk create sends an `Idempotency-Key`, the same on every attempt of one call, so a list sent again after a lost
  answer makes one job and is charged once. It is retried after a network failure or a timeout, and after a `409` with
  `Retry-After` (the first upload is still being stored). `idempotencyKey` of `EVABulkCreateOptions` sets your own key,
  for a program that may run twice.
- Idle timeouts for transfers, with a drain allowance for uploads of up to 4 MiB at 128 KiB/s while the send buffer
  empties.
