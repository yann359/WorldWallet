<p align="center"><img src="docs/branding/banner.png" alt="World Wallet 品牌横幅"></p>

[English](README.md)

[![Swift](https://img.shields.io/badge/Swift-native-F05138)](https://www.swift.org/)
[![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-0D6552)](https://developer.apple.com/swiftui/)
[![iOS](https://img.shields.io/badge/iOS-17%2B-173832)](docs/installation/README.md)
[![GitHub Release](https://img.shields.io/github/v/release/yann359/WorldWallet)](https://github.com/yann359/WorldWallet/releases/latest)
[![iOS CI](https://github.com/yann359/WorldWallet/actions/workflows/ios.yml/badge.svg)](https://github.com/yann359/WorldWallet/actions/workflows/ios.yml)
[![License](https://img.shields.io/badge/license-MIT-0D6552)](LICENSE)
[![GitHub Stars](https://img.shields.io/github/stars/yann359/WorldWallet)](https://github.com/yann359/WorldWallet)
[![GitHub Downloads](https://img.shields.io/github/downloads/yann359/WorldWallet/total)](https://github.com/yann359/WorldWallet/releases)

<img align="right" width="92" src="docs/branding/logo.png" alt="World Wallet 应用图标">

# World Wallet

面向 iPhone 的原生 SwiftUI 多币种个人账本。集中管理钱包、记录日常收支，并查看货币兑换参考价。

[下载最新版 IPA](https://github.com/yann359/WorldWallet/releases/latest) · [iPhone 签名安装](docs/installation/README.md) · [问题反馈](https://github.com/yann359/WorldWallet/issues/new/choose)

## 已实现功能

| 模块 | 功能 |
| --- | --- |
| 钱包 | 记录初始余额与当前金额，自定义和排序钱包，查看总资产和币种分布，按需隐藏金额。 |
| 货币转换 | 155 个法币代码支持双向换算。输入金额、切换或交换币种时即时读取本机缓存，按目标币种精度显示。可查看 Frankfurter V2 或 Exchange API 的实际来源与报价日期。[覆盖范围和离线使用](docs/exchange.md) |
| [账单](docs/dashboard.md) | 默认按天查看原币收支、账户和转账去向。总览、明细和表格共享搜索及筛选，可查看趋势、分类与钱包分析，在本机导出 CSV、Excel 或 PDF。|
| [备份与恢复](docs/backup.md) | 每日自动备份、加密文件导出、逐钱包对账与启动失败时的紧急恢复。 |
| 设置 | 自选基准币种、简体中文或英文、浅色或深色外观及触觉反馈。清除本地数据需确认。 |
| 定投 | 在已有钱包间定期记账；可追踪待处理记录、修复缺失条件、核对实际手续费。 |
| 手续费 | 支持固定、比例、混合与整笔阶梯费率，上下限、舍入和独立付费钱包。实际手续费优先。 |
| 计算器 | 在账单页进行十进制运算，复制结果、查看历史或填入账单草稿。 |

World Wallet 在本机记录个人财务。定投计划由用户主动开启。[定投、费用与计算器指南](docs/planned-entries.md) · [隐私说明](PRIVACY.md)

## 截图和动效

以下素材在 iPhone 模拟器运行 World Wallet 时采集，使用虚构余额、账单和示例汇率。

| 钱包 · 浅色 | 钱包 · 深色 | 货币转换 |
| --- | --- | --- |
| <img src="docs/screenshots/zh-CN/light/02-wallet-home.png" width="230" alt="浅色钱包首页"> | <img src="docs/screenshots/zh-CN/dark/02-wallet-home.png" width="230" alt="深色钱包首页"> | <img src="docs/screenshots/zh-CN/light/07-exchange.png" width="230" alt="货币转换页面"> |

<p align="center"><img src="docs/previews/preview.gif" width="250" alt="切换金额可见性和展开钱包卡片的真实录屏"></p>

**账单 · 明细、总览与表格**

<img src="docs/screenshots/zh-CN/light/09-cash-flow.png" width="210" alt="按日期分组的明细"> <img src="docs/screenshots/zh-CN/light/18-dashboard.png" width="210" alt="账单总览"> <img src="docs/screenshots/zh-CN/light/19-statement.png" width="210" alt="账单表格">

**账单计算器 · 手续费规则 · 定投设置**

<img src="docs/screenshots/zh-CN/light/14-calculator.png" width="210" alt="计算器"> <img src="docs/screenshots/zh-CN/light/15-fee-rule.png" width="210" alt="可编辑的手续费规则"> <img src="docs/screenshots/zh-CN/light/16-recurring-plan.png" width="210" alt="钱包定投设置">

[完整截图目录](docs/screenshots/) · [v0.5.0 演示视频](docs/previews/)

## 安装到 iPhone

当前源码版本为 **v0.7.0**，最新公开版本以实时徽章和 Release 页面为准。系统需为 **iOS 17 或更高版本**。安装到 iPhone 前，请校验 SHA-256，并使用有效的 Apple 签名凭据对未签名的 IPA 重新签名。

换设备、卸载或重签前，请从「设置 → 备份与恢复」导出加密文件，另存到应用之外。保管好密码。若旧版尚无备份功能，请保留原安装，先做好整机备份。

覆盖安装请沿用原签名身份、应用标识和 App Group。系统选择的存储位置与预期不符时，应用会先停止开库。只有手动选择**启用新账本**并再次确认，才会在应用私有目录创建独立空账本。旧账单与定投不会导入。需要原账本时请先保留原安装并核对存储位置。

钱包余额使用小数键盘，点输入框旁的 ± 可切换正负号。快捷记账和直接记支出通过系统数值弹窗输入金额，键盘布局由 iOS 决定。在「设置 → 快捷记账」选择常用钱包，查看操作按钮绑定方式。[快捷记账指南](docs/shortcuts.md) · [查看快捷记账截图](docs/screenshots/zh-CN/light/17-quick-entry.png)

[版本记录与各版 IPA 链接](CHANGELOG.md) · [Windows 和 macOS 安装步骤](docs/installation/README.md)

## 构建与贡献

在装有 iPhone 模拟器的 macOS 上，使用 Xcode 16.4 或更新版本打开 `WorldWallet.xcodeproj`。选择共享 **WorldWallet** scheme，按 **⌘R** 运行、**⌘U** 测试。工程使用 Swift 5 语言模式、原生 SwiftUI、SwiftData 和 Swift Charts，账务使用 Decimal 运算，App 无第三方 Swift 包依赖。

[技术架构](docs/architecture/) · [贡献指南](CONTRIBUTING.md) · [路线图](ROADMAP.md) · [开发状态](PROJECT_STATUS.md)

GitHub Actions 对 main 提交和 PR 执行模拟器测试。普通版本标签默认运行完整测试、安全及安装包检查，按需截取变更界面，发布未签名 IPA、SHA-256、清单和版本说明。未变更的预览沿用上版，只有明确要求完整发布时才生成全套媒体。 [发布流程和失败恢复](docs/releasing.md)

原创代码及其文档采用 [MIT 许可证](LICENSE)。详见[资源来源与品牌权利](docs/attribution.md)及[私密漏洞报告说明](SECURITY.md)。
