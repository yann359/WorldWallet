# Privacy · 隐私

Wallet names, balances, ledger records, categories and ledger settings stay in the app's local SwiftData store. World Wallet requires no login, analytics SDK, bank connection or cloud sync. Hiding amounts masks values in browsing views and covers the background app preview while enabled. Editing a saved item shows its amount. A confirmed clear deletes the local wallets, entries, categories, exchange cache and preferences.

When exchange or multi-currency features need rates, including on foreground use and in Shortcuts, the app can refresh automatically or on request. HTTPS downloads contain public USD-based tables from api.frankfurter.dev (UTC date window), and when coverage is incomplete, cdn.jsdelivr.net or latest.currency-api.pages.dev. Requests include no wallet names, selected codes, amounts, ledger records or app user identifiers. Services receive ordinary network metadata. Rates are cached on device. [Sources and caching](docs/exchange.md)

钱包、余额、账单、分类及账本设置保存在本机 SwiftData 数据库中。应用无需登录，当前没有分析 SDK、银行账户连接或云同步。隐藏金额会遮挡浏览页面和应用后台预览，主动编辑时可查看原金额。确认清除后，程序删除本地账本、分类、汇率缓存和偏好。

汇率页、多币种钱包和快捷指令可按需自动刷新，也可手动刷新。应用通过 HTTPS 从 api.frankfurter.dev 获取美元基准的公开报价（含 UTC 日期范围），覆盖不足时通过 cdn.jsdelivr.net 或 latest.currency-api.pages.dev 获取备用表。请求不含钱包名、所选币种、金额、账单或应用用户标识。服务端会接收常规网络连接元数据，汇率缓存在本机。

Recurring schedules, pending and completed contributions, fee statements and the latest 50 calculations are stored in the same local database. Clear local data removes them along with the ledger. Copy result writes to the system clipboard only after a tap. Background refresh performs local bookkeeping. It sends no order to a financial institution.

定投设置、执行记录、手续费规则与近 50 条计算历史都保存在本机数据库，并随清除本地数据一起删除。仅在主动点击复制时写入系统剪贴板。后台检查只做本地记账。

The dashboard reads the local ledger and saves origin and historical conversion metadata with each new transaction. File generation is local. Exported reports show amounts and notes even when amounts are masked on screen. A protected temporary file is removed when the sharing sheet closes. Copies saved to Files or another service are controlled by that destination.

看板使用同一账本，新交易的来源和可用折算依据随交易保存。导出完全在本地完成，文件包含真实金额与备注。分享面板关闭时移除受保护的临时文件。保存至「文件」或主动分享的副本由目标位置管理。

Local backups use iOS file protection. Clearing the active ledger preserves backup copies and previous databases. External exports are encrypted on device. Passwords are not saved. Only the user chooses a destination. The app stores local backup settings and export timestamps.

本地备份使用 iOS 文件保护。清除当前账本不会删除历史备份或已切换前的数据库。外部备份由本机加密，不保存密码。保存或分享位置由用户自行选择，备份偏好及导出时间保存在本机。

GitHub screenshots and demos use isolated test ledgers and invented sample rates. For privacy or security reports, see [SECURITY.md](SECURITY.md).

Quick entry resolves wallet and category choices for the system Shortcuts interface on demand. Both actions require local device authentication. The result only confirms the save. The preferred expense wallet identifier lives in local UserDefaults and is cleared with the ledger. World Wallet sends no network request to record a shortcut transaction. A personal shortcut can contain the parameter values its owner chooses to save or share.

快捷记账按需向系统快捷指令提供钱包和分类选项，保存需要设备本地认证。成功提示只显示保存结果。默认支出钱包的标识保存在本机偏好中，清除账本时一并清除。快捷记账自身不发送网络请求。分享个人快捷指令前，请检查是否预填了钱包、金额或备注。

Startup diagnostics use local stage and error codes only. The app does not log ledger contents, file paths, or raw system errors in these diagnostics. A local preference records whether a store has been detected, to help prevent unintended creation of an empty ledger.

启动诊断仅在本机记录失败阶段和错误码，不写入账本内容、文件路径或原始错误信息。应用在本地偏好中记录是否检测到数据库，降低误建空账本的风险。
