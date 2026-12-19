# World Wallet · 项目状态

## v0.7.0 · build 10 · 备份与恢复（已正式发布）

- **2026-12-19 公开复核**。[GitHub Release](https://github.com/yann359/WorldWallet/releases/tag/v0.7.0) 已标记最新。[主分支 CI](https://github.com/yann359/WorldWallet/actions/runs/50465752101) 与[正式轻量发布](https://github.com/yann359/WorldWallet/actions/runs/50465759177)均通过。标签对应 f9f5397a35673757cc8846599d3de406a943b964。发布流程重跑 49 项单元及持久化、9 项 UI 和 1 项定向截图测试，通过未签名 Release 构建。
- **公开资产**。发布页、[未签名 IPA](https://github.com/yann359/WorldWallet/releases/download/v0.7.0/WorldWallet-v0.7.0.ipa)、[校验文件](https://github.com/yann359/WorldWallet/releases/download/v0.7.0/WorldWallet-v0.7.0.ipa.sha256)与[清单](https://github.com/yann359/WorldWallet/releases/download/v0.7.0/release-manifest.json)均返回 HTTP 200。Windows 下载后核对包结构、版本、构建号、提交与摘要一致。IPA 共 1,985,668 字节，SHA-256 为 `a89d825749f94b7b8500765dcc7fa09cb7559543f7b4983faa2301b509c56841`。原有 9 个版本和 41 个附件的归属、ID、名称、大小和摘要与发布前一致。


- **[候选 f9f5397](https://github.com/yann359/WorldWallet/commit/f9f5397a35673757cc8846599d3de406a943b964)**。[iOS 26.5 轻量演练](https://github.com/yann359/WorldWallet/actions/runs/50439669725)通过 49 项单元及持久化测试、9 项 UI 测试和一次定向设置页截图。已复核中文设置、英文备份及紧急恢复页面。Windows 下载并验证候选归档、打包清单、SHA-256、arm64 和快捷指令元数据。[iOS 27.1 复测](https://github.com/yann359/WorldWallet/actions/runs/50440434301) 49 项单元及持久化、10 项 UI 通过，含系统分发快捷记账。两次均经模拟故障入口选取备份、确认切换、彻底退出和重开。
- **升级与只读保护**。[52bb54e 模拟器测试](https://github.com/yann359/WorldWallet/actions/runs/50438273001)包含 v0.6.2 虚构账本写入、中断启动进程、隔离只读检查、初始安全备份实际恢复、升级对账和故障重试。五项升级用例通过。原主库、WAL、SHM 在只读启动前后字节相同，故障重试前后 13 张业务表行一致。该次常规 UI 测试在滚动之前查找屏外控件失败，整体任务未通过。f9f5397 只改测试和验证附件收集，应用代码未变。更早的[首轮专项测试](https://github.com/yann359/WorldWallet/actions/runs/50437944209)还发现回滚后复用同一恢复目录发生选择记录重名，已改为保存唯一记录并通过重复切换测试。
- **验证边界**。覆盖 V1/V2 迁移前备份、独立加密文件导出导入、错误密码、破损及篡改、精度、手续费关联、快捷去重、定投已入账及待办、空账本、历史轮换、暂停写入和恢复回滚。5,003 笔虚构账单的快照、本地写入、解码与内存恢复约 3.1 秒（iOS 26.5），不代表真机性能。空间不足用容量参数模拟，中断用残留临时文件、未发布目录和切换后的注入异常模拟。真机断电、物理磁盘写满、第三方文件服务和重签均未验证。
- 基于 v0.6.2 build 9 与 b31aa98，沿用 V3 和既有迁移链，不改变默认位置与只读核对规则。新增逻辑归档、加密导出、备份历史和独立紧急恢复。见[使用和格式说明](docs/backup.md)。
- 候选版本使用虚构账本和轻量验证，只对设置、备份和启动故障恢复界面留图。沿用 v0.6.2 已有展示素材，不重录视频。
- 不连接用户设备，不读取或上传真实账本。未验证 LCSign 重签权限、真机跨设备导入、实际低磁盘及断电、系统后台调度和 iCloud 上传。工程未配置 iCloud 容器，不提供自动云同步。

## v0.6.2 · build 9 · 本地数据库启动修复（已正式发布）

- **2026-12-19 发布确认**。[GitHub Release](https://github.com/yann359/WorldWallet/releases/tag/v0.6.2) 已公开并标为最新正式版。标签与[源码提交 576c5be](https://github.com/yann359/WorldWallet/commit/576c5beb1ae67d3672cd7c0403b5bc3eceb9e65f) 一致。[候选验证](https://github.com/yann359/WorldWallet/actions/runs/50425610455)和[正式发布流程](https://github.com/yann359/WorldWallet/actions/runs/50427468085)均成功，使用轻量模式，未新增宣传截图或录屏。
- **公开下载复核**。发布页、[未签名 iPhone IPA](https://github.com/yann359/WorldWallet/releases/download/v0.6.2/WorldWallet-v0.6.2.ipa)、[校验文件](https://github.com/yann359/WorldWallet/releases/download/v0.6.2/WorldWallet-v0.6.2.ipa.sha256)和[发布清单](https://github.com/yann359/WorldWallet/releases/download/v0.6.2/release-manifest.json)均返回 HTTP 200。实际下载的 IPA 为 1,702,500 字节，SHA-256 为 `586de00b80ac61e16393772225fa46da48504ea7e3b785430d07b5767a38d5b1`，与 GitHub 摘要、校验文件及清单一致。清单版本、构建号、源码提交和 IPA 结构校验通过。
- **历史版本**。按发布前保存的基准逐项比对 v0.1.0 至 v0.6.1 的 8 个正式版本、38 个附件（含 8 个 IPA），版本归属、附件 ID、文件名、字节数及 SHA-256 均无变化。当前合计 9 个正式版本、41 个附件。未重复下载历史安装包。

- **真机进展**。设备所有者授权沿用原签名覆盖安装 7beb117 验证包，并反馈启动及测试记账验证成功。安装前后本地比对显示，程序容器已更新，签名显示名称、团队、应用标识、声明权限及共享组映射一致。私有容器路径发生变化，可见独立账本选择标记及目录。未读取账务内容。仅凭元数据不能证明原库连续性或证书字节相同。没有执行卸载、清库或恢复旧账本。
- **验收范围**。真机用的是 0.6.1 build 8 修复验证包。用户跳过补充的账单修改、删除和两次彻底退出重开验证。相关行为有模拟器覆盖，未将这些项目或正式 build 9 覆盖安装标为真机通过。后续签名保持相同应用标识、团队及组权限。已启用独立账本的设备升级后如再次提示创建，请取消并核对签名和容器。
- **原因与修复**。原提示掩盖了多种启动异常。当前证据最支持重签后自动选择共享位置、同名数据库模型不匹配。未取得失败当时完整错误链，临时快照也不完整，无法确认唯一根因或断言旧数据已丢失。新版本在位置冲突时先停止，只有用户二次确认才会启用空的私有账本。普通私有旧库继续沿用原路径及 V1 → V2 → V3 轻量迁移。没有删除、替换或迁移共享组文件。
- **验证范围**。复用下文记载的 58 项模拟器结果和真机验证包的应用代码，正式版本仅同步版本、构建号、设置页版本回退及发布文档。候选流程已有 45 项单元与持久化测试、8 项界面测试通过。本次发布后复核未重新编译或重跑测试。独立账本跨设备恢复和加密备份另行安排。

## P0 排查过程（以下按当时状态记录）

### 2026-12-18 · 经确认启用独立账本，暂不发布

- **当前任务**。停止追查历史记录，目标改为恢复应用启动和后续记账。仅在系统自动位置与预期私有位置不符时提供手动建账。原版在这种签名环境下有打开同名异构文件的风险，临时索引和接收副本提供了线索，未确认故障时的实际错误链。此方案不修复、不导入也不覆盖旧库。
- **[56c4e03](https://github.com/yann359/WorldWallet/commit/56c4e03)**。正常构建的 `LocalStore` 继续在创建旧容器之前检查自动路径。遇到 `WW-files-access-location` 时，前台提供「启用新账本」，二次确认「创建并启用」后才在本应用私有 Application Support 的唯一子目录创建独立 SwiftData 库。新账本无钱包、交易或定投。取消、普通重试、后台、快捷指令和只读构建均不能触发该创建操作。未解锁时禁止启用。此入口不处理其他数据库错误。
- **后续启动**。保存初始设置并确认主文件存在后，以禁止覆盖的方式写入 UUID 选择文件，并记录启用标记。正常启动优先按选择打开同一私有文件，前台、快捷和定投经 PlanRefresh 共用模型。选择损坏、标记尚在但文件缺失等情况下停止，不自动回退或重建。若发布选择前初始化中断，可能留有未启用的独立目录，不会自动使用或清理。整个沙盒和偏好若因重签同时改变，仍无法可靠识别原安装。
- **[iOS 27.1 模拟器](https://github.com/yann359/WorldWallet/actions/runs/50288275604)**。45 项单元及持久化测试、9 项界面测试、4 项独立升级用例均通过。新增测试覆盖取消并重启、二次确认、钱包冷启动、收支余额重读、重复创建拒绝、损坏或缺失选择、原默认文件与 WAL、SHM 测试字节不变。位置冲突由 Debug 模拟器注入。使用 v0.6.1 虚构账本验证强制退出、只读打开、覆盖对账、异常费率、后台及快捷入口，核对只读前后文件和异常路径前后 13 张表。系统快捷记账另在测试账本运行。汇率选择器测试通过但报告一次无效布局尺寸警告，未改动该界面。
- **[设备包](https://github.com/yann359/WorldWallet/actions/runs/50290908280)**。[初次排队](https://github.com/yann359/WorldWallet/actions/runs/50288280630) 未分配到 macOS 26 运行器。7beb117 只为手动分支打包增加可选 Xcode 27 环境，默认发布环境不变，应用与测试源码和 56c4e03 一致。Xcode 27.1 编译通过。Windows 核验工作流归档摘要、包内 SHA-256、未签名 arm64 结构、版本、应用标识、两个快捷动作、中文确认文案及测试入口隔离。验证包 `WorldWallet-Private-7beb117.ipa` 为 v0.6.1 build 8，1,686,753 字节，SHA-256 为 `d5fd49b78048bc4e1ffe48a0aeea24b5a28760673d048ce1712cfca6f44e83ad`。同版本号的公开包和只读包均不含该功能。
- **交付进度**。经确认重新连接后，复用既有测试结果和构建产物，将可记账验证包放入 LCSign 文件区独立新目录。USB 读回 1,686,753 字节与电脑原件逐字节一致，SHA-256 与上文相符。仅新增文件夹及未签名 IPA，未改原项目、未启动主程序或访问原库。签名和安装均未执行。LCSign 最终签名、容器连续性和 iOS 27.3 Beta 启动及实际记账未验证。未经确认不得覆盖安装。未创建新标签或发布 v0.6.2，保留历史安装包。

### 已定位的代码问题和证据边界

- `WorldWallet/App/WorldWalletApp.swift` 的 `LocalBootstrap` 将整个启动过程的任意异常折叠为布尔值。原提示“已保留原有数据。请检查设备剩余空间后重试。”没有检查磁盘，也没有核验数据是否完整。错误可能来自目录、容器、读取设置、写入初始设置、加载账本或汇率快照。报错本身无法证明缺少空间、SQLite 损坏或发生迁移。
- `LedgerViewModel.reload()` 还可能在费率 JSON 解码、期初余额、交易金额或钱包关联校验时抛错。隔离测试确认无效费率和无来源钱包的记录都会阻止启动。此前缺失设置时会在校验前写入默认值，重复索引还可能触发崩溃。这些是可验证的代码风险，尚无证据将其中某项归为此次设备根因。
- 八个正式标签均使用 `app.worldwallet.personal` 和 SwiftData 默认磁盘配置，CloudKit 关闭。v0.1.0 使用 V1，v0.2.0、v0.3.0 使用 V2，v0.4.0 起使用 V3，原轻量迁移链为 V1 → V2 → V3。逐标签核对既有模型定义，未发现已发布字段漂移。v0.5.0 改汇率缓存，v0.6.0 改账单投影，v0.6.1 主要改快捷金额校验。未发现后两版改动数据库路径、存储属性或迁移计划。
- GitHub 保留 8 个正式版本和 38 个附件。六份本地正式 IPA（v0.3.0 至 v0.6.1）与各自 SHA-256 和 GitHub 摘要匹配。均为未签名 arm64、同一包标识，无独立 appex。仓库未配置 App Group、固定签名团队或专用 entitlements。第三方重签可能改变最终权限。应对照已装与拟装包的最终 Bundle ID、application-identifier、Team ID、应用组、数据保护和描述文件，核实是否为同一沙盒。参见 [Apple 权限诊断](https://developer.apple.com/documentation/bundleresources/diagnosing-issues-with-entitlements) 和 [SwiftData 自动组容器](https://developer.apple.com/documentation/swiftdata/modelconfiguration/groupcontainer-swift.struct/automatic)。
- 前台、后台刷新、App Intents 的实体查询和写入均经主线程上的 `PlanRefresh.productionModel()`。首次初始化没有异步挂起点，成功后共享同一模型。快捷动作在提交前复核钱包、请求 UUID 和分类。定投期次与交易沿用单次保存。此保证限于同一进程，无法排除系统调度、外部签名环境或其他进程持锁。

### 本轮修正和保护

- `LocalStore.swift` 在创建目录和容器前检查文件元数据。遇到零字节主文件、非普通文件、主文件缺失但仍有 WAL、SHM 或回滚日志、已有本地库标记或默认快捷钱包却找不到主库时停止。若 SwiftData 解析到不同于沙盒 Application Support/default.store 的空位置，拒绝在该处新建。只在本机偏好记录存在性，不保存路径或金额。旧版未写入此标记，整个沙盒和偏好均改变时仍可能无法区分新装。没有自动换库、重建、删除辅助文件或跳过坏账。
- 冷启动检测 [iOS 受保护数据可用性](https://developer.apple.com/documentation/uikit/uiapplication/isprotecteddataavailable)，不可用时不打开磁盘，收到解锁通知再尝试。其他非临时失败会阻止同一进程内后台和快捷动作反复开库，允许前台明确重试。未调整系统文件保护级别。默认设置延后到所有加载步骤成功再保存。重复键改为停止加载。
- `StartupIssue.swift` 向本机日志和错误页提供 WW 诊断码，区分保护状态、文件、目录、容器、设置、账本和缓存。按系统提供的嵌套错误和详细错误提取白名单数字码，最多 32 个节点。C、P、S 分别代表 Cocoa、POSIX、SQLite。只在明确空间错误时建议释放空间。SwiftData 仅返回外层错误时保持未知。禁止记录原始描述、文件路径、SQL、用户字段、交易标识和原始 userInfo。不采集遥测。日志范围仅限应用自身新增的诊断。
- 未自行迁移、修复、回填或替换原库。旧版错误页不包含新增诊断码。现有 SwiftData 正常开库仍可能执行 WAL 恢复或已有轻量迁移，不能将安装本分支当成只读检查。

### 验证记录

- Windows 本地通过版本、README 引用、差异、轻量模式及脚本语法检查。SQLite 3.49.1 以虚构表测试进程异常退出，停写后复制主文件、WAL、SHM 并逐一校验 SHA-256。在三份独立工作副本上验证完整性、外键、已提交与未提交交易、余额和双写锁释放，原始测试文件及封存副本摘要不变。此实验不涉及 iOS 或 SwiftData。
- [iOS 17.5 初测](https://github.com/yann359/WorldWallet/actions/runs/49767895938) 使用 16b4884，40 项单元与持久化、6 项 UI 测试通过。涵盖 V1/V2 迁移、校验失败不写入设置、缺主文件保护、快捷去重与定投并发、后台切回。发现测试清理临时库时发生 SQLite “vnode unlinked while in use” 警告，定位到测试目录，不属于生产删除路径。f5b618f 改为由隔离模拟器回收临时文件。
- [设备包编译](https://github.com/yann359/WorldWallet/actions/runs/49772184941) 使用 8926a5b、Xcode 26.6。Windows 复查下载归档摘要、版本、build、arm64、无签名和快捷动作结构通过。比对 v0.6.1 的两项动作，14 项与 6 项参数的可解析类型集合一致，差异为顺序。仅用于检查的候选包 1,664,344 字节，SHA-256 为 `4595caea58b6542a3d10fd1fdf46c70c5bf1bb01949cf6c48ea8f8e37618da8a`。与公开 v0.6.1 版本号相同，内容不同，不供覆盖安装。
- [首次 iOS 27 任务](https://github.com/yann359/WorldWallet/actions/runs/49769044176) 未获分配运行器，未执行测试。
- [iOS 17.5 复测](https://github.com/yann359/WorldWallet/actions/runs/49772567479) 使用 f5b618f，40 项单元与持久化、6 项 UI 通过，复查日志未再出现上述 SQLite 警告。
- [iOS 26.5 模拟器](https://github.com/yann359/WorldWallet/actions/runs/49771088356) 使用 16bc2a4，iPhone 17 Pro Max 上 40 项单元与持久化、6 项 UI、旧版写入和覆盖重开均通过。此轮在补充重签位置检查和限制后台重试之前。
- [iOS 27.1 模拟器](https://github.com/yann359/WorldWallet/actions/runs/49772175703) 使用 8926a5b，旧版覆盖升级和 40 项单元与持久化通过。系统分发快捷动作成功。7 项 UI 中 6 项通过，仅后台状态等待超时，激活后钱包及导航检查均通过。不能确定超时当时的进程状态。4542e2a 将断言改为等待后台运行或后台挂起，随后必须回到前台且保留测试钱包。[4542e2a 复测](https://github.com/yann359/WorldWallet/actions/runs/49777354699) 同样仅等待状态超时，切回后钱包存在，未见 SQLite 文件删除警告。未将此现象归因于系统挂起。后续提交只调整测试，未改变 8926a5b 的应用代码。
- 两次覆盖测试使用手动 `iOS CI → upgrade`，仅限 GitHub 全新模拟器。脚本从 v0.6.1 标签 49a2b35 和候选提交构建 Debug 应用，只在临时 XCTest 目标追加虚构账本用例。旧版写入后重开、强制结束进程，复制完整 Application Support，主库、WAL、SHM 与封存件逐字节比对，再在独立副本执行 SQLite 完整性检查。候选应用在同一模拟器覆盖并冷启动，核对两个钱包、四笔记录、收支、转账、两份手续费凭据、定投计划和期次、来源及分类关联。此项不模拟跨系统升级、重签或正在提交中断电，也没有打开故障设备的数据库。
- 040a287 将后台检查改为实际切换到系统设置并确认设置进入前台，再激活钱包，要求回到前台且原有内存测试钱包仍可见。首次[运行器未分配](https://github.com/yann359/WorldWallet/actions/runs/49782259652)，[iOS 27.1 最终复测](https://github.com/yann359/WorldWallet/actions/runs/49785328571) 通过 40 项单元与持久化及 7 项 UI，含后台切换与系统快捷记账。日志中未见前述 SQLite 警告。该次复测未重复启动旧版覆盖流程。

### 2026-12-17 · 前台重试和只读核对

- [cd09afa](https://github.com/yann359/WorldWallet/commit/cd09afa) 针对两类已知启动失败路径。前台仅在收到明确的忙或锁冲突错误时等待 200 和 600 毫秒后重试，总计最多三次。任务取消立即停止，不自动重放初始设置保存、快捷记账或定投。权限、空间、结构、未知容器错误不走这个重试路径。解锁通知与重新激活时都检查受保护数据状态。
- 将钱包与交易的加载和校验提前，区分期初余额、交易关联、费率规则和汇率缓存。若核心加载成功，只有费率规则或汇率缓存阶段返回校验或未知错误，可在失败页主动查看只读账本。只读页面持有内存中的值，不接收 ModelContext，沿用金额遮挡偏好，退到后台关闭。仅展示已入账的余额和交易，不估算漏记的计划期次。失败仍会阻止共享可写模型的发布，保留无法解码的原记录，不写入新设置。
- 无钱包、无已保存设置、钱包或交易校验失败、无法解析手续费凭据或已入账期次缺少对应关联时不展示只读结果。SwiftData 容器根本无法打开时也不会启用此入口。未更改 Schema、迁移计划、存储路径、签名配置或其他账务功能。
- [设备构建](https://github.com/yann359/WorldWallet/actions/runs/49975455912) 通过。Windows 验证归档及内部 IPA 摘要、arm64 结构、包标识、版本和构建号，两项快捷动作定义在集合排序后与公开 v0.6.1 一致。内部验证 IPA 为 1,693,581 字节，SHA-256 为 `be14a216ac31e4371eb55877da049153b656c3ca3b9311c196d98433baa0a7b7`。仍为旧版本号的未签名分支产物，未用于发布。
- [iOS 26.5](https://github.com/yann359/WorldWallet/actions/runs/49975439783) 在 iPhone 17 Pro Max 模拟器完成 v0.6.1 旧版写入、强制结束、主文件与 WAL/SHM 封存比对、工作副本检查和同容器覆盖对账，另通过 42 项单元与持久化、7 项 UI 测试。[iOS 27.1](https://github.com/yann359/WorldWallet/actions/runs/49975444177) 通过 42 项单元与持久化、8 项 UI，包含系统分发快捷动作和后台切回。
- 通过注入忙错误验证重试次数与停止条件；在虚构磁盘账本写入无法解码的规则，验证只读余额、转账手续费、原规则字节不变及无待保存变更。再添加无钱包交易，确认不提供部分余额。UI 使用独立内存账本，核对只读页面不能新增记录或建账。这些用例没有在真机制造锁冲突或重签。
- [iOS 17.5 首轮](https://github.com/yann359/WorldWallet/actions/runs/49975777445) 通过 42 项单元与持久化及前 4 项 UI 后运行器超时。[同一提交复跑](https://github.com/yann359/WorldWallet/actions/runs/49979278662) 在 iPhone 15 Pro Max 模拟器通过 42 项单元与持久化、7 项 UI，包含只读页面与前后台切换。
- 仍需在设备所有者控制的环境下先保全设备现状，再核验独立容器副本。未接触真实财务数据，未确认原库及日志文件的一致性、第三方签名标识和 iOS 27.3 Beta 的实际失败原因，不能据此确认可安全覆盖。

### 2026-12-17 · 最终阶段排查，暂缓 v0.6.2

- **真机根因未定**。已确认旧版本会把不同阶段的异常显示为同一提示。核对 v0.2.0 至 v0.6.1 的 PlanningRecords、PreferencesAndRates、FeeCalculationService，未发现落盘模型或费率 Codable 字段变化。无效的 StoredFeeRule.contents 会使整次加载失败。汇率快照表读取抛错也会中止打开，普通无效汇率值或不可用快照由现有逻辑过滤，仅凭失效缓存不能推断启动失败。没有证据指向特定一次换签、迁移、损坏或空间不足。
- **普通构建的只读范围**。进入核对页之前，默认流程已经用默认 SwiftData 配置打开磁盘，可能处理 WAL、SHM 或既有轻量迁移，也会记录本地偏好标记。只读核对页只接收值，模型初始化关闭自动保存。后台任务、快捷动作及实体查询共用同一进程内的失败状态。显式重试或冷启动会重新尝试正常打开，成功后仍可能自动刷新汇率和补记定投。现有分支不能作为硬件写保护、跨进程禁写或原库取证工具。
- **回归验证**。仅扩展临时 XCTest 及轻量测试工作流，未改正式应用、库结构或生产文件。升级模式使用单独新建的模拟器，超时上限由 25 分钟调至 40 分钟以容纳多次冷启动，普通 CI 保持 25 分钟。先以旧版生成虚构账本、强制终止、保全文件组并覆盖对账，再注入无法解码的规则、已到期的计划和汇率快照，测试重启、后台定投入口、两个快捷动作及钱包和分类查询、显式重试。分别保全测试前后目录，仅在独立副本比较 13 张模型表的全部列和行。另直接断言失败上下文已关闭自动保存且没有待保存更改。
- [9477103 首测](https://github.com/yann359/WorldWallet/actions/runs/49993950250) 的旧版覆盖和对账通过，故障冷启动首次读取时已多一笔定投，预期四笔实见五笔。准备阶段仍运行健康可写的 WalletShell，启用到期计划会触发前台 processPlans。首次断言失败导致未执行前后表比对，不能将这次差异判定为只读页写入。也不能仅靠关掉系统后台刷新来阻止成功加载后的前台补记。
- [3d300b0 复测](https://github.com/yann359/WorldWallet/actions/runs/50000195323) 仅在临时测试中隔离当前前台内存计划列表，保留磁盘上的启用计划。停写后用工作副本断言四笔账、一个期次及一项已到期计划，再冷启动。iOS 26.5 模拟器完成 v0.6.1 写入、强制退出及 WAL/SHM 核验、覆盖重开、故障只读三项测试。冷启动与手动重试均得到预期 WW-rules-integrity-decode，后台入口和两种快捷动作未取得可写模型，前后 13 张业务表逐行逐列一致。另通过 42 项单元与持久化、7 项 UI 测试。覆盖的是虚构费率故障和同进程入口，不证明物理文件零变化、真实后台调度、跨进程互斥或真机可安全覆盖。
- **Windows**。两份 v0.6.1 build 8 未签名 IPA（公开版与 cd09afa 分支验证包）重新通过包结构、设备平台、标识与摘要核对，不代表重签后仍匹配。离线工具仅在仓库外用虚构 SQLite 库检查目录、ZIP、异常退出后 WAL 与 SHM、两份工作副本的可见快照、文件摘要、破损 WAL、规则 JSON、异常汇率、钱包和定投关联。不直接打开封存件，不读出个人字段到报告，不验证真实 SwiftData Codable 兼容性或故障前余额。模拟合成表不等于实际设备数据库。
- **保全路径**。核实[签名工具功能范围](https://www.sign.lc/)及 [iOS 沙盒限制](https://support.apple.com/zh-cn/guide/security/sec15bfe098e/web)，未确认能通过重签工具直接导出已安装应用的私有容器。不能将 IPA、项目目录、证书备份或 Documents 当作账本。项目未见主动排除 Application Support 备份的设置。[系统默认纳入备份](https://developer.apple.com/library/archive/documentation/FileManagement/Conceptual/FileSystemProgrammingGuide/FileSystemOverview/FileSystemOverview.html)仍不保证特定安装的文件齐全。如已有加密本机备份，可保留原件并从[备份副本提取应用数据](https://imazing.com/guides/how-to-export-backup-and-transfer-ios-apps-data-and-settings)。有条件时可在原签名权限允许下用 [Xcode Download Container](https://developer.apple.com/videos/play/tech-talks/204/?time=153)。提取失败保持原安装。没有在唯一设备上试装、重新签名、清理日志或降级。
- **后续单独开发**。CSV、XLSX、PDF 仅供对账。当前没有已验证的应用级完整自动备份和还原。建议协调前台、快捷与定投停写，对同一时点完整文件集制作带版本、模型信息及校验清单的加密快照，留存多代并另存设备外。至少保留上一份已验证快照，独立管理密钥。恢复时在新副本校验结构、交易与余额，并先在隔离环境演练。本次未加入自动备份或生产恢复代码。

### 2026-12-18 · 无需手动备份的独立读取验证

- [1ae93c2](https://github.com/yann359/WorldWallet/commit/1ae93c2) 修正正常启动的两个风险。后台或快捷动作第一次遇到目录、文件或容器访问错误时，允许前台重新检查一次。位置不符、迁移、校验失败、保存错误不享受这一例外。调用共享模型前重新检查系统保护状态。SwiftData 默认位置必须匹配既有 Application Support/default.store，即使其他目录已有同名库也拒绝打开。没有重新指定生产存储路径。两个风险均未确认为本次真机故障的原因。
- 手动分支构建可选择独立的 WW_RESCUE 只读模式，正式构建默认关闭。该模式阻止正常生产开库、发布可写模型、快捷记账和后台定投。仅按原位置读取文件组。主库缺失、文件类型异常或存在回滚日志时停止。在本机受文件保护的临时目录建立工作副本，核对成员清单、源文件与副本的 SHA-256。仅在副本检查 WAL 头、帧、提交标记和 SQLite 完整性，再用禁止保存的 SwiftData 配置读取。未调用生产迁移计划，没有把副本写回原目录。核对页仍要求已有设置、钱包、可解析交易、手续费凭据及期次关系。核心交易校验失败时不展示部分余额。
- 只读模式仅帮助查看已入账记录，不能修补原始数据或继续记账。每次尝试会占用本机临时空间，文件由系统管理。需要确保其他进程没有写入，重复摘要不能证明系统级原子快照。正常复用的 WAL 尾页可能引发保守停止。缺少 WAL 时，无法仅凭主库证明未遗漏提交。实际设备的权限、签名身份、应用数据容器和模型兼容性仍待核实。
- [只读设备构建](https://github.com/yann359/WorldWallet/actions/runs/50044096319) 编译通过。Windows 复核 GitHub 归档摘要、内部校验文件、未签名 arm64 结构、原包标识、SQLite 检查代码及无独立扩展。WorldWallet-v0.6.1-read-only.ipa 沿用 build 8，1,707,036 字节，SHA-256 为 8d51cc86c665047f032327fcb4d0c93f609e6d28b46b04372034c224cc5631f4。仅为分支验证产物，未发布该包，未修改历史安装包。
- [iOS 26.5 模拟器](https://github.com/yann359/WorldWallet/actions/runs/50044088505) 复核旧版写入、强制退出、独立只读版本读取、正常候选覆盖重开、故障只读场景。旧库读取前后主文件、WAL、SHM 逐字节一致。缺库和截断 WAL 会被拒绝，后台及两种快捷动作没有取得写权限。正常候选覆盖后的余额、收支、转账、费用、来源和定投关联通过校验，异常费率场景重试前后 13 张业务表一致。另通过 43 项单元与持久化、7 项 UI 测试。全部使用虚构账本。
- [iOS 27.1 升级测试](https://github.com/yann359/WorldWallet/actions/runs/50233010476) 在同一提交完成旧版写入、异常退出、独立只读包检查、覆盖对账和故障核对。原库与 WAL、SHM 逐字节未变，13 张业务表一致。43 项单元与持久化及前 7 项 UI（含只读页）通过。运行最后一项系统快捷记账测试时达到 40 分钟上限，工作流取消，不记作整轮通过。
- [iOS 27.1 常规复测](https://github.com/yann359/WorldWallet/actions/runs/50238993388) 保持同一提交，关闭已单独验证的升级步骤。43 项单元与持久化、8 项 UI 全部通过，包括系统快捷记账与后台切换。两次运行均为模拟器，不能替代 iOS 27.3 Beta 真机验证。该轮测试时尚未连接故障手机，不能把临时只读包作为已经验证的覆盖安装包。

### 2026-12-18 · 重签后 SwiftData 自动位置核查

- **只读真机检查**。确认已装版本为 v0.6.1（build 8），普通包名与仓库一致，重签前项目中的主可执行文件摘要与正式包相符。项目内容不能代替已安装签名的核验。系统当前可用空间充足。普通容器未见默认主库或日志文件，未从现有崩溃报告取得启动异常链。未打开真实账本、未启动主程序、未做覆盖安装。
- **关键线索**。签名权限与未签名源项目有差异，系统映射了共享容器，其他应用也可能访问该组。[SwiftData automatic](https://developer.apple.com/documentation/swiftdata/modelconfiguration/groupcontainer-swift.struct/automatic) 可使用主应用组作为持久化根目录。原版打开时使用自动配置。普通目录为空不能据此判断数据丢失。缺少共享容器中文件组的直接证据，也不能据此认定同名数据库冲突、换签、损坏或某项系统缺陷是根因。当前设备未提供共享容器文件服务。未改设备安全设置或绕过访问限制。没有将设备标识、签名权限原文、实际组标识、路径、日志或账务数据放入仓库。
- **收回上一只读包作为该场景的候选**。1ae93c2 把普通目录限制也用于只读版本，可能误拒原版本自动选中的已有组库。[791646a](https://github.com/yann359/WorldWallet/commit/791646a) 仅修正隔离只读版本。仍只接受旧配置本身返回的 default.store，不枚举组、不另指定路径、不通过新库兜底。若私有库与另一位置的库同时存在，或私有目录残留孤立的伴随文件，停止读取。临时副本需具备当前 V3 的 13 张模型表及两张元数据表，之后仍须通过 SQLite、SwiftData 和账务校验。表名只能初筛，不能证明库的归属或最近交易完整。早期结构也可能被保守拒绝，禁止据此修库。普通可写版本仍保留原位置限制，未获准写入共享库。
- **验证**。[iOS 27.1 模拟器](https://github.com/yann359/WorldWallet/actions/runs/50247002474) 完成 v0.6.1 写入、强制结束、只读打开、覆盖对账、异常费率场景和 43 项单元与持久化、8 项界面测试。新增模拟不同自动位置、缺库、两库并存及无关 SQLite 库的检查。只读启动后主库和 WAL、SHM 逐字节一致，异常状态下重试及快捷和后台调用前后 13 张模型表一致。测试以临时路径模拟不同位置，未复现第三方签名或真机应用组权限。
- [新只读构建](https://github.com/yann359/WorldWallet/actions/runs/50247008154) 仍为 0.6.1 build 8，未签名 arm64，1,707,680 字节。Windows 已验证归档、内部校验文件、IPA 包结构和 SHA-256（9c00b65455dab3b8d1f37b9500bf533c0c50eeb704d9b0c11df2a3f662bb1611）。同名旧验证包与新包不能混用。未创建标签或发布 v0.6.2。

- **签名核对暂停**。只读 IPA 已作为单独文件传入签名工具，读回摘要与 791646a 构建一致。现场入口提示安装或替换项目，已停止。未替换项目、未安装，独立目录没有新签名产物。原安装的签名应用标识与常规包名并不按预期对应，不能只凭相同包名、团队或组判定可覆盖。即使日后获得单独导出的成品，也须核对代码、最终签名权限和描述文件。文件传输校验不证明账本可读或签名兼容。复查时主程序未运行，共享容器文件服务仍不可用。

- **本地筛选提取**。确认文件菜单未提供独立签名导出入口，未使用签名并安装、直接安装或导入替换。经授权尝试系统 USB 备份通道，首次遇到设备锁定。解锁确认后系统在传输前返回 MBErrorDomain 105，电脑接收空间预检未通过。两次仅产生初始化元数据，未取得 Manifest.db、数据库或伴随文件。此错误发生在排查阶段，不能据此推断手机曾因空间不足开库失败。筛选提取不具备完整设备恢复能力。仅在本地用虚构输入验证文件筛选、跳过无关内容及停止条件，未完成真实账本校验。

- **USB 中断**。随后改用受限流式接收，以接收端流量上限回应预检，限制保留的传输内容总计 4 GiB 并检查本机剩余空间。两次均中途断开，后一次观察到 USB 设备重新接入。没有匹配的主库、WAL、SHM 或完整索引，不能将未完成的筛选结果用于还原或推断真实库已丢失。尚未确定中断源于线缆、接口还是设备连接状态。使用虚构索引与无关 SQLite 文件复核，诊断拒绝将其作为账本。

- **换接口后的不完整快照**。再次筛选在约 92% 时断开，已接收到临时索引及一个候选文件。保留本机接收原件并在受限目录单独记录 SHA-256，核对工作副本及检查前后摘要。未直接打开接收原件。索引副本结构检查通过，候选文件标识与当前签名映射的主组及默认文件相符。索引未列出对应 WAL、SHM，未发现另一个可核验的私有账本。接收文件大于临时索引标注的大小，缺少源摘要，传输没有完成。不能确认快照时点、手机日志是否齐全或原件与导出件一致。此结果不可用于还原。
- **关键发现及限制**。仅在独立副本检查 SQLite 和模型元数据，未读取无关应用的业务行。候选文件为 WAL 模式，数据库页对齐，SQLite 完整性及声明外键检查通过。执行 791646a 只读版的同一条表检查 SQL，仅匹配两张框架元数据表，13 张账务表均未匹配。模型版本哈希中存在其他实体，没有匹配到任何 World Wallet 模型名。由此确认该副本不能作为已知 V1、V2、V3 账本读取。若真机启动选择了同一内容，共享目录的同名库与预期模型不相容是当前首要线索。仍没有故障发生时的错误链和完整现场文件组，不能断定数据被覆盖或丢失，也未确认具体写入方。
- **停止部署**。只读分支会在上述结构检查拒绝该副本，未在手机安装。无从使用这份文件验证历史钱包、余额、收支、转账、费用、定投、费率或汇率。保留现有安装与项目，优先核实故障前是否有独立可用的副本、自动备份或旧签名容器线索。不得将同名异构文件改名、删除、补表、迁移或替换。没有上传索引、数据文件、用户标识或任何业务字段。未升级版本或发布。

### 原账本恢复的保全及发布条件（历史方案，已暂停）

1. 已核对当前安装版本及现有签名元数据。上一个可用版本、重签历史及故障前操作尚未确认。尚无已确认可用的历史备份或容器导出件，按设备仅存一份处理。仍缺故障错误链、文件保护状态、故障当时的容量和锁信息。iOS 27.3 Beta 兼容性待查，未判定为系统问题。保持原安装，暂停自动写入，勿卸载、重签、覆盖安装或恢复旧包。当前不要求手动整机备份。未核验实际签名和设备容器身份前不向真实设备部署。
2. 在设备所有者控制的离线环境中，确保所有写入端停止后，保全原容器和同一时点主库、WAL、SHM 及其他伴随文件，逐一比对摘要，保留不可变原件。不得直接对原件执行 SQLite 打开、检查点、修复或迁移。复制完整文件集到独立工作副本，先做完整性、外键与 SwiftData 打开检查，再按币种、钱包和关联标识逐项核对期初、收支、转账、手续费、定投、期次和余额。参见 [SQLite WAL 说明](https://www.sqlite.org/wal.html#the_wal_file)。
3. 需要取得脱敏的失败阶段与系统错误码，在隔离副本重现并验证对应修复。另用匹配签名的受控设备验证覆盖升级、解锁、冷启动、后台恢复、系统快捷动作、定投并发、异常退出和回滚预案。原始账本与签名信息不得进入仓库或 CI。证据不足时保留原安装、历史包和分支，暂缓升版发布。没有生成宣传截图、品牌图或录屏。

## v0.6.1 · 快捷记账金额校验（build 8，已正式发布）

- [GitHub 最新公开版](https://github.com/yann359/WorldWallet/releases/tag/v0.6.1) 对应 [49a2b35](https://github.com/yann359/WorldWallet/commit/49a2b35)。[主分支 CI](https://github.com/yann359/WorldWallet/actions/runs/49096258147) 与 [轻量标签发布](https://github.com/yann359/WorldWallet/actions/runs/49096266018) 通过。Windows 检查 73 个历史修订，未命中配置的风险规则。公开下载的 IPA、SHA-256、清单已复核，版本、build、源码、arm64 包结构和动作参数校验通过。未签名 IPA 为 1,646,080 字节，SHA-256 为 `9e15198f2a8789028ad38f88d16b1085c6999ff171f66699c4475573f2cc874c`。发布前后 7 个历史版本的 35 个附件名称与摘要保持一致。

- 原因：v0.4.1 的 4f312c2 把本金、到账和手续费改成系统 Double 参数。此前将传入值按最短十进制文本还原后直接检查小数位，未识别数值转换产生的相邻浮点值。只增加回归测试的 [5496317 对照运行](https://github.com/yann359/WorldWallet/actions/runs/49092214310) 在 iOS 27.1 实测 NSDecimalNumber 的 4.56 变成 4.5600000000000005，触发 invalidAmount。18.99 元按 1899 × 0.01 转换得到 18.990000000000002，也会被旧路径拒绝。未采集用户手机的实际返回值。汇率预取发生在主金额校验之后，币种精度规则未变。
- 修复：仅在快捷动作边界处理。合法数值直接保留。若超精度，只检查相邻一个浮点值，要求其满足实际钱包精度、最小货币单位数小于 10 的 15 次方，且用十进制桥接或按位缩放能精确重现传入值。其他情况拒绝。交易钱包、转入钱包及付费钱包分别校验。普通收支的空白可选费率不启用手续费。保留必填金额、实际手续费确认、请求 UUID 去重和单次保存，无数据库迁移、界面或汇率改动。
- [25179b4](https://github.com/yann359/WorldWallet/commit/25179b4) 在 [iOS 17.5](https://github.com/yann359/WorldWallet/actions/runs/49092652634) 和 [iOS 26.5 轻量演练](https://github.com/yann359/WorldWallet/actions/runs/49092648234) 各通过 36 项单元与持久化及 6 项 UI 测试。用隔离账本测试手动保存、固定参数和模拟弹窗数值回传。CNY 0.01、0.1、1、10、12.34、18.99、20.20、100、999.99，覆盖点号和逗号地区、收入、支出、跨币种转账、到账、手续费及 JPY、TRY、USD、HKD、TWD 精度。验证空白、取消、零、负数、超精度、重复请求和重开后的记录、余额与原币收支，未产生重复或部分写入。
- [iOS 27.1](https://github.com/yann359/WorldWallet/actions/runs/49094319802) 同一提交通过 36 项单元与持久化及 7 项 UI 测试。原 NSDecimalNumber 失败用例通过。通过 AppIntentsTesting 实际分发快捷记账数值 18.99、直接记支出数值 2.50 和旧式文本 12.34，核对可见账单及小数金额。此项未在真机数字弹窗中点按「完成」。
- Windows 本地完成独立数值对照（299,997 组分值输入及 99,999 组千分位检查）、版本、文档链接和轻量计划检查。候选 IPA 构建、SHA-256 和清单通过。两个公开分享模板没有预填金额。比对 v0.6.0 包内定义，快捷记账 14 项及直接记支出 6 项参数保持一致，可解析输入类型集合相同。未生成截图、品牌图或视频，沿用 v0.6.0 素材。
- 未使用真实账本。仍需在原签名的 iPhone 上核对用户原指令的数字弹窗、旧版文本变量和第三方重签环境。无请求标识时独立启动仍是新付款，自动化重试同一付款请复用 UUID。

## v0.6.0 · 账单中心（build 7，已正式发布）

- [正式版 v0.6.0](https://github.com/yann359/WorldWallet/releases/tag/v0.6.0) 来自 [84a92d7](https://github.com/yann359/WorldWallet/commit/84a92d7)。[主分支 CI](https://github.com/yann359/WorldWallet/actions/runs/49076856357) 和 [轻量标签发布](https://github.com/yann359/WorldWallet/actions/runs/49076863433) 均通过。GitHub 最新公开版本已确认。Windows 从公开链接下载 IPA、SHA-256、清单，校验文件集、大小、签名状态、版本、build、源码及摘要通过。未签名 IPA 为 1,640,829 字节，SHA-256 为 `c30db20e3848a5cf43823f33db915e88fe6746fa76a361ae19c7a4119d0a6ed3`。发布前后 6 个历史版本的 32 个附件名称及摘要一致。

- 账单标签直接呈现明细、总览和表格。移除设置页的冗余入口及旧账单列表、筛选与统计路径。保留计算器预填和新增流程。按本地日期与原币汇总，内部转账不计收支，关联手续费单独计入。未修改持久化模型或历史数据。
- 默认全部日期、时间倒序。明细使用有效备注、真实分类图标、原币带方向金额、钱包路径、时间及来源。无可用分类时使用未分类，不推断商户。时间排序分天小计，金额排序跨日排列。日期、搜索、类型、筛选与排序共用同一份后台计算结果。缺少历史汇率时提示部分合计，原币收支仍保留。按币种分析移至总览折叠区。
- Windows 本地通过版本、轻量计划、Git 差异、公开历史扫描、双语 README 引用检查。复核候选附件摘要、IPA 结构、版本、build、源码提交、SHA-256 及发布清单通过。本机无 Xcode，编译和模拟器测试在 GitHub Runner 执行。
- 应用与测试提交 [ddc75a7](https://github.com/yann359/WorldWallet/commit/ddc75a7)。[iOS 26.5 轻量演练](https://github.com/yann359/WorldWallet/actions/runs/49075213566)通过 33 项单元与持久化、6 项 UI、导出校验、定向截图、设备构建和候选包验证。[iOS 17.5](https://github.com/yann359/WorldWallet/actions/runs/49075231122)通过 33 项单元与持久化及 6 项 UI。[iOS 27.1](https://github.com/yann359/WorldWallet/actions/runs/49075239320)通过 33 项单元与持久化及 7 项 UI，含系统快捷记账。
- 覆盖混合原币与手续费、缺失历史汇率、分类及备注回退、一万笔报表与取消、筛选与图表下钻、详情返回、计算器预填和导出。仅更新演练中的中文浅色 09 明细、13 设置、18 总览、19 表格，已目检。其余截图、品牌图和视频沿用 v0.5.0，旧素材可能显示原导航。
- 尚无真机覆盖升级、超长列表滚动帧率和末行可点性实测。未重新采集深色或大字号截图。后续用隔离账本在小屏设备复核以上场景。

## 2026-12-12 · 后续默认轻量发布

- 保留 AGENTS.md 原规范，追加第 16 至 19 条。普通版本标签默认执行安全审计、版本与文档检查、原有完整自动化测试、按需截图、设备构建和发布复核。仅在用户明确要求后启用完整素材。未改变 App 运行逻辑、版本或旧标签。
- 轻量附件为 IPA、SHA-256、清单，发布说明链接至仓库保留的上版预览。按改动自动选择界面，分支可精确指定截图编号。详见[发布清单](docs/releasing.md)。v0.5.0 的正式标签在本次流程变更之前已推送，沿用原流程。
- Windows 通过两种计划输出、Bash 语法、无界面变动零截图、指定单页、非法编号、轻量清单校验和异常拒绝测试。缺失完整素材、提交不一致、模式不一致和 IPA 被篡改均会失败。
- [e61ee90 轻量演练](https://github.com/yann359/WorldWallet/actions/runs/49066864954)通过。GitHub Runner 执行 32 项单元与持久化、6 项 UI 测试和单页验证。按本轮汇率界面指定 07，实测素材附件只有一张 1320 × 2868 中文浅色 07-exchange.png，没有品牌图或录屏。候选包只有 IPA、SHA-256、清单和发布说明。Windows 校验这两个附件的 GitHub 摘要、文件集和轻量清单通过。分支演练跳过公开发布，没有创建新版本或改写 v0.5.0。首次正式轻量标签已在 v0.6.0 验证。完整发布开关尚未在线发布验证。

## v0.5.0 · 全球法币换算（build 6，已正式发布）

### 正式版与公开校验

[v0.5.0](https://github.com/yann359/WorldWallet/releases/tag/v0.5.0) 已设为最新版本。标签指向 419a533a6cc7723ad5ff92948c61b8a8bfca206a。[主分支 CI](https://github.com/yann359/WorldWallet/actions/runs/49063969357) 的 32 项单元与持久化、6 项 UI 测试全部通过。[正式发布](https://github.com/yann359/WorldWallet/actions/runs/49064027498) 的五个任务全部成功。

[未签名 iPhone IPA](https://github.com/yann359/WorldWallet/releases/download/v0.5.0/WorldWallet-v0.5.0.ipa) · [SHA-256](https://github.com/yann359/WorldWallet/releases/download/v0.5.0/WorldWallet-v0.5.0.ipa.sha256) · [发布清单](https://github.com/yann359/WorldWallet/releases/download/v0.5.0/release-manifest.json)

Windows 自动校验公开下载的六个附件。IPA 为 1,665,407 字节，SHA-256 为 201aca03e5e497c7c0801ea2c0bf9264785d220c33492237aa22faaf924fbc21。版本、构建号、标签提交、arm64、快捷动作和摘要均通过。素材包包含 76 张截图与 9 张品牌图，两个视频完整解码并与压缩包内文件一致。v0.1.0 至 v0.4.1 共五个历史版本的附件名和全部摘要与发布前一致。

### 实现与测试记录

- 2026-12-12（本地）· Frankfurter V2 按 UTC 日期分表，Exchange API 补缺，155 个法币代码白名单。交易金额、已确认汇率、SwiftData V3 模型及定投规则不变。换算和估值共用同源同日的 USD 交叉报价，旧 EUR 缓存仍可读取。刷新按当前货币对判断，保留不被新表覆盖的旧报价。[实现与边界](docs/exchange.md)
- Windows 实测 UTC 2026-12-13，主源覆盖 154 个代码（缺 VED），备用覆盖 155 个。运行 Scripts/check_exchange.py，23,870 个跨币种方向都能计算且正反汇率乘积符合十进制精度。TWD、HKD、TRY、EGP、VND 与 CNY 使用 12 月 13 日主源，MOP 与 CNY 使用 12 月 12 日备用源。仅代表该次公开报价。版本检查、双语 README 链接检查通过，a8b9777 的 61 个历史提交在本地未匹配审计规则。
- 交叉核对后收紧备用规则。SYP 旧面额风险、KPW 来源差异过大，两行均从备用表排除，主源离线且无缓存时不估价。按 ISO 4217 修订 170，主源缺 VED 时可用同一新面额的当日 VES 报价。复测主源覆盖 154 种法币、155 个代码，备用保留 153 个代码，全部 23,870 个跨代码方向通过。Windows 已检查 3ac830e 早期设备 IPA 的 arm64、版本、App Intents 与接口地址，此包未发布。
- [a8b9777 · iOS 17.5](https://github.com/yann359/WorldWallet/actions/runs/49059002525) 的 31 项单元与持久化测试通过。新 UI 用例未找到系统收起的搜索框，改为在专用内存测试启动参数中收藏 TWD，仍逐项点按选择、键盘和交换按钮并检查结果。3ac830e 的演练在备用报价复核后主动取消，由新候选替代。
- Windows 没有 Xcode。上个文档提交 493fdcb 的 CI 在余额键盘输入后读到 0.，本轮在每次点按后等待读值，保留原断言。

- a8b9777 的 [iOS 27.1](https://github.com/yann359/WorldWallet/actions/runs/49059007100) 同样在搜索框定位失败，f8be567 的演练已由修正测试的候选取代。[0bd6de8 首次 iOS 17.5 运行](https://github.com/yann359/WorldWallet/actions/runs/49060127871)因 Xcode 找不到 Runner 刚创建的模拟器，在编译前终止。
- 0bd6de8 在 [iOS 17.5](https://github.com/yann359/WorldWallet/actions/runs/49060808287) 与 [iOS 27.1](https://github.com/yann359/WorldWallet/actions/runs/49060812211) 分别通过 32 项单元与持久化、6 / 7 项 UI 测试。内存账本实际点按 TWD 收藏、输入数字、交换方向，检查 1 和 10 的换算及反向结果。覆盖主源异常与缺行、异日不可混算、未来和过期报价、缓存重开和清空、同价刷新、自动复用、原交易和已确认汇率、155 × 155 组合、历史迁移和定投。iOS 27.1 的系统快捷记账及看板回显通过。
- 本地核对 0bd6de8 候选 IPA 的版本、构建号、arm64、SHA-256、V2 与两个备用地址。与 v0.4.1 对比，忽略可解析类型集合及键值元数据的顺序后，两个快捷动作定义相同。真机侧载升级、弱网恢复、区域键盘和辅助功能仍待实测。模拟器 UI 测试使用隔离的示例报价，线上数据覆盖由独立脚本验证。

- [0bd6de8 正式发布演练](https://github.com/yann359/WorldWallet/actions/runs/49060132277)通过。iOS 26.5 SDK 下 32 项单元与持久化、6 项 UI 测试通过。Windows 下载候选包，验证 SHA-256、提交、版本、IPA、76 张 1320 × 2868 截图、9 张品牌图及压缩包完整性。两段 MP4 完整解码通过，约 71 秒和 184 秒，抽看了关键帧及四组钱包和汇率界面。仓库更新 02 和 07 截图、五张关联品牌图和预览视频，其余沿用图库已有来源。正式附件由标签重新生成。

## v0.4.1 · 金额键盘（build 5，已正式发布）

### 2026-12-11 · 正式发布与下载验证

[v0.4.1 正式版](https://github.com/yann359/WorldWallet/releases/tag/v0.4.1)已设为最新版本。标签对应 bee99fe2d9d521fe65a556139a9873e764ab6e7f，[主分支 CI](https://github.com/yann359/WorldWallet/actions/runs/48733336429) 和[正式发布](https://github.com/yann359/WorldWallet/actions/runs/48733343646)均通过。

[iPhone IPA](https://github.com/yann359/WorldWallet/releases/download/v0.4.1/WorldWallet-v0.4.1.ipa) · [SHA-256](https://github.com/yann359/WorldWallet/releases/download/v0.4.1/WorldWallet-v0.4.1.ipa.sha256) · [清单](https://github.com/yann359/WorldWallet/releases/download/v0.4.1/release-manifest.json) · [全部截图与素材](https://github.com/yann359/WorldWallet/releases/download/v0.4.1/WorldWallet-v0.4.1-showcase.zip) · [精简录屏](https://github.com/yann359/WorldWallet/releases/download/v0.4.1/WorldWallet-v0.4.1-quick.mp4) · [完整录屏](https://github.com/yann359/WorldWallet/releases/download/v0.4.1/WorldWallet-v0.4.1-full.mp4)

- Windows 本地从公开地址下载 6 个附件，核对 GitHub 摘要、发布清单、标签、版本号与构建号。未签名 IPA 为 1,618,237 字节，SHA-256 为 06cdad1b43311778e87b776a3e59a07c7f0804badebfca0e24529db8078b89b6。正式包通过 arm64 结构和两项快捷动作参数兼容性检查。
- 76 张 1320 × 2868 截图与 9 张品牌图齐全。核对中英文及深浅色的余额键盘截图，两段 MP4 完整解码通过并与素材包内视频一致。v0.1.0 至 v0.4.0 四个历史版本的附件数量及各自 IPA 校验值均未变。

### 修改范围与测试证据

- 钱包初始余额与记一笔共用系统小数键盘，聚焦余额时支持切换正负号。快捷记账、直接记支出、跨币种实际到账与实际手续费改用系统数值参数，转回十进制文本后沿用原有金额校验。钱包、分类、备注、账本结构和记账规则不变。
- 已审查换算、记账、转入、定投、手续费、费率与财务看板金额范围。App 内所有独立金额输入框均使用小数键盘。阶梯费率需输入冒号与换行，保留多行文本输入。快捷指令中的手续费换算汇率保留原有高精度文本参数。
- Windows 对比 [4f312c2 候选 IPA](https://github.com/yann359/WorldWallet/actions/runs/48726785511) 与 v0.4.0 正式包。两项动作标识、后台模式、参数名和次序、可选状态一致。4 个数值参数的可解析类型仍含文本。共享的 iCloud 链接不变。新数值来自系统 Double，使用最短十进制表示送入原校验器，超大数值受系统数值精度限制。
- 4f312c2 在 [iOS 17.5](https://github.com/yann359/WorldWallet/actions/runs/48726785543) 和 [iOS 27.1](https://github.com/yann359/WorldWallet/actions/runs/48726785536) 模拟器分别通过 33 / 34 项测试（28 项单元与持久化，5 / 6 项 UI）。实际点按余额小数键盘，检查数字排列、0.29 输入和正负切换。覆盖小数精度、非法金额、零手续费数值、JPY 精度、取消与重复请求。iOS 27.1 使用 App Intents 测试接口传入 2.50，并在账单与财务看板中找到新记录。该测试预填数值，未展示系统询问金额的弹窗。
- [ea5e315 发布演练](https://github.com/yann359/WorldWallet/actions/runs/48727215209)使用 iOS 26.5 SDK，通过 28 项单元及持久化测试、5 项 UI 测试。Windows 本地核对 IPA、App Intents、构建号、摘要、76 张 PNG 和 9 张品牌图清单，并解码两段 MP4。新增钱包的中英文、深浅色四张截图均可见三列数字与小数点。仓库替换 03-add-wallet 四图，未受影响的截图、视频和品牌图沿用 v0.4.0 演练 48709724528。正式附件由版本标签生成。
- 快捷指令系统弹窗的最终键位由 iOS 控制。需在真机检查中文输入法、原有分享指令与已固定金额的个人指令。

## v0.4.0 · 财务看板（build 4，已正式发布）

### 2026-12-11 · 发布与公开下载复核

[v0.4.0](https://github.com/yann359/WorldWallet/releases/tag/v0.4.0) 已发布，标签对应提交 `bd9a5a0f72cbeb910b108fe2ba9ecf7ce444db04`。[正式发布](https://github.com/yann359/WorldWallet/actions/runs/48715533017)的 5 个任务均成功。v0.1.0、v0.2.0、v0.3.0 各自保留 2、6、6 个公开附件，三个历史 IPA 的 SHA-256 均与发布前一致。

[iPhone IPA](https://github.com/yann359/WorldWallet/releases/download/v0.4.0/WorldWallet-v0.4.0.ipa) · [SHA-256](https://github.com/yann359/WorldWallet/releases/download/v0.4.0/WorldWallet-v0.4.0.ipa.sha256) · [清单](https://github.com/yann359/WorldWallet/releases/download/v0.4.0/release-manifest.json) · [截图与素材](https://github.com/yann359/WorldWallet/releases/download/v0.4.0/WorldWallet-v0.4.0-showcase.zip) · [精简录屏](https://github.com/yann359/WorldWallet/releases/download/v0.4.0/WorldWallet-v0.4.0-quick.mp4) · [完整录屏](https://github.com/yann359/WorldWallet/releases/download/v0.4.0/WorldWallet-v0.4.0-full.mp4)

- Windows 本地通过公开链接独立下载全部 6 个附件，逐项核对 GitHub 摘要、发布清单和标签提交。正式 IPA 为 1,611,672 字节，SHA-256 为 `44ed1ae744fd3e398c9abd38dba68d1dfa7bcb9414eb1182a1c4d612b4f6f3c2`。arm64 与 App Intents 元数据检查通过。此安装包未签名。
- 素材包完整，含中英文、深浅色共 76 张 1320 × 2868 截图和 9 张品牌图。两段录屏约 66 秒和 185 秒，完整解码成功，与包内视频逐字节一致。抽看了总览、设置、表格及录屏关键帧。
- 发布提交的[主分支 CI](https://github.com/yann359/WorldWallet/actions/runs/48715523427) 与 [iOS 17.5](https://github.com/yann359/WorldWallet/actions/runs/48717141544) 各通过 27 项单元及持久化测试、4 项界面测试。iOS 17.5 模拟器的明细按钮点击由 XCTest 自动重试一次成功。正式标签构建中，万笔聚合及排序单次为 0.112 秒。
- [iOS 27.1 兼容性测试](https://github.com/yann359/WorldWallet/actions/runs/48717148864)首次在调用快捷指令时报告系统未找到已启动的应用，构建日志确认已写入 App Intents 元数据。其余 31 项通过。[同一提交复测](https://github.com/yann359/WorldWallet/actions/runs/48717148864/job/149762932940)时 32 项全部通过，包含直接支出写入、账单与看板回显。首次原因尚未确定，保留真机验证项。

### 实现与回归记录

设置页新增独立入口，底部导航保持不变。按同一组条件生成总览、明细、表格和导出。统计使用账本现有索引的只读值，在后台按版本计算。取消旧请求，提交前再次核对账本版本、基准币种与筛选条件。手续费按随转账扣款及独立支出两种形式处理。详见[统计口径和回退方案](docs/dashboard.md)。

SwiftData V3 只新增来源和历史折算元数据。V1、V2 模型保持原定义，新增记录与交易同一次保存。旧记录缺少可验证来源时标记「来源未记录」。未找到有效折算依据时保留明细并提示部分合计。

- [iOS 17.5 首轮回归](https://github.com/yann359/WorldWallet/actions/runs/48700275409) · c13a59f 通过 25 项单元及持久化测试、2 项原有 UI 测试。含 V1 和 V2 隔离磁盘升级、快捷指令重开、手续费与旧数据对账。一万笔虚构记录的聚合及金额排序单次耗时 0.177 秒。该轮未包含新页面与导出。
- 2026-12-11 · d5c44dd 在 [iOS 17.5](https://github.com/yann359/WorldWallet/actions/runs/48708977122) 和 [iOS 27](https://github.com/yann359/WorldWallet/actions/runs/48708971977) 分别通过 27 项单元及持久化测试和 4 / 5 项 UI 测试。覆盖空账本、日期与组合筛选、历史折算、转账与手续费、明细与表格、交易详情、趋势和分类下钻、搜索重置、导出按钮可点击性。iOS 27 还通过 App Intents 测试接口调用直接支出，并在看板读到新账单。
- 导出测试使用虚构账单，独立解析 CSV 与 XLSX，验证转义、数值、公式防护与工作表结构，PDF 用 PDFKit 回读。修复了导出按钮在部分尺寸下超出可见范围的问题。一万笔记录的聚合及金额排序在上述两个模拟器单次分别耗时 0.161 秒、0.139 秒，不含数据库打开、视图渲染和文件导出。
- [发布演练](https://github.com/yann359/WorldWallet/actions/runs/48709724528) · 7166ed9 调整中英文标签与原币金额精度后，iOS 26.5 SDK 下 27 项单元及持久化测试、4 项 UI 测试、四组截图及两段录屏通过。Windows 本地复核候选包来源、IPA 结构、SHA-256、76 张截图清单与压缩包完整性，抽看中英文深浅色界面与两段视频。仓库图库使用该次演练，正式附件由标签重新构建。
- 真机侧载升级、ProMotion 帧率、实际触觉、系统分享后在 Numbers 中打开文件仍待验证。建议先保留可还原的升级前备份及原签名身份。既有快捷指令的真机记录对应 v0.3.0。

## v0.3.0 · 快捷记账（build 3）

### 正式发布 · 2026-12-10 发布，2026-12-11 复核

**v0.3.0 已公开。** 正式标签指向 `d2708c1801d82a446b4ee89d50d243aa3622dee4`。[主分支 iOS CI](https://github.com/yann359/WorldWallet/actions/runs/48505043043) 和[正式发布的全部 5 个任务](https://github.com/yann359/WorldWallet/actions/runs/48505065292) 均一次通过。发布流程已从公开地址下载并校验全部 6 个附件。

[正式 Release](https://github.com/yann359/WorldWallet/releases/tag/v0.3.0) · [iPhone IPA](https://github.com/yann359/WorldWallet/releases/download/v0.3.0/WorldWallet-v0.3.0.ipa) · [SHA-256](https://github.com/yann359/WorldWallet/releases/download/v0.3.0/WorldWallet-v0.3.0.ipa.sha256) · [发布清单](https://github.com/yann359/WorldWallet/releases/download/v0.3.0/release-manifest.json) · [截图与完整素材](https://github.com/yann359/WorldWallet/releases/download/v0.3.0/WorldWallet-v0.3.0-showcase.zip) · [精简录屏](https://github.com/yann359/WorldWallet/releases/download/v0.3.0/WorldWallet-v0.3.0-quick.mp4) · [完整录屏](https://github.com/yann359/WorldWallet/releases/download/v0.3.0/WorldWallet-v0.3.0-full.mp4)

- 正式 IPA 为 1,085,399 字节，SHA-256 为 `a6ed0d7a2eb92a90a5a936c7b1a0096de08d8e9dc90fdd18b72311c1a6fbc195`。公开下载与正式标签构建产物一致。安装到 iPhone 前需使用有效凭据重新签名。
- Windows 从公开地址独立下载了 6 个附件。发布清单中的版本、构建号、源码提交、文件大小与 SHA-256 均匹配，IPA 通过 arm64 和 App Intents 元数据检查。素材包通过 ZIP 完整性检查，含中英文、深浅色共 68 张截图和 9 张品牌图。两段 H.264 录屏均完整解码通过，精简版约 74 秒、完整版约 192 秒，与包内对应文件逐字节一致。
- 仓库预览与品牌图来自[最终演练](https://github.com/yann359/WorldWallet/actions/runs/48497822099)，提交 `58b8a0e` 记录了素材和来源。Release 素材由正式标签单独生成。此次收尾只同步展示素材和项目记录，未重新构建或改动标签。
- [v0.2.0](https://github.com/yann359/WorldWallet/releases/tag/v0.2.0) 的 6 个附件和 [v0.1.0](https://github.com/yann359/WorldWallet/releases/tag/v0.1.0) 的 2 个附件均保留。GitHub 公布的两份历史 IPA 的 SHA-256 与原发布记录一致。

### 实现与验证范围

在主 App target 注册「快捷记账」和「直接记支出」。App Intents、SwiftUI 和后台定投使用同一个主执行器账本实例；冷启动按原有路径打开本机 SwiftData。系统实体按钱包与分类标识查询，提交前复核币种、类型及可用性。默认支出钱包只保存本机偏好标识。持久化 schema 仍为 V2。

金额、手续费快照、实际到账、投资钱包与统计沿用 `saveEntry`。最后一次取消检查后同步提交；自动化可用同一请求 UUID 重试，已存在的账单会被拒绝。同金额的独立付款允许连续登记。手动交易类型为支出、收入和转账，当前没有独立还款服务。

Windows 已核对项目版本、目标归属与资源。候选版真机已验证操作按钮记账和「快捷记账」导入确认页。导入副本实际记账、「直接记支出」链接的真机导入、其他系统入口及触觉仍待验证。[真机步骤](docs/shortcuts.md)

候选提交 755c979 完成 26 系列模拟器发布演练、设备 IPA 与双语素材采集。Windows 独立下载该候选 IPA，核对 SHA-256、两项可发现的后台动作、钱包和分类查询及中英文系统资源。已复核两页设置在四种外观与语言组合下的截图。v0.3.0 素材来源与复用范围见图库说明。[演练](https://github.com/yann359/WorldWallet/actions/runs/48266087313)

### 2026-12-10 候选版验证

| 环境 | 实测结果 |
| --- | --- |
| Windows | 独立下载并校验候选 IPA、ZIP CRC、arm64、版本与 SHA-256。两个动作均可发现、后台模式、关闭前台启动；包内有动态实体查询。设备包为 1,082,035 字节，SHA-256 为 `ebc58bf8dbbda2a1a84f6140710b2eea39c2345f85578ff470c5b4563732d3af`。 |
| iOS 17.5 模拟器 | c635a0d 完整回归通过。旧版 Xcode 的类型推断问题已修复；V1 磁盘测试先注册虚构对象，再关联和迁移。原余额对账、连续记账、重复标识、取消、跨币种、无效精度及界面测试通过。[测试记录](https://github.com/yann359/WorldWallet/actions/runs/48440368220) |
| iOS 26 系列模拟器及设备 Release 编译 | c635a0d 发布演练通过，包含 IPA、回归、68 张截图、精简和完整录屏、候选清单。正式标签步骤按分支演练规则跳过。[演练](https://github.com/yann359/WorldWallet/actions/runs/48440372654) · [候选 IPA 和校验文件](https://github.com/yann359/WorldWallet/actions/runs/48440372654/artifacts/16350774220) |
| iOS 27.1 模拟器 | f391ebb 的 21 项核心与持久化测试和 2 项原有 UI 测试通过。新增后台端到端测试失败：启动系统设置后，XCTest 在调用动作**之前**仍报告 World Wallet 位于前台，测试提前结束。另一次系统桥接运行能写入虚构支出并在账单页找到它，但未能断言后台状态。该运行环境也未安装系统快捷指令 App。由此无法确定付款界面上运行指令时的真实表现。[后台前置条件](https://github.com/yann359/WorldWallet/actions/runs/48441418594) · [桥接写入与账单回显](https://github.com/yann359/WorldWallet/actions/runs/48438870810) |
| 签名 iPhone | 用户从候选 ZIP 解压 IPA，通过 LCSign 侧载并验证操作按钮。长按后保留原 App，系统弹窗完成输入，账本仅新增一笔。设备型号、系统小版本、余额金额和冷启动步骤未记录。轻点背面、Siri、控制中心、锁屏和触觉仍待实测。iCloud 导入验证见下文。 |

模拟器测试集中验证 App Intents 系统调用与账单可见性。操作按钮的前台表现使用上表的侧载真机证据。两条 iCloud 分享链接由侧载 iPhone 生成。Windows 无需登录即可访问分享页并下载工作流，两份都只包含正确的 World Wallet 动作及系统元数据。不同签名团队和包名下的导入运行待实测。 用户在 iPhone 从聊天打开第一条 HTTPS 分享链接时看到「iCloud 找不到该网页」。之后使用同一个链接，以中文 iPhone 请求标识访问，两个分享页与记录接口均返回成功。同一台 iPhone 使用 Apple 分享页所用的系统专用地址后，已进入「快捷记账」导入面板并出现同名指令确认。App 内添加按钮优先使用该系统入口，复制继续提供公开 HTTPS 链接。导入副本的实际记账和不同签名条件待查。[真机步骤](docs/shortcuts.md)

修订后的 iOS 27 测试已通过。系统测试框架执行快捷动作，在真实账单界面找到新记录。前后台状态以用户的签名真机结果为准。[iOS 27 回归](https://github.com/yann359/WorldWallet/actions/runs/48494951375)

已完成功能提交 01e91a5 的正式发布演练。Windows 校验了设备候选 IPA 的 SHA-256 和原生动作元数据，并复核两种语言和深浅色的快捷记账页。演练通过后进入正式标签流程。[演练与候选清单](https://github.com/yann359/WorldWallet/actions/runs/48497822099) · [设备候选 IPA](https://github.com/yann359/WorldWallet/actions/runs/48497864467/artifacts/16379570359)

## v0.2.0 开发与验证

**历史版本 v0.2.0，构建号为 2。** 标签提交为 `c21936fa89ecc0172992673886b78dd75f807993`。发布工作流完成测试、截图、录屏、IPA 打包及公开下载复核。随后从公开地址独立下载了 6 个发布文件，复核清单及归档。正式 IPA 为 980,672 字节，SHA-256 为 `f301b13bcb06deec481ba026907993ba1f01696bff9707aa639220a7d43a2faf`。历史 v0.1.0 IPA 的公开下载哈希与其首次发布记录一致。

[正式 Release](https://github.com/yann359/WorldWallet/releases/tag/v0.2.0) · [IPA](https://github.com/yann359/WorldWallet/releases/download/v0.2.0/WorldWallet-v0.2.0.ipa) · [SHA-256](https://github.com/yann359/WorldWallet/releases/download/v0.2.0/WorldWallet-v0.2.0.ipa.sha256) · [正式标签发布记录](https://github.com/yann359/WorldWallet/actions/runs/46390346249)

新增功能包括定投、统一费用计算与账单计算器。旧版六个模型保持原定义，V2 在同一数据库增加计划、期次、资格覆盖、费率规则、手续费快照与计算历史。定投以明确的来源及目标记账，已知资金不足或必要信息缺失时写入待办。两种费率支付方式分别通过原有转账手续费字段与关联支出入账。只有费用计入支出。全局清除同时清理新增记录。

首轮 Xcode 检查发现计算器的错误状态与 Swift 隐式 error 同名，已修复。专项测试使用虚构账本，覆盖磁盘 V1 升级、重复执行、补记与余额不足、手续费来源及更改后的快照、对账、交易日历、夏令时、计算器优先级和草稿回填。真实用户数据库、签名真机升级、实际触觉和系统后台调度均需要独立验收。

Windows Swift 6.2.1 实际运行核心测试 11 项通过。Xcode 发现启动入口过早释放 ModelContainer 和计算器草稿未携带金额，已分别修正容器生命周期和弹层数据传递。修复后 bcb1a32 的 11 项核心、7 项 SwiftData 与 2 项 UI 测试全部通过，包括旧磁盘账本迁移、恢复/去重、实际费用核对和计算器填表取消。[模拟器 CI](https://github.com/yann359/WorldWallet/actions/runs/46344468391)

已补充单钱包收入/支出手续费、按钱包及操作选择默认规则、兑换草稿入口，以及明暗外观的等号对比度。1a32ffa 的设备 Release 编译及未签名 IPA 校验通过。[设备构建](https://github.com/yann359/WorldWallet/actions/runs/46345033434)

**v0.2.0 发布演练通过。** 同一源码提交 a7f16c0 构建 build 2 并通过 21 项回归测试（11 项核心、8 项 SwiftData、2 项 UI）。另通过 4 项截图测试与 2 项录屏测试。模拟器截图共 64 张，复核四组图集及精简/完整录屏。候选包为 980,672 字节，本地下载并复核了候选清单、结构与 SHA-256。仓库视频采用原速压缩副本，完整分辨率由 Release 提供。安全预检通过，公开仓库查询到 0 条开放的密钥扫描告警。[演练与候选产物](https://github.com/yann359/WorldWallet/actions/runs/46345726682)

[功能与日历边界](docs/planned-entries.md) · [发布清单](docs/releasing.md)

## v0.1.0 历史基线

以下章节保留首版实现、测试与开源维护记录。

本次以现有版本演练维护流程。正式 v0.1.0 IPA 来自原发布标签；开源展示采用同版本维护分支的模拟器构建，采集提交与工作流记录各自可查。

World Wallet 用于手动管理跨平台、多币种个人资产。正式首次启动仅建立本地设置，默认基准货币为 CNY，总资产为零。用户可从首页创建第一个钱包。

## 已实现的应用功能

| 模块 | 已写入工程的功能 |
| --- | --- |
| 钱包 | 总资产与隐私开关、基准货币、创建/编辑/删除、图标与颜色、七种账户类型、自定义类型、初始余额、拖动排序、可展开的钱包卡片、详情、快速收入/支出、最近账单、正资产按币种分布 |
| 汇率 | 155 个货币代码、名称和代码搜索、本地化名称与符号、收藏、最近使用、两侧金额均可编辑、交换方向、报价日期、手动与下拉刷新、离线缓存 |
| 账单 | 收入、支出、转账、同币种和跨币种转账、实际到账、手续费、自定义分类、详情、编辑与删除、搜索、日期/钱包/币种组合筛选、分币种收支统计与图表 |
| 设置 | 基准货币、简中/英文/系统语言、浅色/深色/系统外观、金额隐私、触觉、数据数量、二次确认清除、关于和版本 |
| 工程 | iPhone App、单元测试、UI 测试三个 target，共享 WorldWallet scheme、原生 App 图标、中英文 String Catalog、Foundation 核心的独立 Swift Package |

工程入口为 `WorldWallet.xcodeproj`。业务模块位于 `WorldWallet/Features`，复用界面位于 `Components` 和 `DesignSystem`。基础版本包括模型、存储与迁移入口、账务规则、汇率服务、视图模型、四个页签、编辑详情流程、测试及资源。公共源码托管在 GitHub。

## 技术与数据

最低系统为 iOS 17。使用 Swift、SwiftUI、Observation/MVVM、SwiftData、Swift Charts、Swift Concurrency 和 URLSession。工程使用 Swift 5 语言模式，编译时需要包含 iOS 18 或更高版本 SDK 的 Xcode，以识别带可用性判断的缩放转场。应用没有第三方运行时依赖。

| 模型 | 标识、字段与关系 |
| --- | --- |
| Wallet | 唯一 UUID、名称、币种、初始金额、图标、颜色、账户类型、备注、排序、创建/更新时间。与转出和转入账单分别建立反向关系 |
| Currency | 只读值模型，以 ISO 字母代码标识，含小数位数与英文后备名称。与 App 一同版本化，钱包和报价通过代码引用 |
| Transaction | 唯一 UUID、类型、所属钱包、分类、金额及原币、交易和创建/更新时间、备注。转账保存目标钱包、目标币种、到账额、实际汇率及转出币种手续费 |
| TransactionCategory | 唯一 UUID、类型、名称、创建时间，与账单一对多。录入新的分类名时随账单一起保存 |
| ExchangeRateSnapshot | 唯一 UUID、提供方、报价日、获取时间、基准币。每次成功刷新整体替换当前快照 |
| ExchangeRate | 唯一 UUID、币种、十进制汇率，归属一个快照。删除快照会级联删除报价 |
| AppSettings | 唯一本地设置记录、基准币、语言、外观、隐私、触觉、收藏、最近项和更新时间 |

**余额的唯一依据是初始余额和账单。** 支出扣减，收入增加。一次转账对应一条账单，转出端扣除本金及手续费，接收端增加实际到账金额，实际汇率等于到账金额除以转出本金。收支统计跳过整条转账。不同币种分别统计。

金额和汇率以规范十进制文本存入 SwiftData，读取后以 Decimal 运算。录入金额按 ISO 最小单位校验，整数部分上限为 15 位。展示按目标币种小数位舍入；只有交付给 Charts 的几何坐标转为 Double。内存余额索引在启动时重建，保存账单成功后仅撤销旧账单影响并应用新账单。更改初始金额会同步改变当前余额。有历史账单的钱包须先处理账单才能删除或变更币种。

SwiftData 使用 `WalletSchemaV1` 与 `WalletMigrationPlan`，当前版本为 1.0.0。所有业务写入由主执行器串行处理并显式保存，保存失败时回滚。打开失败会保留原数据库并提供重试入口。下次改动持久化字段前，应冻结 V1 模型定义、添加 V2 与迁移阶段，并使用已有 V1 数据库副本做升级与余额对账测试。

## 汇率和隐私边界

- 币种目录取自 SIX 发布的 ISO 4217 List One（2026-09-17 版），选取有数字小数位的非基金币种。货币目录的覆盖面独立于报价提供方。[SIX 原始清单](https://www.six-group.com/dam/download/financial-information/data-center/iso-currrency/lists/list-one.xml)
- Frankfurter 提供每日参考价。手动刷新发送固定 HTTPS 请求，仅取得公共 EUR 基准报价表。钱包名、金额、币种选择和账单内容都留在设备上。失败时保留上次成功缓存。[Frankfurter API 文档](https://frankfurter.dev/v1/)
- 同一快照内通过基准币交叉换算，仅同币种使用恒等汇率。按 UTC 报价日，报价当天及后续 7 天内可参与资产估值。更旧报价在汇率页标为历史。只要有非零余额缺少有效汇率，总资产与分布就显示不可用，钱包原币余额继续可见。
- 本地清除需显式确认，涉及钱包、账单、分类、汇率与偏好。清除前发起的汇率请求即使稍后完成，也不能重新写回缓存。隐私模式遮蔽资产和账单浏览金额及图表，并遮挡应用切到后台的预览。主动编辑时可查看原始录入值。
- `ExchangeRateProvider` 隔离数据源，服务接受协议注入。后续可增加其他来源、按日期查询与批量换算。当前缓存只保留最后一次成功快照。

## 视觉与动效规范

- 品牌采用折线 W 标识、墨绿资产卡、淡薄荷强调色和暖白背景。深色外观使用独立底色和表面色。金额用系统衬线大字与等宽数字，币种代码采用等宽字体，操作图标使用 SF Symbols。
- 页面默认边距 20 pt，主要内容区间距 26 pt，卡片圆角 18 pt。列表按实际钱包及账单生成。首页、统计和汇率均有空数据或不可估值状态。
- `MotionSystem` 集中管理交互弹簧、短淡入、按钮按压和导航能力判断。钱包展开、增删、隐私切换、数字更新、货币交换、搜索和图表变化使用状态驱动动画。导航、键盘、排序与表单弹层使用系统手势；iOS 18 及以上使用钱包卡片共享缩放转场，iOS 17 使用系统导航返回。[Apple 转场 API](https://developer.apple.com/documentation/swiftui/navigationtransition/zoom%28sourceid%3Ain%3A%29)
- 开启“减弱动态效果”时停用自定义弹簧、页签关键帧、缩放和滚动数字。成功与失败使用可关闭的触觉，操作结果提供 Toast、表单错误或弹窗。
- 冷启动显示骨架与进度，并在主执行器打开和访问 SwiftData 主上下文。账单搜索使用可取消的后台任务，列表分批展示，余额和筛选输入有内存索引。

## v0.1.0 基础版本的编译及测试记录

| 检查 | 本次结果 |
| --- | --- |
| 工作环境 | Windows / PowerShell。初始无 Swift、Xcode、xcrun 或 Apple SDK。使用临时解包的官方 Swift 6.2.1 Windows 工具链验证可移植代码 |
| Swift 源码语法 | Swift 前端解析全部 31 个 App 与测试源文件通过 |
| 账务核心 | 使用 swiftc 实际编译 WalletCore 和 XCTest，运行 7 项测试，7 通过、0 失败。覆盖输入精度、币种目录、缺失与交叉汇率、手续费、无效转账、编辑/删除与重算一致、目标钱包和日期筛选、转账排除 |
| 汇率服务 | Windows 上实际编译并运行工程的 URLSession 提供方，通过 HTTPS 取得 2026-11-27 的 EUR 基准报价 29 条，并完成 USD 到 CNY 交叉换算。数据按运行时请求获取 |
| 工程结构 | 解析 project.pbxproj，核对 3 个 target、源文件归属、资源路径及共享 scheme 引用。已检查 Info.plist、1024 × 1024 RGB 图标、颜色资源及中英文目录 |
| Windows SwiftPM | 临时工具链的 swift test 构建驱动返回 fatalError。改用同一工具链的 swiftc 和 XCTest 直接编译及运行同一份测试文件 |
| Apple 平台 | GitHub macOS Runner 使用 Xcode 26.6 完成 iPhone Release 编译与 IPA 校验。修复了 SwiftData 容器在启动任务结束时被释放的问题。iOS 26.5 模拟器上 11 项测试全部通过，含 7 项账务单元测试、3 项 SwiftData 集成测试和 1 项界面测试。[回归测试日志](https://github.com/yann359/WorldWallet/actions/runs/46219910988) |

SwiftData 测试使用独立内存容器。UI 测试通过仅 Debug 识别的启动参数使用空白内存容器，并从界面创建自己的测试钱包。

## GitHub 构建与发布

- v0.1.0 首次发布对应提交 c685782。标签工作流编译与测试成功，Release 下载文件和 Actions Artifact 的 IPA 已分别下载验证，SHA-256 一致，文件大小为 609,344 字节。IPA 与 SHA-256 已在仓库公开后重新匿名下载并复核。[下载 IPA](https://github.com/yann359/WorldWallet/releases/download/v0.1.0/WorldWallet-v0.1.0.ipa) · [备用 Artifact](https://github.com/yann359/WorldWallet/actions/runs/46220490611/artifacts/15293487567) · [发布日志](https://github.com/yann359/WorldWallet/actions/runs/46220490611)
- [最新版 Release](https://github.com/yann359/WorldWallet/releases/latest) · [v0.1.0 Release](https://github.com/yann359/WorldWallet/releases/tag/v0.1.0) · [IPA](https://github.com/yann359/WorldWallet/releases/download/v0.1.0/WorldWallet-v0.1.0.ipa) · [SHA-256](https://github.com/yann359/WorldWallet/releases/download/v0.1.0/WorldWallet-v0.1.0.ipa.sha256)
- 未签名 IPA 需使用有效证书和描述文件重新签名后安装。真机测试状态见下方。
- 维护版把普通 CI、手动 IPA、截图和录屏、正式发布拆为可复用工作流。详见[发布清单和失败恢复](docs/releasing.md)。

## 开源审核与本次验证

| 检查 | 本次结果 |
| --- | --- |
| 仓库设置 | GitHub 公开仓库，Issues 可用。已更新简介、13 个 Topics、Social Preview，并启用私密漏洞报告、Secret Scanning 和推送保护。GitHub 默认工作流权限为只读，发布 job 单独申请 contents 写入。 |
| 安全审查 | 检查既有 5 个提交、56 组文件版本、4 份 Actions 日志、8 份可下载历史 Artifacts、2 个正式 Release 文件，未命中已配置的凭据、签名材料或数据库规则。历史 Git 作者元数据含个人邮箱。后续使用仓库级 GitHub 隐私邮箱。Secret Scanning 启用后 API 查询返回 0 条开放告警。 |
| 许可证 | 所有者确认原创源码与现有图标权利。原创代码及其文档使用 MIT，Logo 和宣传视觉按品牌条款管理。[资源与权利](docs/attribution.md) |
| 代码改动 | 增加稳定的 UI 自动化标识和 Debug iOS Simulator 内存演示数据。没有数据模型或迁移改动。Release 校验拒绝打包内的演示参数。 |
| IPA 构建 | 维护分支在 Xcode 26.6 编译 Device Release 并通过未签名 IPA 结构校验。[运行证据](https://github.com/yann359/WorldWallet/actions/runs/46229309989) |
| 现有正式下载 | v0.1.0 的公开 IPA 为 609,344 字节，SHA-256 为 `b2f425ec7557c4a0f470cce89c9606d0847377e6a8d5586becc990f5d606190e`，重新下载后匹配，验证为 iPhone arm64 未签名包。 |
| 模拟器 CI | Xcode 26.6 / iOS 26.5 / iPhone 17 Pro Max 上 11 项测试全部通过，包括 7 项核心、3 项 SwiftData、1 项首次启动与导航测试。[测试日志](https://github.com/yann359/WorldWallet/actions/runs/46229309928) |
| 截图 | 四个语言和外观组合各 13 张，均由 iPhone 17 Pro Max 模拟器上的 XCUITest 流程采集。状态栏按同一配置，PNG 为 1320 × 2868。[采集记录](https://github.com/yann359/WorldWallet/actions/runs/46229995649) |
| 动效 | 精简与完整录屏均由 XCUITest 驱动，以 simctl 录制并编码为 1080 × 2346 MP4，保留原速。另提供 10 秒 README GIF 与视频封面。初始试跑修正了状态栏参数、详情导航点击区域和录入流程。[录制验证](https://github.com/yann359/WorldWallet/actions/runs/46230357078) |
| 维护规范 | 更新双语说明、安装、架构、隐私、安全、许可、社区模板、发布指南、长期开发规范和分平台公告草稿。Issues 承接问题反馈。 |
| 发布演练 | 同一提交 d98e919 完成安全与链接预检、设备 IPA 构建、11 项常规测试、4 组截图、2 项录屏、品牌生成和候选发行包。分支演练生成候选产物，正式标签才会进入公开发布阶段。[演练与产物](https://github.com/yann359/WorldWallet/actions/runs/46230928316) |
| 发布脚本 | 使用下载的 IPA 与真实媒体在本地模拟 GitHub 接口，验证草稿恢复、下载复核、重复执行与损坏资产拒绝。公开发布入口由正式标签触发。 |
| 素材存放 | 同一套四组原图和精简/完整 MP4 作为 v0.1.0 开源展示基线存入仓库。以后正式版本的大型媒体由 Release 资产长期分发，README 按实际变化更新。 |

## 在 Mac 上运行与打包

1. 安装与 macOS 兼容、带 iOS 18 或更高 SDK 的 Xcode，例如 Xcode 16.4 或兼容的更新版，并在 Xcode 设置中安装一个 iPhone 模拟器运行时。[Apple 版本兼容表](https://developer.apple.com/xcode/system-requirements)
2. 在 Finder 双击 `WorldWallet.xcodeproj`，顶部选择 **WorldWallet** 和一台可用的 iPhone 模拟器。按 **⌘R** 编译启动，按 **⌘U** 运行核心、SwiftData 和 UI 测试。
3. 真机调试时，在 App target 的 **Signing & Capabilities** 选择自己的 Team，并将 Bundle Identifier 改为团队可用的唯一值。连接已信任的 iPhone、开启开发者模式、选中设备，再按 **⌘R**。
4. 导出测试 IPA 需要适用的开发者团队、证书及包含测试设备的描述文件。选择真机或通用 iOS 设备，执行 **Product → Archive**。在 Organizer 选择 **Distribute App**，按 Xcode 版本选择面向已注册设备的 **Debugging / Release Testing** 分发方式，完成签名并导出。普通模拟器构建不能直接安装到 iPhone。[Apple 注册设备分发指南](https://developer.apple.com/documentation/xcode/distributing-your-app-to-registered-devices/)

在 Mac 项目根目录可用以下命令重复验证。用第一条命令列出的模拟器标识替换占位符。

```sh
xcodebuild -project WorldWallet.xcodeproj -scheme WorldWallet -showdestinations
xcodebuild -project WorldWallet.xcodeproj -scheme WorldWallet -configuration Debug -destination 'generic/platform=iOS Simulator' build
xcodebuild -project WorldWallet.xcodeproj -scheme WorldWallet -destination 'platform=iOS Simulator,id=<模拟器 UUID>' test
```

## 已知限制及下一阶段

1. **真机验收待完成。** 已在模拟器验证空白首页、创建钱包、标签页导航、转账编辑与删除，以及离线汇率缓存。下一次在签名后的 iPhone 上检查安装、重启后的持久化、语言与外观切换及实际交互动效。
2. **大账本性能待测。** 启动时需要读取已有账单并在主执行器建索引，占用随记录数增长。大数据量下索引的插入和删除仍涉及数组移动。使用隔离的测试数据，在小屏 iPhone 与 ProMotion 真机分别测量冷启动、滚动、搜索、交互返回及内存峰值；用 Instruments 的 Time Profiler、Allocations 和动画卡顿工具定位问题。当前没有 60/120 FPS 实测结论。
3. **系统兼容与可访问性待测。** 分别覆盖 iOS 17 和 iOS 18 及以上、VoiceOver、大字号、减弱动态效果、深浅色、键盘和小屏横竖屏。发布前补做真实磁盘存储的重启与未来迁移测试。
4. **汇率依赖。** 当前提供方的 v1 接口已标记为弃用但仍可用。后续切换来源前先确认新接口的报价日、币种覆盖及交叉汇率，沿用已有失败及缺价策略。[提供方版本说明](https://frankfurter.dev/v1/)
5. **后续能力。** iCloud/CloudKit、身份验证、导入导出、自动记账、预算、定期账单、WidgetKit 和高级分析均留待后续版本。可分别通过持久化配置、App 根视图和独立服务接入。

再次开发前，先阅读本文件、相关源码及 `git status`、`git log`、`git diff`。每次阶段结束时记录改动、实际测试环境与剩余风险。
