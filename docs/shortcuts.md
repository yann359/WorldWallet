# iPhone 快捷记账 · Quick entry

在 World Wallet 创建至少一个钱包。打开「设置 → 快捷记账」，点系统的快捷指令按钮，选择「快捷记账」或「直接记支出」。选择前者时，系统会询问交易类型。实际记账由 App 在后台完成。锁屏时系统可能要求解锁。

- **日常支出**：输入原币金额，选择钱包和支出分类。只有一个钱包时自动使用它。首次可输入分类名称。备注默认留空。
- **收入**：选择收入和收款钱包，只列收入分类。新分类随账单一同保存。
- **转账**：选择两个不同的钱包。跨币种时输入实际到账金额。没有适用费率时输入实际手续费，免费填 0。快捷指令编辑器可配置手续费承担钱包、费用是否从本金扣除、操作类型与费用换算汇率。
- **投资钱包**：手动入账可选择申购、赎回等费用操作。自动定投的计划、期次及补记继续由原有定投页面管理。
- **常用项**：默认支出钱包优先，其次按近期使用排列，再按 App 内钱包顺序排列。固定钱包和分类通过标识引用，改名后自动显示新名称。每次运行都可改选。需要每次输入备注时，在编辑器把「可选备注」设为「每次询问」。
- **连续付款**：分别运行指令，各产生一笔账。自动化要重试同一笔付款时，先生成一个 UUID 并持久保留，重试时把同一个值传入「请求标识」。新付款应使用新值。手动重新启动一次没有显式标识的指令属于一笔新的付款。

## v0.6.1 金额输入

系统先按地区设置把键盘输入解析为数值。以人民币支出 18.99 为例，保存结果为 18.99 元。若数值传递产生可验证的浮点尾差，App 会恢复原金额。18.991 元、带小数的日元、零本金和负数仍会被拒绝。交易金额、实际到账与手续费分别按交易钱包、转入钱包和手续费承担钱包的币种检查。没有额外费用的普通收支可以不填手续费相关字段。需要确认实际手续费时，免费请明确输入 0。

升级后保留已有动作、数字键盘与参数绑定。重试前先查看「账单」是否已有这笔记录。自动化重试使用同一请求标识，避免重复扣款。

## v0.4.1 起的数字键盘

「快捷记账」和「直接记支出」使用系统数值输入。金额、实际到账和实际手续费支持小数，保存时仍按对应币种检查精度。汇率保留原有高精度文本输入。快捷指令的系统弹窗由 iOS 决定键盘样式。

升级时保留原签名、包名和已保存的快捷指令。先用原指令核对动作和输入值，若自定义流程绑定了文本变量或固定金额，请确认小数分隔符和金额正确。需要重新选择时，仅更新对应的金额参数。使用虚构钱包测试输入 12.50、取消、无手续费填 0 和跨币种到账。

## 绑定系统入口

1. 在快捷指令 App 的「App 快捷指令 → World Wallet」中找到「快捷记账」，打开其菜单，选择「在新快捷指令中使用」，保留参数为空，命名为「付款后记账」。整个询问和保存流程都已包含在该动作里。也可以使用 App 自带的「直接记支出」。
2. 有操作按钮的 iPhone：打开系统「设置 → 操作按钮 → 快捷指令」，选「付款后记账」。完成付款后长按操作按钮。
3. 轻点背面：打开「设置 → 辅助功能 → 触控 → 轻点背面」，在轻点两下或三下中选「付款后记账」。
4. 控制中心：在 iOS 18 及以上添加「快捷指令」控件，再选「付款后记账」。Siri 可直接运行个人指令名称，也可说「用 World Wallet 快捷记账」。

[Apple 控制中心指南](https://support.apple.com/guide/shortcuts/run-shortcuts-from-control-center-apd06a9201d4/ios)

## iCloud 分享与侧载验收

安装并运行 World Wallet 后，可在「设置 → 快捷记账」打开系统导入面板，或复制公开分享链接。如果从其他 App 打开分享页失败，回到 World Wallet 使用「添加」入口。

- [添加快捷记账](https://www.icloud.com/shortcuts/5869fe521375469db6c5c2ecbb1c2837)。支持收入、支出与转账。
- [添加直接记支出](https://www.icloud.com/shortcuts/13745f2593194bd68861e6a794ec886f)。跳过交易类型选择。

两个 iCloud 页面均已验证可访问，分享文件各含一个 World Wallet 动作。首次使用请用虚构钱包测试。分享文件引用创建时的签名团队和 App 标识。用其他证书重签或修改包名后，如果系统无法识别导入的动作，从「App 快捷指令 → World Wallet」新建单动作指令，再绑定操作按钮即可。

分享新版本时，在指令编辑器选择「分享 → 复制 iCloud 链接」。金额、钱包、分类和备注保持空白。验收导入时打开分享页，在当前安装上添加指令并运行一次，再逐步验证其他签名方式。

[Apple 分享步骤](https://support.apple.com/guide/shortcuts/share-shortcuts-apdf01f8c054/ios)

## English

Open Settings → Quick entry in World Wallet and tap the system Shortcuts button. Choose Quick entry for an expense, income or transfer, or use Quick expense. Save a personal shortcut containing the single action to assign it to Back Tap, the Action Button or the Shortcut control. Optional notes can use Ask Each Time. For transfers, enter the actual credited amount in the receiving currency and the actual fee if there is no matching tariff. The links above open the iCloud share pages. Settings → Quick entry hands off directly to the system import screen on iPhone. If iOS cannot resolve an imported action after re-signing, use the installed App Shortcut to create a personal shortcut.

