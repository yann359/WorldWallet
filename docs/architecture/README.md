# Architecture · 技术架构

- `App/` opens SwiftData and installs the observable ledger model in the SwiftUI environment. Shell navigation hosts Wallet, Exchange, Transactions and Settings.
- `Core/` contains the Foundation-only currency catalog, Decimal amount rules, balance postings and search. `Package.swift` exposes it for portable unit tests.
- `Models/` and `Persistence/` define the local schema and migration plan. Balances derive from opening amounts and posted entries. A transfer affects two balances in one record and is excluded from income and expense totals.
- `ViewModels/` handles explicit SwiftData saves and rollback, in-memory indexes, portfolios and quote caching. The model holds the container for the ledger session.
- `Features/`, `Components/` and `DesignSystem/` provide SwiftUI screens, Swift Charts, localized resources and state-driven motion.
- `Services/` isolates the reference-rate provider. Cross-currency portfolio valuation requires usable quotes for all nonzero balances. Original wallet balances remain available without quotes.

Xcode's shared WorldWallet scheme runs the core, SwiftData and UI tests. The showcase tests use a Debug simulator and an in-memory fixture guarded by two launch arguments. The Release device build excludes the fixture.

## v0.2.0 · Local scheduling and settlement

V2 adds plan, occurrence, classification, tariff, receipt and calculator entities. The V1 model classes remain unchanged. The lightweight migration adds the new tables in the same store. An isolated on-disk V1 fixture exercises opening the upgraded store and replaying old balances. An unreadable store retains its file. Before a production downgrade, restore a compatible backup on an isolated device. A V1 binary cannot read the V2 schema.

A single main-actor model coordinates foreground and background access. Each due instant has a unique plan-and-time key. The cursor, transfer, external fee and occurrence commit in a single save. Failures requiring a user decision retain their original terms. Fee receipts store the gross amount, conversion, fee currency, treatment and applicable rule. Source-paid fees use the original transfer representation, external fees use a linked expense. Only the fee enters expense totals. [Schedule and tariff conventions](../planned-entries.md)

## Native quick entry

The app target owns both intents. Its AppEntity queries resolve stable wallet UUIDs and typed category choices through the same main-actor model as SwiftUI and recurring background work. User prompts suspend before any posting is staged. The final synchronous step revalidates references, checks cancellation and the request UUID, then calls the existing entry or transfer service. Reopening the app uses the existing projection in-process or reconstructs it from SwiftData on cold start. V0.3.0 adds no persistent model or entitlement. [Workflow and device checks](../shortcuts.md)
