# Transactions · 账单

Open **Transactions** in the bottom bar. List shows all dates, newest first. Each day has separate totals by original currency. Switch to Overview for comparisons and cash flow by currency, or Table for columns and sorting. Search, dates and filters apply across all three views. Tap a trend interval or category to inspect its entries. Return to Overview to restore the previous selection. Tap an entry to open its details. Linked fees and recurring entries keep their existing restrictions.

底部「账单」默认打开全部日期的明细。先看用途与原币金额，再看分类、钱包、时间和录入来源。没有有效备注时显示已有分类、转账或未分类。转账显示转出和转入钱包，本金不计入当日收支，手续费只记一次。左上角可打开计算器，右上角可新增账单。

点日历选择日期，按类型快速筛选，或组合钱包、币种、来源、分类与金额条件。按时间排序时明细按天分组，按金额排序时展示全局顺序。表格可横向滚动，日期和金额表头支持排序。选择「全部日期」后在总览的「总结」中查看历史月份或年度。点击趋势区间或分类可查看对应明细，返回总览恢复之前的筛选。

## Accounting · 统计口径

- Presets run from the local calendar boundary through today. Compare the same number of calendar days at the start of the preceding period, capped at its end. A custom range includes both dates and compares the immediately preceding equal number of dates. All dates spans the first to last matching day. Zero baselines and incomplete comparisons have no percentage. Negative baselines use the absolute prior value.
- 日均支出包含周期内的无交易日。净收支是收入减支出，排除期初余额、资产重估和内部转账。定投按内部转账记录。平台钱包沿用账本支持的计价币种。当前项目没有独立还款、退款或代币行情服务，按账本实际记账类型归类。
- Each transfer counts once. The transferred amount is net principal. Both wallets register activity, with wallet share based on participations. A source fee adds one expense component. Filtering expenses or fees exposes this component and opens its original transfer. Separately posted charges remain separate expense entries linked by identifier. The fee total is a subset of expenses.
- 金额筛选和排序使用设置里的基准币种。若转入币种是基准币，使用实际到账金额。其他折算优先使用同笔交易保存的换算依据。找不到有效汇率时保留原币账单、标示部分合计，按金额范围筛选时排除无法折算的记录。更新公开报价不会重估历史账单。切换基准币种可能降低可折算覆盖率。
- All three views read the same ledger. New postings store origin and, when available, a reference rate valid on the booking date. Earlier entries without verifiable provenance remain unclassified. Linked fees inherit their parent’s origin. Charts show periods with activity. Use Earlier and Later to browse long series.

## Export · 导出

Use the share button for a filtered or full export. Choose Save to Files to retain a local copy. The PDF is a compact paginated report. Use CSV or XLSX for full notes and original precision. Spreadsheet text is stored as text. CSV prefixes formula-like values with an apostrophe. The exported files contain unmasked amounts and notes.

导出使用当前筛选结果或完整账本，包含真实金额与备注。PDF 为分页摘要，长文本会截断。核对完整文字请用 CSV 或 XLSX。表格中的关联 ID 连接独立扣费与主交易。导出后自行保存或分享的副本不随清空账本删除。

## Migration · 数据升级

v0.6.0 keeps the existing V3 schema. V3 adds only an entry metadata table to the same SwiftData store. V1 and V2 definitions remain intact. App Intents, scheduled contributions and manual writes save metadata in the same transaction. Before upgrading, keep a restorable device backup and the original signing identity. If opening the store fails, preserve it and use Retry. For rollback restore the pre-upgrade backup with its matching build. Never open a migrated store with an older build or erase the app to resolve a migration error.

升级前请保留可恢复的设备备份及原签名身份。若打开失败，保留数据并重试。回退时需要使用升级前的备份与配套旧版本。CSV、Excel 和 PDF 无法直接还原完整数据库。
