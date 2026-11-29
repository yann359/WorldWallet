# Architecture · 技术架构

- `App/` opens SwiftData and installs the observable ledger model in the SwiftUI environment. Shell navigation hosts Wallet, Exchange, Transactions and Settings.
- `Core/` contains the Foundation-only currency catalog, Decimal amount rules, balance postings and search. `Package.swift` exposes it for portable unit tests.
- `Models/` and `Persistence/` define the local schema and migration plan. Balances derive from opening amounts and posted entries. A transfer affects two balances in one record and is excluded from income and expense totals.
- `ViewModels/` handles explicit SwiftData saves and rollback, in-memory indexes, portfolios and quote caching. The model holds the container for the ledger session.
- `Features/`, `Components/` and `DesignSystem/` provide SwiftUI screens, Swift Charts, localized resources and state-driven motion.
- `Services/` isolates the reference-rate provider. Cross-currency portfolio valuation requires usable quotes for all nonzero balances. Original wallet balances remain available without quotes.

Xcode's shared WorldWallet scheme runs the core, SwiftData and UI tests. The showcase tests use a Debug simulator and an in-memory fixture guarded by two launch arguments. The Release device build excludes the fixture.
