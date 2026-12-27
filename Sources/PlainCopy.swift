import Foundation

// MARK: - Display Mode (Default: Plain Language, Switchable to Pro)
enum DisplayMode: String, CaseIterable, Identifiable, Sendable {
    case plain = "大白话"
    case pro = "专业"
    var id: String { rawValue }
}

// MARK: - Complete Plain-Language Translation Layer (Zero-Jargon Mode)
enum PlainCopy {

    // Category headers
    static func categoryTitle(_ cat: CheckCategory, mode: DisplayMode) -> String {
        guard mode == .plain else { return cat.rawValue }
        switch cat {
        case .clashBoost: return "一、Clash 满血加强"
        case .commonAI:   return "二、GPT / Gemini / Claude 公共专线"
        case .claudeOnly: return "三、Claude 专属防封保护"
        }
    }

    // Fix button labels
    static func fixButtonTitle(_ action: FixAction, mode: DisplayMode) -> String {
        guard mode == .plain else { return action.buttonTitle }
        switch action {
        case .applyClashConfig: return "一键配好"
        case .reloadClash:      return "刷新配置"
        case .syncMetaCubeX:    return "更新名单"
        case .disableWifiIPv6:  return "一键关闭"
        case .applyClaudeGuard: return "一键加锁"
        case .cleanOldKeychain: return "一键清理"
        case .cleanDesktopCache:return "清理缓存"
        case .openClashVerge:   return "打开软件"
        }
    }

    // Friendly country name for global compliant residential IPs
    static func friendlyCountry(_ code: String, fallback: String = "") -> String {
        switch code.uppercased() {
        case "US": return "美国"
        case "JP": return "日本"
        case "GB", "UK": return "英国"
        case "DE": return "德国"
        case "SG": return "新加坡"
        case "CA": return "加拿大"
        case "AU": return "澳大利亚"
        case "TW": return "台湾"
        case "KR": return "韩国"
        case "FR": return "法国"
        case "NL": return "荷兰"
        case "IE": return "爱尔兰"
        case "CH": return "瑞士"
        case "SE": return "瑞典"
        case "NZ": return "新西兰"
        case "HK": return "香港"
        default:   return fallback.isEmpty ? code : fallback
        }
    }

    // IP Purity grade labels
    static func gradeLabel(_ report: IPPurityReport, mode: DisplayMode) -> String {
        guard mode == .plain else { return report.gradeLabel }
        let region = friendlyCountry(report.countryCode, fallback: "海外")
        switch report.grade {
        case "S": return "非常干净 · 真实\(region)家庭宽带"
        case "A": return "很干净 · 适合长期主力使用"
        case "B": return "还不错 · 存在轻微风控风险"
        case "C": return "偏脏 · 有机房或多人共用特征"
        default:  return "风险较高 · 建议更换或升级独享"
        }
    }

    // Friendly timezone name for non-technical users
    static func friendlyTimezone(_ tz: String) -> String {
        switch tz {
        case "America/Los_Angeles": return "美国西海岸（洛杉矶时间）"
        case "America/New_York":    return "美国东海岸（纽约时间）"
        case "America/Chicago":     return "美国中部（芝加哥时间）"
        case "America/Denver":      return "美国山地（丹佛时间）"
        case "America/Phoenix":     return "美国亚利桑那（凤凰城时间）"
        case "America/Anchorage":   return "美国阿拉斯加时间"
        case "Pacific/Honolulu":    return "美国夏威夷时间"
        case "Europe/London":       return "英国伦敦时间"
        case "Europe/Berlin":       return "德国柏林时间"
        case "Europe/Paris":        return "法国巴黎时间"
        case "Europe/Amsterdam":    return "荷兰阿姆斯特丹时间"
        case "Asia/Tokyo":          return "日本东京时间"
        case "Asia/Singapore":      return "新加坡时间"
        case "Asia/Seoul":          return "韩国首尔时间"
        case "Asia/Taipei":         return "中国台湾（台北时间）"
        case "Asia/Hong_Kong":      return "中国香港时间"
        case "Asia/Shanghai":       return "北京时间"
        case "America/Toronto":     return "加拿大多伦多时间"
        case "Australia/Sydney":    return "澳大利亚悉尼时间"
        default:                    return tz
        }
    }

