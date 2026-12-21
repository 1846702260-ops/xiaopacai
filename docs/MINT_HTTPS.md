# 给现有 nanoMuse 运行时增加 HTTPS 入口

适用于已经通过本机健康和鉴权检查的 [Mint 服务](MINT.md)。域名和公网地址由部署方提供。示例用 muse.example.com，占位符必须替换。已有 SSH 隧道、主站和根域名记录保持不变。不要重复安装运行时。以下示例针对支持 TOML 的 frp，先核对版本。

## 一条独立的私有通道

- 在 DNS 添加未占用的专用子域名 A 记录指向 VPS。不要添加不可用的 AAAA。VPS 侧仅需现有 frps 控制端口和 HTTPS 所需的 443，HTTP 证书验证可能需要 80。不要对公网开放 8787、18787。
- 创建独立的 frpc 客户端及系统服务，沿用当前 frps 的认证方式、端口、可信 CA 和主机名校验。VPS 访问端也作为 frpc 客户端连接同一个 frps。不要把已有 SSH 的 frpc 配置整份复制过去，以免重复注册。若已有 user 命名空间，两端使用相同 user。使用现有的安全渠道同步独立随机 STCP 密钥，保存在权限 600 的文件中，不复用服务令牌或 frps 登录密钥。
- 在 Mint 的独立 frpc 配置中加入以下片段。已有公共连接参数置于片段之前。

```toml
[[proxies]]
name = "pacai-muse"
type = "stcp"
secretKey = "REPLACE_WITH_PRIVATE_RANDOM_KEY"
localIP = "127.0.0.1"
localPort = 8787
transport.useEncryption = true
```

在 VPS 的独立 frpc 配置中加入访问端片段。确认 18787 未占用。

```toml
[[visitors]]
name = "pacai-muse-visitor"
type = "stcp"
serverName = "pacai-muse"
secretKey = "REPLACE_WITH_PRIVATE_RANDOM_KEY"
bindAddr = "127.0.0.1"
bindPort = 18787
transport.useEncryption = true
```

分别用 frpc verify -c 配置文件路径 校验后启用新服务。VPS 上用 curl -fsS http://127.0.0.1:18787/api/health 验证，预期 ok 和 auth 均为 true。若反代运行在容器中，容器自身的回环地址无法访问宿主机访客端口，请使用受限的私有网络，不得改用公网绑定。

## HTTPS 反代

复用现有 TLS 网关。下面是 Caddy 的独立站点示例，使用 Nginx 时同样保留路径、Authorization 和请求体，读超时至少 60 秒。不要记录令牌、请求体或查询字符串。证书由可信 CA 签发。若不信任中转机，应改用端到端 TLS 直达 Mint，避免中转机读取服务令牌或模型密钥。

```caddyfile
muse.example.com {
    @allowed path /api/health /api/threads /api/threads/* /api/connections /api/connections/llm /api/connections/llm/test /api/settings /api/goals /api/goals/* /api/memory /api/memory/* /api/reminders /api/reminders/* /api/approvals/* /api/files /api/files/upload /api/skills /api/ideas /api/feed
    handle @allowed {
        reverse_proxy 127.0.0.1:18787
    }
    handle {
        respond 404
    }
}
```

先备份和校验现有配置再平滑加载。外网验证 /api/health 为 200 且 auth 为 true，/api/goals 不带令牌应为 401，带令牌应为 200。不要把令牌写入 URL。先用手机蜂窝网络在「模型与连接 → nanoMuse」输入 HTTPS 根地址（不带 /api）及服务令牌，点测试连接。只向操作人报告域名、状态码和错误类型。

## 使用与撤回

在手机上先保存 Chat Completions 模型，然后切换到 nanoMuse。打开「切换模型 → 小主机默认模型」。确认同步会覆盖后端默认连接、重设工具模式为自动并清空模型代理。此操作不会同步个人聊天和推理偏好，模型密钥会传给主机。若主机原有专用代理或重要配置，请先在主机上备份。测试按钮发送一次付费模型请求。手机直连通过切换模型新建会话，断线不会自动转发原会话。同步失败先刷新确认状态，避免重复操作。

要撤回接入，移除该站点与专用 DNS 记录，停用新增的两个 frpc 服务即可。若服务令牌曾泄漏，在 Mint 本机更换 /etc/pacai-mint.env 的 NANOMUSE_SERVER_TOKEN 并重启 pacai-mint.service，再在手机更新。
