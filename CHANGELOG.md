# Changelog

## v0.7.0

- 设置 → 数据管理 → 备份与恢复。首次成功读取非空账本后自动备份。默认每日检查，保留 30 份。清除数据、恢复和旧数据库迁移前另存安全副本。
- 导出加密的 .worldwallet 文件，另存到「文件」中应用之外的位置。密码至少 12 个字符，无法重置。卸载应用可能一并删除内部备份。
- 无法启动时选择「从备份恢复」。预览交易与各钱包余额，确认后在新的私有数据库中重建、核对并切换。原库保留，不合并后续交易。恢复后到期定投可能自动补记。
- Settings → Backup & Restore adds verified daily local copies, password-encrypted export and emergency recovery. Local copies can disappear on uninstall. Save an encrypted file elsewhere and keep the password separately.
- Restore switches to a verified private ledger. It preserves the old database and does not merge later entries. Scheduled investments can resume. Check signing identity and app groups before an in-place update.

## v0.6.2

- 修复启动异常一律提示空间不足的问题。区分设备锁定、文件访问、空间、版本和账务校验错误，只对明确的临时锁冲突做有限重试。
- 系统自动选择了意外存储位置时，停止打开该位置的数据库。需要继续记账的用户可手动确认启用独立私有账本。新账本从零开始，不会导入旧记录或定投。需要旧数据时请保留原安装，先核对签名及应用组。
- 核心账务校验通过、但费率或汇率缓存加载失败时，可在符合条件时只读查看已入账记录。沿用现有 V1 → V2 → V3 迁移计划。
- Startup now distinguishes locked devices, storage, access and validation failures. Only transient database lock conflicts receive bounded retries.
- When the system selects an unexpected storage location, World Wallet stops before opening it. You can explicitly start an empty private ledger. It does not import previous transactions or plans. Keep the original installation and check signing and app groups if you need your old records.
- Eligible fee-rule or exchange-rate cache failures allow read-only review after core ledger checks. The existing V1 → V2 → V3 migration plan remains unchanged.

## v0.6.1

- 修复快捷记账和直接记支出可能误拒 18.99 等合法金额的问题。保留系统数字键盘、原动作和参数，分别按交易、到账和手续费钱包校验精度。空白的可选费率不会触发手续费流程。
- Quick entry and Quick expense handle decimal conversion artifacts without rounding genuine extra digits. The numeric prompts and action parameters are unchanged. Amounts, arrivals and fees use their respective wallet currencies.
- 升级前请备份账本并沿用原签名与包名。重试付款前先核对账单，自动化重试同一笔付款请沿用请求标识。

## v0.6.0

- 从底部「账单」直接进入明细。总览、明细和表格共享日期、搜索和筛选。计算器与新增按钮仍在顶部两侧，导出位于日期工具栏。
- 明细优先显示有效备注，结合实际分类图标、钱包、原币金额、时间和录入来源。按日期浏览时，收支按原币分列。内部转账仅显示资金去向，手续费仍按支出计入。
- Transactions now opens directly to the grouped list. Switch to Overview or Table without losing your selection. Search, filter and export from the same tab.
- See notes, category symbols, accounts, original amounts, time and entry source at a glance. Daily totals keep currencies separate. Transfers count only their applicable fees as expenses.
- Existing records and historical rates are unchanged. Keep a restorable backup and the same signing identity when upgrading.

## v0.5.0

- 155 个法币代码支持双向换算，包括新台币、澳门元、港币、土耳其里拉、埃及镑与越南盾。输入金额、切换币种或交换方向时，直接用本地报价计算。
- Frankfurter V2 与备用 Exchange API 按日期保存报价。每次交叉换算只使用同一来源、同一天的数据。无新报价或请求失败时会保留缓存，刷新提示按当前货币对判断。
- 总资产、转账、记账和快捷指令共用参考价。已保存的交易原币金额与实际汇率保持不变。升级时请保留原签名身份和可恢复的备份。
- Convert between 155 fiat codes using on-device Decimal calculations. See the source and quote date for each pair. Automatic refresh uses Frankfurter v2 with Exchange API fallback, without an API key.
- Wallet valuation, transfers and Shortcuts share dated reference rates. Previously booked amounts and confirmed rates stay intact. Daily reference rates can differ from the rate on your statement.

