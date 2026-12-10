# iPhone 快捷记账 · Quick entry

在 World Wallet 创建至少一个钱包。打开「设置 → 快捷记账」，点系统的快捷指令按钮，选择「快捷记账」或「直接记支出」。选择前者时，系统会询问交易类型。实际记账由 App 在后台完成。锁屏时系统可能要求解锁。

- **日常支出**：输入原币金额，选择钱包和支出分类。只有一个钱包时自动使用它。首次可输入分类名称。备注默认留空。
- **收入**：选择收入和收款钱包，只列收入分类。新分类随账单一同保存。
- **转账**：选择两个不同的钱包。跨币种时输入实际到账金额。没有适用费率时输入实际手续费，免费填 0。快捷指令编辑器可配置手续费承担钱包、费用是否从本金扣除、操作类型与费用换算汇率。
- **投资钱包**：手动入账可选择申购、赎回等费用操作。自动定投的计划、期次及补记继续由原有定投页面管理。
- **常用项**：默认支出钱包优先，其次按近期使用排列，再按 App 内钱包顺序排列。固定钱包和分类通过标识引用，改名后自动显示新名称。每次运行都可改选。需要每次输入备注时，在编辑器把「可选备注」设为「每次询问」。
- **连续付款**：分别运行指令，各产生一笔账。自动化要重试同一笔付款时，先生成一个 UUID 并持久保留，重试时把同一个值传入「请求标识」。新付款应使用新值。手动重新启动一次没有显式标识的指令属于一笔新的付款。

## 绑定系统入口

1. 在快捷指令 App 的「App 快捷指令 → World Wallet」中找到「快捷记账」，打开其菜单，选择「在新快捷指令中使用」，保留参数为空，命名为「付款后记账」。整个询问和保存流程都已包含在该动作里。也可以使用 App 自带的「直接记支出」。
2. 有操作按钮的 iPhone：打开系统「设置 → 操作按钮 → 快捷指令」，选「付款后记账」。完成付款后长按操作按钮。
3. 轻点背面：打开「设置 → 辅助功能 → 触控 → 轻点背面」，在轻点两下或三下中选「付款后记账」。
4. 控制中心：在 iOS 18 及以上添加「快捷指令」控件，再选「付款后记账」。Siri 可直接运行个人指令名称，也可说「用 World Wallet 快捷记账」。

[Apple 控制中心指南](https://support.apple.com/guide/shortcuts/run-shortcuts-from-control-center-apd06a9201d4/ios)

## iCloud 分享与侧载验收

当前没有已验证的 iCloud 导入链接。系统自带的 App Shortcuts 入口随 App 安装提供。生成公开工作流的步骤如下。

1. 用实际分发的签名方式安装 IPA，记录 iOS 版本、App 版本、构建号以及重签后的 Bundle ID。只使用虚构钱包。在快捷指令 App 找到 World Wallet 的两个动作。
2. 按上面第 1 步保存单动作工作流，保持所有个人参数为空。测试退回主屏、冷启动、锁屏解锁、选择中途取消、两次连续记账以及跨币种到账。逐笔在 App 内核对余额和分类。检查首选钱包、重命名和删除后的列表，用 Siri、操作按钮、轻点背面和控制中心分别运行。
3. 在快捷指令编辑器点分享，选择「复制 iCloud 链接」。在安装了同一版本 App 的第二台 iPhone 打开链接，确认能进入系统导入页、添加并用第二台手机自己的钱包完成记账。如果面向会改包名的侧载方式，还需验证改包名后的动作匹配。
4. 将验证成功的链接填入设置页的 `sharedWorkflowURL`，更新下载说明，并记录测试机型和系统版本。分享内容只包含动作。

[Apple 分享步骤](https://support.apple.com/guide/shortcuts/share-shortcuts-apdf01f8c054/ios)

## English

Open Settings → Quick entry in World Wallet and tap the system Shortcuts button. Choose Quick entry for an expense, income or transfer, or use Quick expense. Save a personal shortcut containing the single action to assign it to Back Tap, the Action Button or the Shortcut control. Optional notes can use Ask Each Time. For transfers, enter the actual credited amount in the receiving currency and the actual fee if there is no matching tariff. An iCloud import link awaits verification on a second signed iPhone.

