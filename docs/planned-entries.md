# Recurring entries, transaction fees and calculator

## Record a contribution

Create an investment or crypto wallet, save it, then open **Wallet details → Edit → Recurring investment**. Ordinary wallets stay ordinary. Change **Investment eligibility** and save the wallet to correct its classification. The funding suggestion is a single existing wallet named Alipay or Binance, as applicable. Check the source, contribution currency, amount, frequency, local time, time zone and fee before enabling the plan. A past start date includes unpaid scheduled days back to that date. Pausing suspends future scheduling. Resuming continues from the next eligible time. Pending records keep their original inputs.

Internal transfers debit the source and credit the investment wallet. The latter records contributions in its ledger currency. Fees count as expenses in the payer’s currency. Missing funds, wallets, exchange rates or fees leave an identifiable pending occurrence. The history menu retries its saved terms or asks for confirmation to apply the settings shown to that one occurrence. A dated statement rate can resolve a historical currency pair missing from the cache. Open a posted plan entry to reconcile the estimated fee against the actual statement.

## Dates and schedules

Daily, weekly, monthly and every-N-days schedules use the selected time zone. A month lacking the anchor day uses its last day. The next month returns to the original day. A spring clock gap advances to the next valid local time. A repeated autumn time runs once. Trading-day schedules use the exchange time zone and count shortened sessions as trading days. The bundled NYSE table covers 2026–2028. Shanghai covers 2026. An unpublished year holds the trading cursor until the calendar is supplied or the user explicitly revises the schedule. These are exchange-level calendars. A fund with a different dealing calendar needs its own applicable schedule. [NYSE trading calendar](https://www.nyse.com/markets/hours-calendars) · [上海证券交易所休市安排](https://www.sse.com.cn/disclosure/dealinstruc/closed/)

The app checks on launch, in the foreground and during background refresh opportunities. iOS chooses whether and when to grant background time. An occurrence and its ledger effects share a single store save, including the schedule cursor. [Apple background task scheduling](https://developer.apple.com/documentation/backgroundtasks/bgtaskrequest/earliestbegindate)

## Read a fee breakdown

In **Settings → Fee rules**, enter the platform, operation, fee currency, applicability, statement or tariff source, and date. Pick Alipay, Binance, Wise, Bybit or type another name. No provider rate is bundled. The calculation starts with a fixed charge plus a percentage of principal expressed in the fee currency. Each reached threshold replaces the percentage on the whole amount. Minimum and maximum apply before the selected currency rounding. Confirm that the method matches the provider’s statement. Use an actual fee for other tariff structures. Enter an explicit zero for a confirmed fee waiver. Exclude management fees reflected in the reported net asset value.

Assign a tariff to a wallet to make it the default for that operation and fee currency. If two defaults match, select the applicable tariff explicitly. Income and expense entries offer an optional fee for a single-wallet deposit, withdrawal or other event. Use a transfer when both sides belong to your own wallets.

In a transfer, select the applicable operation and rule. The actual fee field overrides the estimate. An included fee reduces the transferred principal. An added fee debits the fee wallet separately. An external payer uses its own currency. The breakdown distinguishes gross principal, received amount, source debit and fee, plus the applied exchange rate and, when available, the reference-rate difference. Principal never enters income or expense totals. Confirming an entry stores a snapshot.

## Use the calculator

Open **Transactions → Calculator**, enter an expression and tap **=**. Multiplication and division take precedence. **%** divides the current operand by 100. Swipe down to dismiss, copy the result, or use a positive result to prefill an income, expense or transfer. The entry editor still requires you to save the record. The latest 50 completed calculations stay on this device.

## 中文使用说明

- **设置定投**　保存投资或加密资产钱包，再打开「钱包详情 → 编辑 → 定投设置」。识别有误时，在编辑页修改「定投资格」并保存。金额、来源、执行时间和费用由你确认。选择过去的开始日期会补记到期的期次，暂停期间不产生新期次。
- **处理待办**　资金、来源、汇率或手续费缺失时，定投记录会说明原因。可按原条件重试，或明确选用当前设置修复这一期。历史汇率可按成交单手动填写。入账后可在详情核对实际手续费。
- **交易日**　上交所日历覆盖 2026 年，纽交所覆盖 2026–2028 年。市场时区、休市日和夏令时参与计算；超出覆盖范围会等待。某些跨境基金有自己的开放日，请选用适用周期。iOS 决定后台执行机会，再次打开应用会继续补记。
- **设置手续费**　在「设置 → 手续费规则」中录入平台、业务、币种、来源、日期和适用条件。阶梯使用达到门槛后的整笔费率。最低、最高费用在币种舍入前生效。确认免手续费才填写 0；已体现在净值中的管理费无需再次记支出。
- **单钱包手续费**　收入或支出表单可开启「单独记录手续费」。在规则内选择默认钱包，相同业务和手续费币种会自动选中唯一匹配规则。多个匹配项需要手动选择。
- **计算器**　在「账单」左上角打开。百分比将当前数字除以 100。计算结果可复制，也可填入收入、支出或转账草稿，最后由你确认保存。最近 50 条计算记录保存在本机。
