# 法币换算 · Fiat conversion

在「汇率」任一栏输入金额，另一栏按目标币种的小数位显示。交换方向保留当前输入数值。报价供估算，转账按实际到账登记。货币目录含 155 个法币代码，排除加密货币、贵金属和投资单位。VED 和 VES 保留原账本代码。

- [Frankfurter V2](https://frankfurter.dev/) 提供以美元为基准的公开综合报价。请求最近八个 UTC 日期，按实际返回日期分组。主源的同日覆盖不足时检查 [Exchange API](https://github.com/fawazahmed0/exchange-api) 的每日美元表。[ISO 4217 修订 170](https://www.six-group.com/dam/download/financial-information/data-center/iso-currrency/amendments/dl_currency_iso_amendment_170.pdf) 指明 2021-10-01 起 VES 继续表示新面额的玻利瓦尔，VED 是同一面额的内部代码。主源未单列 VED 时使用实际发布的同日 VES 报价，二者都没有时不补值。
- [叙利亚镑于 2026 年更换面额](https://sana.sy/en/syria/2286703/)。复核发现备用源 SYP 仍接近旧面额，KPW 也与主源存在数倍差异。这两项只用主源或有效缓存。主源不可用且无历史缓存时暂时无法换算这两种货币。
- 每个货币对选择能同时覆盖两端的最新表，同日优先使用主源。美元直兑取原始报价或倒数。交叉换算使用十进制计算，金额乘目标币报价后除以原币报价，只在输出时舍入。组合资产可包含多组报价，首页列出用到的来源和日期。
- 进入汇率页或使用跨币种钱包时先读缓存，通常六小时内复用。缺价时可提前重试，连续自动重试间隔至少一分钟。快捷指令缺少必要参考价时共用该逻辑。手动刷新可立即检查。节假日可能没有新报价。
- 无网时保留最近有效的同源同日快照。距报价日 UTC 零点满八天的缓存只作为历史参考，不参与当前总资产估值。无法估值时显示缺失币种。账单沿用保存的金额、实际汇率和历史折算依据。首次使用且没有任何有效报价时需联网。
- 复核覆盖可在仓库根目录运行 `python Scripts/check_exchange.py`，只访问公开汇率表。报价为每日参考价，供应商可能修订数据或暂停部分币种。

## English

Type in either field. The other field updates from saved Decimal quotes using the destination currency’s precision. Swap keeps the number you entered. Each pair uses the newest available single-source, single-day table, preferring Frankfurter on the same day. Exchange API fills gaps except for SYP and KPW, whose fallback rates failed consistency checks. The two bolívar codes share the current VES quote when Frankfurter omits VED, following ISO 4217 amendment 170. The app requests public USD tables without sending the selected pair. It can reuse saved quotes for six hours and retry sooner for missing pairs. Offline conversion shows the last available date. Quotes eight days old or older are excluded from current asset totals. Confirm transfers using the amounts on your statement.