    // Friendly check item title
    static func itemTitle(_ item: CheckItem, mode: DisplayMode) -> String {
        guard mode == .plain else { return item.title }
        switch item.id {
        case "clash_installed":    return "代理软件 Clash Verge 已打开运行"
        case "clash_mode_lan":     return "已设为智能分流，不对外共享网络"
        case "clash_ipv6_dns":     return "已防止真实位置与访问记录泄露（已实测接管）"
        case "clash_tun":          return "已接管全电脑软件流量（网页+客户端）"
        case "clash_perf":         return "已开启网速加速与长连接防断线"

        case "script_exists":      return item.detail.contains("原有 VPN") ? "AI 分流加固规则已生效（VPN 模式）" : "独享静态住宅分流规则已配置"
        case "ai_fail_closed":     return "专线异常时自动断网，绝不乱串线"
        case "iproyal_socks5":     return item.detail.contains("未启用独享") ? "独享宽带（可选升级，当前走 VPN）" : "已锁定最稳定的专线连接方式"
        case "ai_quic":            return "已防 AI 卡死 + 阻断 WebRTC 泄露真实 IP"
        case "metacubex_mrs":      return "AI 官网名单已同步到最新"
        case "extra_ai_rules":     return "客户端与身份验证通道均已兜底保护"

        case "mac_ipv6":           return "已关闭易暴露位置的备用网络（IPv6）"
        case "local_port_proxy":   return "电脑系统代理开关已正常接通"

        case "live_claude":        return item.title.contains("合规海外") ? "实测：访问 Claude 走合规海外节点" : "实测：访问 Claude 走独享静态宽带"
        case "live_gpt":           return item.title.contains("合规海外") ? "实测：访问 ChatGPT 走合规海外节点" : "实测：访问 ChatGPT 走独享静态宽带"
        case "live_daily":         return item.title.contains("日常代理") ? "实测：日常代理出口连通正常" : "实测：刷日常网站不消耗独享专线流量"

        case "claude_wrapper_path":return "已给命令行工具套上防误连保护壳"
        case "claude_wrapper_lock":return "保护壳已上系统锁，更新也不会失效"
        case "claude_settings_env":return "时区与网络环境干净、无第三方残留"
        case "claude_auth":        return "已登录官方正版 Claude 账号"

        case "hygiene_keychain":   return "系统密码本无旧版 Claude 凭证残留"
        case "hygiene_cache":      return "电脑无旧 Claude 残留、指纹及高危轮询软件"
        default:                   return item.title
        }
    }

