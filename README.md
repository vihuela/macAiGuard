# AI Hydra Guard（AI 九头蛇守卫）

一款原生 macOS SwiftUI 工具，用于一键巡检并自动配置 **GPT / Gemini / Claude 独享静态住宅代理分流 + Clash Verge Rev 性能调优 + 本机 Claude CLI 双层硬熔断**。

## 核心能力

- **智能双标签页（当前总览 / 首次配置）**：已配好的 Mac 打开自动进入「当前总览」；空白新机打开自动进入「首次 / 修改配置」向导。
- **多源 IP 纯净度体检面板**：并行查询 `ip-api` + `ProxyCheck` + `Scamalytics`，实时展示综合纯净评级（S～D 级）、Scamalytics 欺诈分、ProxyCheck 风险分、机房/代理属性核验、CIDR 网段、ASN、ISP/组织、同段异常设备、rDNS 与多源地区交叉比对，并支持一键打开 `ip.xbuding.com` 深度体检。
- **22 项红绿灯全链路体检**：打开即只读扫描本机 Clash Verge Rev、AI Fail-Closed 策略组、MetaCubeX 每日自动规则集、IPv6 防旁路、实时双轨出口、Claude CLI 双层熔断及旧残留；未配置项自动报红并附带中文引导与一键修复按钮。
- **快捷粘贴解析与防呆**：支持粘贴 `HOST:PORT:USER:PASS` 或 `socks5://user:pass@host:port` 一行自动拆解；自动联网识别 IP 归属城市与时区；若误填 IPRoyal `12323 (HTTP)` 端口会自动拦截并校正为稳健的 `12324 (SOCKS5)`。
- **不破坏原有机场体验**：写入 Clash Verge Rev「全局扩展脚本（`Script.js`）」，日常刷网页/流媒体仍走原有机场，仅 AI 流量自动套一层独享静态住宅 ISP（`🤖 AI` 组严格 `[住宅 IP, REJECT]`，换机场订阅自动继承）。
- **Mac 满血性能调优**：自动开启 `tun.stack: mixed`、`tcp-concurrent: true`、`keep-alive (15s / 60s)` 与 AI 域名 QUIC（`UDP 443`）拦截回落 TCP HTTP/2。
- **Claude CLI 双层硬熔断**：自动探测真实 `claude` 路径，生成带 `chflags uchg` 防覆盖锁的外层包装脚本 `~/.local/bin/claude` + 内层 `~/.claude/settings.json` 环境变量互保（Clash 崩溃即本地拒连熔断）。
- **自动备份与一键还原**：每次写入配置前自动备份原文件到 `~/.ai-hydra-guard-backups/<时间戳>/`，支持界面一键还原。

## 本地编译构建

环境要求：macOS 13+，已安装 Xcode Command Line Tools（`xcode-select --install`）。

```bash
chmod +x build.sh
./build.sh
open AIHydraGuard.app
```

## 发给朋友首次打开说明

因未经过 Apple 付费公证签名，通过微信 / 网盘下载解压后若 macOS 提示「无法验证开发者」或「已损坏」，在终端执行一次放行命令即可永久双击打开：

```bash
xattr -cr /path/to/AIHydraGuard.app
```

## 隐私与安全声明

- 100% 本地运行、零遥测、零云端上传；
- 你的住宅 IP、账密仅写入本机 Clash 配置文件；
- 源码完全开放透明，不含任何预设个人代理或账号信息。
