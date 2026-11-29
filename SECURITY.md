# Security policy

Please report suspected vulnerabilities or exposed secrets through [GitHub private vulnerability reporting](https://github.com/yann359/WorldWallet/security/advisories/new). Include the affected version, relevant files or workflow step, impact and safe reproduction steps using fictional data. Redact account details, credentials and financial records from attachments.

The current stable release receives security fixes. Reports are reviewed by the maintainers and coordinated privately until a fix or mitigation is ready.

For maintainers, pause new releases when a high-risk exposure is confirmed. Revoke or rotate credentials at their issuer, review use and access logs, then remove the material from current files and affected artifacts. Coordinate with the owner before any historical cleanup, and verify the replacement credentials stay outside Git. If signing material was exposed, revoke the certificate and affected provisioning profiles and issue new ones before producing a signed build.
