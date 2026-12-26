# AI Hydra Guard（AI 九头蛇守卫）

> 🌐 **官网介绍与一键下载**：https://ai-hydra-guard.pages.dev/

一款采用 **Apple Liquid Glass（液态玻璃）** 设计语言的原生 macOS SwiftUI 工具，用于一键巡检并自动配置 **GPT / Gemini / Claude 独享静态住宅专线分流 + Clash Verge Rev 满血调优 + 本机 Claude CLI 双层硬熔断**。

## 核心能力

- **默认「大白话模式」+ 右上角一键切「专业模式」**：不懂网络的普通 Mac 用户打开就能看懂每一项安全体检与操作指引；右上角 **`大白话`｜`专业`** 随时切回完整底层参数视图。
- **4 大对称 Bento 模块，22 项流式进度体检一屏看全**：
  1. **Clash 满血加强**（5 项）：软件运行、规则模式与关局域网、防 IPv6 与 **DNS `fake-ip` 实测接管**、TUN `mixed` 混合栈、`tcp-concurrent` + `keep-alive` 性能调优
  2. **GPT / Gemini / Claude 公共专线**（7 项）：`Script.js` 自动分流、Fail-Closed 断线自动拦截、锁定 `SOCKS5` 避开 `12323`、AI QUIC（`UDP 443`）拦截回落 + **WebRTC/STUN（`UDP 3478 / 19302`）防泄露**、MetaCubeX 每日规则集、ChatGPT 与日常流量双轨实测
  3. **Claude 专属防封保护**（6 项）：Anthropic 官方 IP 段 / 进程兜底 / Persona KYC、Claude 实测命中专线、CLI 外层保护壳与 `uchg` 防覆盖锁、`settings.json` 6 项防漏变量、官方正版登录态（纯网页用户未装 CLI 自动柔和兼容）
  4. **其它（防偷跑与旧痕迹清理）**（4 项）：Mac 活跃网卡关 IPv6、本地端口与系统代理在线、macOS 钥匙串旧残留、旧版 Claude Desktop 缓存清理
- **多源并行 IP 纯净度体检面板**：并行查询公开风控库（`ip-api` / `ProxyCheck` / `Scamalytics`），实时计算综合纯净评级（S～D 级）、欺诈/风控打分、代理风险与机房/真实宽带核验。
- **AI 官网规则集（MetaCubeX）并行校验与一键同步**：左侧实时比对 GitHub `MetaCubeX/meta-rules-dat`，直观展示 OpenAI / Anthropic / Gemini 三个 `.mrs` 规则集是否为最新，支持一键同步重载。
- **Telegram 风格防截图粒子打码**：默认开启「截图防泄密」，自动对静态住宅 IP、CIDR 网段、代理账号及实时出口 IP 加动态粒子磨砂遮罩（点击单项散开临时查看，再点重新隐藏），配置页同样全自动打码，随时可安全整屏截图分享。
- **独立 IP 完全可选 + 当前 VPN 节点实时风控体检**：不买独享 IP 也能使用 Clash 满血加强、AI 通用加固、Claude 防封与手机临时 KYC 全部功能；左侧支持 **`专属宽带`｜`当前 VPN`** 一键切换体检，并在配置页顶部实时评估当前 VPN 节点风控分，按需引导升级；独享静态住宅已支持美国、日本、英国、德国、新加坡、加拿大等全球合规地区并自动匹配节点名与时区。
- **4 步全闭环配置向导 + 手机临时同 IP 过 KYC**：空白新机打开自动把「填写 / 改专线」置左并默认选中，按「① 当前 VPN 风控评估与可选独享购买 → ② 一行快捷填入或留空一键配置 → ③ 指纹浏览器与 Claude CLI 授权 → ④ 手机临时同 IP 过 KYC（仅改 Clash 内存 `allow-lan`，零改动磁盘配置、一键还原）」四步完成闭环；窗口高度随 Tab 自动平滑贴合；写入前自动备份至 `~/.ai-hydra-guard-backups/<时间戳>/`，支持界面一键还原。

- **动态 AI 分流拓扑与渐进式域名面板（v2.7 新增）**：右侧一键切换 **`安全体检`｜`AI 分流`**——第一视觉以流动贝塞尔光束清晰展示 OpenAI / Claude / Gemini 汇入 AI 专线与日常机场的双轨隔离全景，点击任意 AI 卡片后丝滑展开该 AI 的全部 MetaCubeX 真实域名芯片（正在通讯的域名亮呼吸绿点、一键复制）与本机兜底规则，底部支持输入任意域名即时测分流去向。
- **macOS 顶部菜单栏轻量守卫**：常驻状态栏小盾牌，每 60 秒仅通过 5ms 本地接口监测（零外网流量）；Clash 掉线、误切全局模式或手机临时 KYC 共享未关时即时变色告警，并支持菜单栏一键还原。

---

## 能力边界与彻底还原

- **能力边界（Limitations）**：本工具仅负责本机网络防泄露（IPv6 / DNS `fake-ip` / WebRTC STUN / QUIC）、AI 专线分流与 Claude CLI 本地环境隔离；**不提供代理服务器**，不替代浏览器指纹隔离，也无法逆转支付卡或账号历史风控。
- **零变砖风险 & 彻底还原**：不修改 macOS 系统 `pf` 防火墙，卸载绝不会导致断网。卸载前点击界面右上角「还原备份」即可一键复原；若已删除 App，随时可在终端解锁并移除 CLI 保护壳：

```bash
chflags nouchg ~/.local/bin/claude 2>/dev/null; rm -f ~/.local/bin/claude
```

所有历史备份均保存在 `~/.ai-hydra-guard-backups/`。

---

## 快速安装与运行

系统要求：**macOS 13.0+**（原生 Universal 双架构，同时支持 **Apple Silicon M1–M4** 与 **Intel Mac**）。

### 方式一：直接下载预编译安装包（推荐，无需安装开发工具）

1. 前往本仓库右侧 **[Releases 页面](https://github.com/vihuela/macAiGuard/releases/latest)**，下载最新版 `AIHydraGuard-v*-macOS-universal.zip`；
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
> - `./build.sh --universal`：构建 Apple Silicon + Intel 通用双架构并安装到 `/Applications/AIHydraGuard.app`
> - `./build.sh --local --universal`：在当前目录构建通用双架构 `AIHydraGuard.app`

---

## 隐私与安全声明

- 100% 本地运行、零遥测、零云端上传；
- 你的静态住宅 IP 与代理账密仅写入本机 Clash 配置文件；
- 源码完全开放透明，不含任何预设个人代理或账号信息。