## v0.4.1

- 新增和编辑钱包时，初始余额使用与「记一笔」相同的小数键盘。输入时可点 ± 切换正负号。
- 快捷记账和直接记支出改用系统数值输入，涵盖金额、实际到账和实际手续费。实际键盘布局由 iOS 决定。升级后请核对曾经预填的金额或文本变量。
- Wallet balances now use the decimal keypad with a separate sign control. Shortcuts request numeric amounts. Check any saved fixed values or text variables after updating. Keep your existing signing identity and back up before upgrading.

## v0.4.0

- Open Settings → Financial dashboard for linked trends, category rankings, wallet flows and period summaries. Browse the full statement in a grouped list or a table with a pinned header.
- Export all or filtered entries locally to CSV, XLSX or a paginated PDF. Exports include unmasked amounts and notes.
- 新增独立财务看板，支持组合筛选、分类与时间段下钻、跨钱包转账及手续费核对。缺少历史汇率时明确提示部分合计。旧账单保留原始数据和标识。
- Back up before upgrading. Keep the same signing identity. [使用及升级说明 / Reporting and migration](https://github.com/yann359/WorldWallet/blob/v0.4.0/docs/dashboard.md)

## v0.3.0

- Record expenses, income and transfers from Shortcuts and Siri using the same local ledger as the app. Choose live wallets and categories, including new categories, with recent choices first.
- Set a preferred expense wallet and bind a saved shortcut to the Action Button, Back Tap or Control Center. Cross-currency transfers use actual proceeds and existing fee rules.
- 支持系统快捷记账和直接记支出。App「设置 → 快捷记账」提供两条 iCloud 导入链接及内置入口。侧载重签后的兼容范围见指南。实际侧载设备验证状态见项目记录。

## [v0.2.0] — 2026-11-30

- Added opt-in recurring contributions, source and destination postings, verified exchange calendars, pending recovery and statement fee reconciliation.
- Added reusable, user-sourced fee rules and currency-aware breakdowns across transfer operations. Existing ledgers keep their entries and wallet identifiers.
- Added a native calculator in Transactions, with Decimal precedence, history, haptics and amount handoff.
- 新增本地定投记账、手续费明细与账单计算器。定投只记录投入金额，手续费用实际账单核对。历史数据通过增量 SwiftData 迁移保留。
- [Usage and limitations / 使用指南](docs/planned-entries.md)

[Release v0.2.0](https://github.com/yann359/WorldWallet/releases/tag/v0.2.0) · [IPA](https://github.com/yann359/WorldWallet/releases/download/v0.2.0/WorldWallet-v0.2.0.ipa) · [SHA-256](https://github.com/yann359/WorldWallet/releases/download/v0.2.0/WorldWallet-v0.2.0.ipa.sha256)

## Repository maintenance since v0.1.0

- Added bilingual documentation, MIT licensing for original source, and project issue and security channels.
- Documented signed installation and verified the original public IPA and SHA-256.
- Added native simulator media automation, brand artwork and release candidate verification.

## [v0.1.0] — 2026-11-29

- Introduced the SwiftUI iPhone wallet, multi-currency valuations, expense and income tracking, transfers and breakdowns.
- Added currency conversion with cached daily quotes, English and Simplified Chinese, light and dark appearances, and amount privacy.
- Verified 11 tests on an iPhone simulator and published an unsigned iPhone IPA with SHA-256.

[Release v0.1.0](https://github.com/yann359/WorldWallet/releases/tag/v0.1.0) · [IPA](https://github.com/yann359/WorldWallet/releases/download/v0.1.0/WorldWallet-v0.1.0.ipa) · [SHA-256](https://github.com/yann359/WorldWallet/releases/download/v0.1.0/WorldWallet-v0.1.0.ipa.sha256)