    // Friendly check item subtitle (omits cryptic CLI/config syntax when passing!)
    static func itemDetail(_ item: CheckItem, mode: DisplayMode) -> String {
        guard mode == .plain else { return item.detail }
        if item.status == .checking { return "正在帮你检查..." }

        // Keep IP-bearing items intact (with simpler prefix) so SpoilerValue keeps masking them!
        switch item.id {
        case "script_exists":
            if item.status == .pass {
                if item.detail.contains("原有 VPN") {
                    return "已开启满血与防漏加固（当前用你原有的 VPN 节点）"
                }
                return item.detail.replacingOccurrences(of: "静态住宅 IP:", with: "当前专属地址:")
            }
            return "尚未开启 AI 加固规则（无需独享 IP 也能一键配好）"
        case "live_claude":
            return item.status == .pass
                ? humanizeTrace(item.detail, prefix: "当前出口 ")
                : "还没连上合规海外专线，请点右侧刷新或检查节点"
        case "live_gpt":
            return item.status == .pass
                ? humanizeTrace(item.detail, prefix: "当前出口 ")
                : "还没连上合规海外专线，请点右侧刷新或检查节点"
        case "live_daily":
            return item.status == .pass
                ? humanizeTrace(item.detail, prefix: "日常出口 ")
                : "日常流量可能误走了独享专线，请检查代理模式"
        default: break
        }

        if item.detail.contains("未安装 Claude") {
            return "本机未安装命令行版 Claude（只用网页版完全可以忽略）"
        }

        if item.status == .pass {
            switch item.id {
            case "clash_installed":    return "代理软件运行正常"
            case "clash_mode_lan":     return "AI 走专线，日常网站走原网络，互不干扰"
            case "clash_ipv6_dns":     return "实测系统域名解析已由防漏通道真实接管"
            case "clash_tun":          return "不仅保护浏览器，桌面软件和终端也能保护到"
            case "clash_perf":         return "响应更快，长对话不容易中途断线"
            case "ai_fail_closed":     return "专线万一故障直接拦截，绝不偷偷换 IP"
            case "iproyal_socks5":     return item.detail.contains("未启用独享") ? "当前走原有 VPN 节点，如需更强防封可随时可选升级" : "已避开容易断开的错误通道"
            case "ai_quic":            return "防卡顿通道 + 浏览器/AI 精准 WebRTC 防漏（不误伤微信和会议）"
            case "metacubex_mrs":      return "三大 AI 官网名单均为最新，每天自动更新"
            case "extra_ai_rules":     return "常用软件、隐藏接口和实名认证页全部覆盖"
            case "mac_ipv6":           return "就算切手机 5G 热点也不会暴露国内地址"
            case "local_port_proxy":   return "本地通道畅通，系统代理已开启"
            case "claude_wrapper_path":return "没开代理会自动拦截，避免意外裸连"
            case "claude_wrapper_lock":return "已锁定防误删，官方升级不会冲掉保护"
            case "claude_settings_env":return "已对齐海外时区与英文区域，已关闭遥测与报错上报"
            case "claude_auth":        return "官方正版账号已登录，状态正常"
            case "hygiene_keychain":   return "很干净，没有旧账号历史记录"
            case "hygiene_cache":      return "很干净，无旧桌面缓存、旧指纹或高危轮询软件"
            default:                   return "状态正常"
            }
        }

        // Plain-language issue description
        switch item.id {
        case "clash_installed":    return "未检测到代理软件运行，请先打开 Clash Verge"
        case "clash_mode_lan":
            return (item.status == .warn && item.detail.contains("临时共享中"))
                ? "当前处于手机 KYC 临时共享中（未改动原配置，用完点一键还原）"
                : "请把代理软件顶部改成「规则模式」并关闭局域网共享"
        case "clash_ipv6_dns":
            return item.status == .warn
                ? "配置已写好，但实测系统域名还没走虚拟防漏通道，请确认 Clash TUN 已打开"
                : "防泄露设置还没生效，点右侧按钮一键配好"
        case "clash_tun":          return "全电脑接管开关未完全就绪，建议点右侧修复"
        case "clash_perf":         return "还没开启网速优化，点右侧一键提升响应速度"
        case "ai_fail_closed":     return "还没开启断线保护，有切回普通节点风险"
        case "iproyal_socks5":     return "当前连接方式不稳定，点右侧一键切换为稳定模式"
        case "ai_quic":
            return item.detail.contains("WebRTC")
                ? "防卡顿已开启，建议点右侧一键补上 WebRTC 防漏保护"
                : "还没开启防卡死与 WebRTC 防漏保护，点右侧一键补上"
        case "metacubex_mrs":      return "AI 官网名单需要更新，点右侧一键同步"
        case "extra_ai_rules":     return "部分兜底保护规则缺失，点右侧一键补全"
        case "mac_ipv6":           return "备用网络未关闭，连手机热点时可能暴露真实位置"
        case "local_port_proxy":   return "代理开关没打开，请确认代理软件已开启「系统代理」"
        case "claude_wrapper_path":return "还没安装防误连保护壳，点右侧一键加锁"
        case "claude_wrapper_lock":return "保护壳还没上防覆盖锁，点右侧一键加锁"
        case "claude_settings_env":
            return item.status == .warn
                ? "基础防漏已就绪，建议点右侧一键补齐英文区域与关遥测/报错"
                : "时区或代理参数不完整，点右侧一键修好"
        case "claude_auth":        return "尚未登录官方正版 Claude 账号"
        case "hygiene_keychain":   return "检测到旧版桌面端密码本残留，建议一键清理"
        case "hygiene_cache":
            return item.detail.contains("高频额度轮询")
                ? "检测到第三方高频额度轮询工具，容易触发 Claude 风控，建议退出停用"
                : "检测到旧版桌面缓存 / 指纹或锁文件残留，建议一键清理"
        default:                   return item.detail
        }
    }

