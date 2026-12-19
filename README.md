# 小趴菜 v2.2.0 · Hermes Agent for iPhone

[下载小趴菜_v2.2.0.ipa](https://github.com/1846702260-ops/xiaopacai/raw/refs/heads/main/%E5%B0%8F%E8%B6%B4%E8%8F%9C_v2.2.0.ipa) · [SHA-256](SHA256SUMS) · [macOS 构建](https://github.com/1846702260-ops/xiaopacai/actions/workflows/ios.yml)

Flutter 3.32.8，支持 iOS 16 及以上的 iPhone。下载后使用自己的证书与描述文件签名，确保签名工具同时处理 App.framework 和 Flutter.framework。升级建议保持原签名团队和包名。旧版通用模型配置可继续使用，点顶部模型名即可管理多个连接。

## 五个页面

参考 [Muse from Meta 的公开页面](https://apps.apple.com/us/app/id6760173601) 中的灵感、任务和审批功能，结合 Hermes 与本地笔记设计了五个入口。点悬浮底栏切换，滚动时能透过磨砂栏看到后方内容。

- 聊天 · 在顶栏与宠物互动，引用消息、复制代码、分享文字或保存收藏。
- 资料 · 找回会话、收藏和笔记，笔记可转为待办。
- 灵感 · 选择旅行、购物等模板，修改提示词后再发送。
- 任务 · 管理本地待办，查看 Hermes 执行记录。本地待办不会自动发送给代理。
- 更多 · 管理模型、打开 Hermes 工作台或调整个人偏好。

<p><img src="docs/Home.png" width="31%" alt="首页"> <img src="docs/Archive.png" width="31%" alt="资料"> <img src="docs/Ideas.png" width="31%" alt="灵感"></p>
<p><img src="docs/Tasks.png" width="31%" alt="任务"> <img src="docs/More.png" width="31%" alt="更多"> <img src="docs/Chat.png" width="31%" alt="聊天"></p>

## 添加模型

进入「更多 → 模型与连接」，选预设，填写自己的 API Key，按需调整思考强度。点「测试模型」会向所选服务发送简短请求，可能产生少量费用。确认回复后点「保存并使用」。切换连接时会新建对话。

预设包括 GPT-5 mini、GPT-4.1 mini、DeepSeek V4 Flash / Pro、通义千问 Plus、Gemini 2.5 Flash 和通过 OpenRouter 接入的 Claude Sonnet 4.6。也可以添加兼容接口。默认沿用服务端思考设置，其他档位根据模型显示，实际支持取决于服务端。

<p><img src="docs/Models.png" width="31%" alt="预设"> <img src="docs/Model.png" width="31%" alt="添加连接"> <img src="docs/Settings.png" width="31%" alt="设置"></p>

## 连接到自己的 Hermes

手机负责交互，[Hermes Agent](https://github.com/NousResearch/hermes-agent) 在你的电脑或服务器上运行模型和工具。只安装 IPA 即可体验离线话题和宠物。在线任务需要另行部署并配置 Hermes 的模型、工具和 API Server。

1. 在主机的 `~/.hermes/.env` 中设置 `API_SERVER_ENABLED=true` 和 `API_SERVER_KEY`。可用 `openssl rand -hex 32` 生成随机密钥。不要把密钥写进仓库、聊天或 URL。
2. 执行 `hermes gateway`，已有服务则重启。默认监听 `127.0.0.1:8642`。参见[上游 API Server 文档](https://github.com/NousResearch/hermes-agent/blob/main/apps/docs/content/en/user-guide/features/api-server.md)。
3. 让手机通过受信任的 HTTPS 地址访问该服务。推荐私网 VPN 和 HTTPS 反向代理，保留 Authorization、/api 和 /v1 路径，关闭 SSE 响应缓冲。请勿将无认证的网关或本地终端直接暴露到公网。使用 Tailscale 时，可在主机已加入同一私网且启用 HTTPS 后通过 `tailscale serve --bg http://127.0.0.1:8642` 获取私网 HTTPS 地址。手机需连接同一私网。
4. 在手机进入「更多 → 模型与连接 → Hermes Agent」，输入 HTTPS 根地址或以 /v1 结尾的地址，以及主机上的 `API_SERVER_KEY`。这是网关密钥，和模型供应商密钥不同。不要填手机自己的 localhost 或主机的 Dashboard 地址。
5. 点击「测试连接」校验 /v1/models 和 /v1/capabilities，再点「保存并使用」。在首页发送一句“请只回复连接成功”，验证模型能工作。工具在网关主机执行，可在服务端配置沙箱和审批策略。

## 手机上能做什么

- **任务**　发送消息创建 /v1/runs 任务。查看工具进度和流式回复，输入文字后点「追加指令」调整进行中的任务，点方块请求停止。点击回复下方的执行记录可查看任务编号和已收到的步骤。Token 数由服务器提供。
- **审批**　当网关发出审批请求时，确认具体操作后可选「允许一次」或「拒绝」。允许操作需二次确认。网关自行决定哪些工具需要审批。
- **恢复**　切换会话、断网或切到后台不代表服务器任务停止。返回「工作台」选择未结束任务重新连接。连接恢复依赖服务器保留的任务状态。关闭流式输出后改为轮询，可能看不到中途工具事件。
- **远程会话**　查看网关返回的会话，打开最近 100 条记录中的用户与助手消息，继续原会话。部分其他平台持有的会话可能只允许查看。删除本地记录不会删除网关历史。
- **技能与工具**　查看已安装技能、工具集和启用状态。点技能将请求写进输入框，补充要求后自行发送，是否调用由 Hermes 判断。
- **宠物**　轻点跳跃，拖动跟随，长按打开陪伴菜单。录音、思考、朗读对应不同表情。设置可控制待机动画、聊天宠物、触感、字体大小、角色偏好、朗读速度和进度提示。
- **通用模型**　使用兼容 OpenAI Chat Completions 的完整 HTTPS 地址、模型名称和 API Key。通用模式发送最近 16 条消息和其中的图片。Hermes 模式按服务器会话编号续聊，图片需要网关和模型都支持。
- **语音**　麦克风用于普通话听写，波形按钮进入逐轮语音对话，确认后发送。语音识别可能由 Apple 处理。

<p><img src="docs/Agent.png" width="31%" alt="Hermes 首页"> <img src="docs/Hub.png" width="31%" alt="工作台"> <img src="docs/Voice.png" width="31%" alt="语音"></p>

截图来自 Flutter 组件测试，使用模拟连接、语音回调和示例内容。密钥存入 iOS 钥匙串，会话及偏好保存在本机。远程工具、图片和模型请求均会向你配置的服务发送数据。切换连接后推荐新建会话。401 / 403 请检查网关密钥与权限，404 请核对地址和版本。旧版网关若只有 Chat Completions 可选择通用模式，专属工作台需要新版接口。

## 构建和验证

在装有 Flutter 和 Xcode 的 Mac 上运行以下命令。iOS 原生桥接位于 `ios/Runner/AppDelegate.m`，Flutter 交互和 Dart 网络层位于 `lib/`。

```sh
flutter pub get
flutter analyze
flutter test
bash build.sh
```

本地构建产物为 `build/Pacai.ipa`。在仓库根目录运行 `python3 test/package.py` 可验证仓库成品的哈希、版本、CPU 架构、Flutter 引擎和场景资源。

**协议联调** 使用 [Hermes 上游 050b618](https://github.com/NousResearch/hermes-agent/tree/050b618bfbc732d0c5c8ad3994a3bd121758d752)。在安装了这个版本的 Hermes 与 aiohttp 的 Python 环境中执行 `python tool/hermes_fixture.py`，需要 PATH 中包含 Dart。测试在回环地址启动上游 API Server，用模拟代理代替模型与工具执行，验证能力发现、两轮会话、工具事件、增量回复、拒绝审批、追加指令和停止请求。未接入个人网关，真机自签、系统权限、语音及真实模型执行仍需实测。
