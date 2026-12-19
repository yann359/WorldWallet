# Install on iPhone · iPhone 签名安装

If you see `WW-files-access-location`, check the signing team, application identifier and app groups against the existing installation. Stop if the installer requires removal. Choose **Start a new ledger** only if you want an independent empty ledger. Confirming selects it for future launches, shortcuts and scheduled investments. It does not recover or transfer previous entries. If you already activated a private ledger in the test build, upgrade in place and check that the same wallet opens.

出现 `WW-files-access-location` 时，先核对原签名团队、应用标识和 App Group。若安装工具要求卸载，请停止。只有决定从空账本开始时才选「启用新账本」→「创建并启用」。此后启动、快捷记账和定投会使用独立私有库，原有记录不会自动转入。已在验证版启用私有账本时请原位升级，确认仍能看到同一钱包。如再次提示建账，请取消并核对签名和容器。

Before upgrading to v0.6.2, keep a restorable backup and the same signing identity and bundle ID. Verify balances and open Transactions. Keep existing shortcuts. In a test wallet, verify one prompted CNY 18.99 expense against the balance and transaction list before using an automation. [Upgrade and reporting](../dashboard.md)

升级至 v0.6.2 前请保留可恢复的备份。沿用原签名身份与包名，升级后核对余额，保留原有快捷指令，用测试钱包验证一笔弹窗输入的 18.99 元支出，核对账单与余额。请勿卸载保存了账本的旧应用。

从 v0.4.0 升级无需更换分享链接。请先核对个人快捷指令里的固定金额和变量，使用测试钱包试填小数。系统在不同入口可能展示不同的数字键盘。

After signing and installing v0.6.2, create a wallet if needed and open Settings → Quick entry. Check that the Shortcuts app lists Quick entry and Quick expense. Settings → Quick entry offers iCloud import links. If an imported action is unavailable after re-signing, open the installed App Shortcuts through the system button. [快捷记账与侧载验收](../shortcuts.md)

World Wallet requires an iPhone running iOS 17 or later. The GitHub IPA is unsigned. It needs a valid Apple signature and provisioning profile tied to your installation. The project has verified the archive and simulator build. Physical-device installation and upgrades have their own acceptance test.

## Verify the file · 校验下载

Download both files from the [latest release](https://github.com/yann359/WorldWallet/releases/latest). On Windows, run `Get-FileHash -Algorithm SHA256 .\WorldWallet-vX.Y.Z.ipa` in the folder containing the file. On macOS, run `shasum -a 256 -c WorldWallet-vX.Y.Z.ipa.sha256`. Replace `X.Y.Z` with the release version. Compare the Windows result with the first value in the `.sha256` file, ignoring letter case.

## Sign and install · 签名安装

1. On Windows, follow [AltStore Classic's official Windows guide](https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows) for AltServer, device trust and Developer Mode.
2. Transfer the verified IPA to Files on your iPhone. In AltStore Classic, choose **My Apps → +** and select the IPA. AltStore uses your Apple account for signing and installing the app.
3. Check expiration in **My Apps** and refresh as indicated by your signing tool. Keep the same signing identity and app identifier when upgrading an existing installation. Resolve any identifier or signing warnings before removing an existing copy that contains financial records.

On a Mac, developers can instead open the Xcode project, select their development team, register the device, and build and run from Xcode. Follow [Apple's registered device distribution guide](https://developer.apple.com/documentation/xcode/distributing-your-app-to-registered-devices/) for exporting a device-signed IPA.

请先校验 IPA，再用官方指南配置 AltServer 和 iPhone 上的 AltStore Classic。打开 **My Apps → +** 选择 IPA，让工具完成签名及安装。留意到期刷新。升级前保持签名账号和应用标识一致，遇到签名冲突时先处理冲突，保留已有账本。

## Existing ledger · 从 v0.1.0 升级

Keep a device backup and the existing signing identity and bundle identifier. Install over the current app. On first launch check the opening balance, transaction count and wallet balances. The new plan tables start empty. Preserve your backup and existing installation if the store reports an error.

升级时请保留设备备份，沿用原签名身份和应用标识，在现有应用上覆盖安装。首次打开后核对原钱包余额和账单。数据库无法打开时保留原安装及备份。需要回退数据库时，应在隔离设备恢复升级前的备份。