    // Friendly guidance when failing or warning
    static func itemGuidance(_ item: CheckItem, mode: DisplayMode) -> String {
        guard mode == .plain else { return item.guidance }
        switch item.id {
        case "clash_installed":    return "请先安装并打开 Clash Verge 软件，导入你平时用的普通节点。"
        case "clash_mode_lan":
            return (item.status == .warn && item.detail.contains("临时共享中"))
                ? "过完手机 KYC 后，去左侧「填写 / 改专线 → 第 4 步」点「KYC 完成 · 一键还原」即可恢复。"
                : "点右侧按钮自动帮你改为「规则模式」并关闭局域网共享。"
        case "clash_ipv6_dns":
            return item.status == .warn
                ? "打开 Clash Verge 确认「TUN 模式」处于开启状态，然后点右上角「再查一遍」。"
                : "点右侧「一键配好」，自动帮你关闭容易泄密的设置。"
        case "clash_tun":          return "在代理软件里打开「TUN 虚拟网卡」开关，或点右侧「一键配好」升级速度更快的模式。"
        case "clash_perf":         return "点右侧「一键配好」，自动开启并发提速与防断线保活。"
        case "script_exists":      return "切到左侧「填写 / 改专线」，可直接点「一键配好」（原有 VPN 或独享宽带均可）。"
        case "ai_fail_closed":     return "点右侧「一键配好」，确保专线断掉时直接拦截，绝不混用普通节点。"
        case "iproyal_socks5":     return "千万不要填 12323 端口（连 Claude/Gemini 会中断），点右侧一键改回稳定的 12324。"
        case "ai_quic":            return "点右侧「一键配好」，防止 AI 网页卡死，并精准阻断浏览器/AI 的 WebRTC 泄露（不影响微信/飞书/腾讯会议/Zoom）。"
        case "metacubex_mrs":      return "点右侧「更新名单」，把最新的 GPT / Claude / Gemini 网址名单同步下来。"
        case "extra_ai_rules":     return "点右侧「一键配好」，补齐桌面客户端和身份认证页的保护规则。"
        case "mac_ipv6":           return "点右侧「一键关闭」（系统可能会弹出开机密码框，输入即可）。"
        case "local_port_proxy":   return "打开 Clash Verge 软件，确认「系统代理」开关处于开启状态。"
        case "live_claude", "live_gpt":
            return "实测还没走到你的合规海外专线，请先确认代理软件是「规则模式」且节点可用，再点右侧刷新。"
        case "live_daily":         return "刷普通网页也在用独享专线会浪费流量，请检查代理软件是不是误开了「全局模式」。"
        case "claude_wrapper_path", "claude_wrapper_lock":
            return "点右侧「一键加锁」，自动给命令行工具套上防误连保护并对齐出口时区。"
        case "claude_settings_env":
            return item.status == .warn
                ? "点右侧「一键加锁」，无痛追加官方隐私开关（关闭遥测与错误上报）与英文区域（LC_ALL），不影响自动更新。"
                : "点右侧「一键加锁」，自动对齐出口时区、英文区域、关闭遥测上报并清除中转残留。"
        case "claude_auth":        return "首次登录请切到左侧「填写 / 改专线」，按底部指引在独立指纹浏览器中完成授权。"
        case "hygiene_keychain":   return "点右侧「一键清理」，安全清掉旧版软件痕迹，不会影响你现在登录的账号。"
        case "hygiene_cache":
            return item.detail.contains("高频额度轮询")
                ? "建议退出第三方高频轮询 Claude 额度的软件，避免频繁刷 OAuth 触发风控。"
                : "点右侧「清理缓存」，安全删除旧版桌面端缓存、旧设备指纹与死锁文件。"
        default:                   return item.guidance
        }
    }

    private static func humanizeTrace(_ raw: String, prefix: String) -> String {
        raw
            .replacingOccurrences(of: "ip=", with: prefix)
            .replacingOccurrences(of: "loc=US", with: "美国")
            .replacingOccurrences(of: "loc=JP", with: "日本")
            .replacingOccurrences(of: "loc=GB", with: "英国")
            .replacingOccurrences(of: "loc=DE", with: "德国")
            .replacingOccurrences(of: "loc=SG", with: "新加坡")
            .replacingOccurrences(of: "loc=CA", with: "加拿大")
            .replacingOccurrences(of: "loc=AU", with: "澳大利亚")
            .replacingOccurrences(of: "loc=FR", with: "法国")
            .replacingOccurrences(of: "loc=NL", with: "荷兰")
            .replacingOccurrences(of: "loc=KR", with: "韩国")
            .replacingOccurrences(of: "loc=HK", with: "香港")
            .replacingOccurrences(of: "loc=TW", with: "台湾")
            .replacingOccurrences(of: "loc=", with: "地区:")
            .replacingOccurrences(of: "colo=", with: "节点:")
    }
}
