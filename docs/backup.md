# Backup & Restore · 备份与恢复

## 先保存一份设备外副本

1. 在「设置 → 数据管理 → 备份与恢复」查看最近一次通过校验的本地副本。全新空账本不会生成文件。
2. 点「导出加密备份文件」，两次输入至少 12 个字符的密码。请用独立密码管理器保管，遗失后无法找回。
3. 选择「保存到文件」，选应用之外的位置。有 iCloud 云盘时可以手动选择。也可调用系统分享。分享结果或云端上传完成情况不计为已验证。
4. 在目标设备或原设备从文件恢复，输入密码并检查预览。只检查时点取消。卸载前应确认外部副本仍可访问并验证密码。

## 无法打开账本时

保留安装，不清库。解锁后点启动错误页「从备份恢复」，选本地历史备份，或从文件导入。核对来源版本、最新交易、钱包数量和余额。紧急入口默认隐藏金额。确认后会完整切换，备份之后的交易不会合并。定投计划可能恢复执行，请核对期次。若无可用备份，保留原库和诊断码，仍可按情况重试或只读查看。启用独立空账本不会导入旧记录。

## 保存范围与限制

- 每次成功保存后合并检查，防抖 3 秒。可选 6、24、168 小时，默认 24 小时。前台补查与现有后台刷新共用调度。系统可能不分配后台时间。
- 自动与手动普通副本共用 7、14、30、60 或 90 份配额。新文件通过校验后才轮换。账单为空时额外保留最近有账单的副本。清除、恢复和 V1/V2 迁移前的安全副本单独保留，历史页可逐份删除。
- 本地文件位于应用私有 Application Support/WorldWallet-Backups，使用完整文件保护，排除系统备份。旧数据库和未切换的恢复目录保留在私有容器，不计入备份列表大小。重签可能导致沙盒改变。不要降级到无法识别新选择文件的版本。
- 格式 1 使用二进制属性列表和 SHA-256，保留 13 类数据、十进制文本、日期、UUID、当前账本偏好和默认快捷钱包。设备备份策略及导出记录留在本机。上限 64 MiB。外部文件使用 PBKDF2-HMAC-SHA256（600,000 次、16 字节随机盐）和 AES-256-GCM。无需原设备密钥。
- 导入只接受加密文件。解密校验后才可预览。确认后暂停保存，先保护有效账本，在新私有目录重建，比较所有字段，重新打开数据库并逐钱包核算。最后原子发布选择文件，保留原库。未发布的恢复不会被自动启用。
- 仅导入可信来源的备份。恢复没有能力补回备份里缺少的历史交易。

## English

Use Settings → Backup & Restore → Export encrypted backup. Choose a password of at least 12 characters and keep it separately. Save the file outside the application via Files or the share sheet. A Files handoff does not certify cloud delivery. Local copies can disappear on uninstall or re-signing.

On a failed launch, unlock your phone and select Restore from backup. Select a local copy or import a .worldwallet file with its password. Check the date, accounts, balances and latest entry. Cancel to inspect only. Confirming switches the entire ledger to a newly verified private database. Later entries are not merged. Recurring plans may catch up. Avoid downgrading to a version unaware of the restored ledger.

Daily local backups keep 30 copies by default. Background execution is opportunistic. Extra safety copies and previous databases survive a clear. Device-specific backup settings stay local. The file limit is 64 MiB.
