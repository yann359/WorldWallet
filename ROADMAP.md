# Roadmap · 开发路线

## v0.7.0

Backups and isolated restores are available. Next, verify LCSign container continuity, low-storage recovery and Files providers on dedicated test devices.

已加入本地备份和隔离恢复。下一步使用专门测试设备验证 LCSign 续签、低储存空间和不同文件提供商。

## v0.6.2

The private ledger is opt-in. Next, verify continued access after re-signing and design encrypted local backups with restore tests on isolated copies.

独立账本需要明确启用。后续重点验证续签后的账本连续性，另行设计本机加密自动备份与隔离还原演练。

## v0.6.1

Verify the existing [Shortcuts](docs/shortcuts.md) on a signed iPhone, including a prompted CNY 18.99 expense and personal shortcuts saved before numeric inputs were introduced.

真机复核原快捷指令的 18.99 元弹窗支出、地区小数分隔符及旧版文本变量绑定。

## v0.6.0

[Transactions](docs/dashboard.md) brings daily entries, overview and table together. Device checks still include an in-place upgrade, long-list scrolling, larger accessibility sizes and dark mode.

账单已整合明细、总览和表格。后续在真机上复核覆盖升级、长列表滚动、辅助功能大字号和深色模式。

## v0.5.0

[Fiat conversion](docs/exchange.md) uses dated Frankfurter v2 and Exchange API snapshots. Recheck all currency pairs when the catalog or providers change. Next device checks cover offline relaunch, network recovery, VoiceOver and an in-place upgrade with a legacy EUR cache.

## v0.4.1

Check the decimal keypad with Chinese and regional keyboards on a signed iPhone. Verify the original shared shortcuts, custom shortcuts with preset values, and Action Button invocation after an in-place upgrade.

## v0.4.0

[Financial dashboard](docs/dashboard.md) adds linked analysis, a full statement and three local export formats. Next checks cover re-signed upgrades with synthetic records, high refresh rate scrolling, VoiceOver, sharing to Files and opening exported workbooks in Numbers.

## v0.3.0

Native quick entry adds two App Shortcuts to the local ledger. Next device checks cover the oldest supported iOS, iOS 27, re-signing with different bundle identifiers, lock-screen behavior and importing the shared workflow. [Device checklist](docs/shortcuts.md)

## Quality and distribution · 验收与分发

- Verify signed IPA installation, upgrade and local data retention on physical iPhones.
- Check iOS 17, small-screen layouts, VoiceOver, large type and Reduce Motion on a broader device matrix.
- Extend verified exchange holiday coverage before the last supported year. Review product-specific calendars separately.
- Test recurring background refresh timing and haptics on physical devices, including when refresh is disabled.
- Measure cold start, search and scrolling against larger synthetic ledgers.

## Exploration · 后续探索

Import and budgeting are candidates for future work. Cloud sync, widgets and additional automation require separate product, migration and privacy decisions. Milestones are set through GitHub Issues as their scope is agreed.
