# AI Hydra Guard（AI 九头蛇守卫）

一款原生 macOS SwiftUI 工具，用于一键巡检并自动配置 **GPT / Gemini / Claude 独享静态住宅代理分流 + Clash Verge Rev 性能调优 + 本机 Claude CLI 双层硬熔断**。

## 核心能力

- **智能双标签页（当前总览 / 首次配置）**：已配好的 Mac 打开自动进入「当前总览」；空白新机打开自动进入「首次 / 修改配置」向导。
- **多源 IP 纯净度体检面板**：并行查询多源公开风控库，实时展示综合纯净评级（S～D 级）、欺诈评分、代理风险、机房/原生 ISP 属性核验、CIDR 网段、ASN、ISP/组织、同段异常设备、rDNS 与多源地区交叉比对。
- **AI 域名规则集（MetaCubeX）实时同步状态**：总览侧边栏实时比对 GitHub `MetaCubeX/meta-rules-dat`，直观展示 OpenAI / Anthropic / Gemini 三个 `.mrs` 规则集是否为最新，支持一键同步重载。
- **Telegram 风格防截图粒子打码**：默认开启「隐私打码中」，自动对静态住宅 IP、CIDR 网段、代理账号及实时出口 IP 加动态粒子磨砂遮罩（点击单项粒子散开临时查看，再点重新隐藏；顶部支持一键切换明文/打码），同时自动折叠本机用户名路径为 `~`，随时可安全整屏截图分享。
- **双列全景 22 项流式进度体检**：右侧采用紧凑双列 Bento 网格，6 大模块 22 项巡检一屏完整展示；自检时逐项实时亮灯并带顶部与分模块进度条，未配置项自动报红并附带中文引导与一键修复按钮。
- **快捷粘贴解析与防呆**：支持粘贴 `HOST:PORT:USER:PASS` 或 `socks5://user:pass@host:port` 一行自动拆解；自动联网识别 IP 归属城市与时区；若误填 IPRoyal `12323 (HTTP)` 端口会自动拦截并校正为稳健的 `12324 (SOCKS5)`。
- **不破坏原有机场体验 + Mac 满血调优**：写入 Clash Verge Rev「全局扩展脚本（`Script.js`）」，日常流量仍走原有机场，仅 AI 流量自动套一层独享静态住宅（`🤖 AI` 组严格 `[住宅 IP, REJECT]`），同步开启 `tun.stack: mixed`、`tcp-concurrent`、`keep-alive (15s/60s)` 与 AI QUIC（`UDP 443`）拦截回落。
- **Claude CLI 双层硬熔断 + 自动备份还原**：自动探测真实 `claude` 路径，生成带 `chflags uchg` 防覆盖锁的 `~/.local/bin/claude` + 内层 `~/.claude/settings.json` 互保；每次写入前自动备份至 `~/.ai-hydra-guard-backups/<时间戳>/`，支持界面一键还原。

---

## 快速安装与运行

系统要求：**macOS 13.0+**（同时支持 **Apple Silicon M1–M4** 与 **Intel Mac**）。

### 方式一：直接下载预编译安装包（推荐，无需安装开发工具）

1. 前往本仓库右侧 **[Releases 页面](https://github.com/vihuela/macAiGuard/releases/latest)**，下载 `AIHydraGuard-v*-macOS-universal.zip`；
2. 解压后把 `AIHydraGuard.app` 拖进 **「应用程序（`/Applications`）」**；
3. **首次打开放行**：因未经过 Apple 付费公证签名，首次双击若提示「无法验证开发者」或「已损坏」，在终端执行一次放行命令即可永久直接双击打开：

```bash
xattr -cr /Applications/AIHydraGuard.app
open /Applications/AIHydraGuard.app
```

### 方式二：从源码一键编译安装（免 `xattr` 放行）

环境要求：已安装 Xcode Command Line Tools（`xcode-select --install`）。

```bash
git clone https://github.com/vihuela/macAiGuard.git
cd macAiGuard
./build.sh
open /Applications/AIHydraGuard.app
```

> **构建选项**：
> - `./build.sh`：编译当前芯片架构并直接安装到 `/Applications/AIHydraGuard.app`
> - `./build.sh --local --universal`：在当前目录构建 Apple Silicon + Intel 通用双架构 `AIHydraGuard.app`

---

## 隐私与安全声明

- 100% 本地运行、零遥测、零云端上传；
- 你的住宅 IP、账密仅写入本机 Clash 配置文件；
- 源码完全开放透明，不含任何预设个人代理或账号信息。
