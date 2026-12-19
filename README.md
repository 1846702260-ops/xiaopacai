# 小趴菜 v2.5.0 · Hermes Agent 与 nanoMuse for iPhone

[下载小趴菜_v2.5.0.ipa](https://github.com/1846702260-ops/xiaopacai/raw/refs/heads/main/%E5%B0%8F%E8%B6%B4%E8%8F%9C_v2.5.0.ipa) · [SHA-256](SHA256SUMS) · [macOS 构建](https://github.com/1846702260-ops/xiaopacai/actions/workflows/ios.yml)

Flutter 3.32.8，支持 iOS 16 及以上的 iPhone。下载后使用自己的证书与描述文件签名，确保签名工具同时处理 App.framework 和 Flutter.framework。升级建议保持原签名团队和包名。旧版通用模型配置可继续使用，点宠物下方的名字即可管理多个连接。

<p><img src="docs/Scroll.png" alt="滚动中的聊天与五键底栏" width="31%"> <img src="docs/Editor.png" alt="多行草稿" width="31%"> <img src="docs/Actions.png" alt="右上角菜单" width="31%"></p>

## 聊天快捷操作

右滑或轻点左上角打开抽屉，左滑或轻点露出的页面关闭。输入框「＋」打开附件面板，可拍照、选相册图片、复用最近发送的图片、导入文本文件或从视频等距提取四帧拼图。轻点「显示最近照片和视频」授权预览近期缩略图，可仅开放部分照片。未授权时仍可通过「查看全部」使用系统选择器。每次最多可附六张图片，发送前可分别移除，发送前后均可点开缩放、横滑切换。纯图片消息不附加文字，模型需支持相应的图片数量和格式。视频在设备上处理，原片与声音不会发给模型。

麦克风左边的叠层图标用于切换已保存的模型，选中项带勾。切换会新建对话并保留待发内容。离线时也能先选图片，发送前需接入支持图片的模型。

<p><img src="docs/Drawer.png" width="31%" alt="推移抽屉"> <img src="docs/Attachments.png" width="31%" alt="附件面板"> <img src="docs/QuickModels.png" width="31%" alt="模型切换"></p>

## nanoMuse 工作台

小趴菜通过 HTTPS 复用 [nanoMuse 1.0.11 官方运行时](https://github.com/nano-muse/nanoMuse/tree/85b5b789224bc308ec37446fdecffdcc2afab07e)（GPL-3.0-or-later）。服务端独立部署，Flutter 客户端通过 App API 与它通信。IPA 中不包含 Python 运行时。

本仓库通过 Git 子模块固定上游源码。右上角「···」可以打开 nanoMuse 工作台，绑定远程会话后可在这里重命名。服务端按上游 [许可证](https://github.com/nano-muse/nanoMuse/blob/85b5b789224bc308ec37446fdecffdcc2afab07e/LICENSE) 和 [版权声明](https://github.com/nano-muse/nanoMuse/blob/85b5b789224bc308ec37446fdecffdcc2afab07e/NOTICE) 独立分发。

在 Linux 或 macOS 主机上使用 Python 3.11 以上版本和 Git。脚本会在用户数据目录创建虚拟环境，安装固定版本并生成配置，默认绑定 127.0.0.1 的 8787 端口。请先设置独立的长随机服务令牌和自己的模型密钥。默认模型读取 DEEPSEEK_API_KEY，其他提供商可编辑 ~/.local/share/pacai-runtime/config.toml。密钥不要提交到 Git。

```bash
git submodule update --init -- runtime/nanoMuse
# 通过环境变量注入 NANOMUSE_SERVER_TOKEN 和 DEEPSEEK_API_KEY
bash runtime/serve.sh
```

开发者可在已安装 Flutter 的环境下运行 `bash runtime/serve.sh check`。此命令在临时目录启动实际 nanoMuse 服务和本地模拟模型，运行 Dart 客户端收发、会话改名、记忆与目标检查，退出后删除临时数据。它不会使用日常对话或真实模型密钥。

1. 参阅[自托管文档](https://github.com/nano-muse/nanoMuse/blob/85b5b789224bc308ec37446fdecffdcc2afab07e/docs/self-hosting.md)，部署 app 服务，配置模型和 NANOMUSE_SERVER_TOKEN，使用受信任证书的 HTTPS 反向代理。只连接你信任的服务器。
2. 点抽屉「nanoMuse」，输入服务根地址（例如 https://muse.example.com ）和服务令牌。不要把令牌放在网址中。测试会读取会话列表。保存后令牌留在 iOS 钥匙串。使用已有连接时，在叠层按钮切换即可。
3. 在聊天页发消息会创建独立旁聊。要延续已有主聊天，请在「工作台 → 远程会话」打开目标会话。支持图片上传、查看处理状态、一次性审批与停止。离开页面后服务端可能继续运行，重新打开远程会话即可刷新最近 100 条事件。远端历史中未缓存的附件显示占位文字。
4. 从动态、点子和目标进入相应服务端列表。在工作台管理长期记忆和目标、创建每日 08:00 提醒（服务端时区）、查看技能和文件路径、将点子或技能带入聊天。使用服务时，消息、附件和需要保存的资料会发送至所选运行时。抽屉空间只在本机归类对话，删除空间保留原对话。

<p><img src="docs/DraftPhotos.png" width="31%" alt="多图草稿"> <img src="docs/NanoMuse.png" width="31%" alt="nanoMuse 工作台"></p>

## 五个页面

参考 [Muse from Meta 的公开页面](https://apps.apple.com/us/app/id6760173601) 中的灵感、任务和审批功能，结合 Hermes 与本地笔记设计了五个入口。底栏从左到右为聊天、动态、点子、目标、资源库。轻点或横滑切换。再次轻点聊天可滚动到最新消息。顶栏右侧的波形按钮可启动语音对话。

- 聊天 · 在顶栏与宠物互动，引用消息、复制代码、分享文字或保存收藏。
- 动态 · 回看本机对话与目标进展。点击继续聊，或点爱心收藏内容。这里没有接入外部新闻源。
- 点子 · 选择旅行、购物等模板，修改提示词后再发送。
- 目标 · 管理本地待办，查看 Hermes 执行记录。本地待办不会自动发送给代理。
- 资源库 · 管理会话、收藏、笔记和聊天图片。可导入不超过 64 KB 的 UTF-8 文本文件，支持 TXT、Markdown、CSV 和 JSON。通过聊天「＋」导入时会填入草稿，发送前请检查是否包含隐私信息。

<p><img src="docs/Home.png" width="31%" alt="首页"> <img src="docs/Feed.png" width="31%" alt="动态"> <img src="docs/Ideas.png" width="31%" alt="点子"></p>
<p><img src="docs/Tasks.png" width="31%" alt="目标"> <img src="docs/More.png" width="31%" alt="资源库"> <img src="docs/Chat.png" width="31%" alt="聊天"></p>

## 主题与宠物

点右上角「… → 设置」或「资源库 → 设置」。选择极光、纯黑、紫暮、深海，拖动滑块自定义强调色和背景浓度。可为宠物改名、调整大小、切换芽芽、月兔或橘猫。点它会弹跳，拖动让它跟随手指，长按打开互动菜单。

## 添加模型

1. 点宠物下方的名字，或打开「资源库 → 模型与连接」。选择 OpenAI、DeepSeek、阿里云、Google、OpenRouter、月之暗面、硅基流动、智谱 AI 或自定义兼容接口。
2. 核对 HTTPS 地址，输入自己的 API Key。停顿约一秒后会向上方服务商发送密钥查询模型列表。查询不附带聊天记录。请仅向可信服务填写密钥。
3. 点「获取模型」后直接展示服务商返回的型号。点击一行勾选并自动填入模型 ID，超过四项时点「搜索全部」查找其他型号。服务商返回的列表可能包含语音、嵌入等非聊天模型，也可能不提供列表。可直接手填已知的聊天模型 ID。
4. 按需调整思考强度。默认沿用服务端设置。点「测试模型」会发送一句简短请求，可能产生费用。确认回复后点「保存并使用」。切换连接会新建对话。
5. 进入已保存连接右侧的菜单可修改、重新测试或移除。遇到钥匙串权限错误，请核对自签团队和应用标识。更换服务地址时请重新填写密钥。

<p><img src="docs/Models.png" width="31%" alt="服务商"> <img src="docs/Model.png" width="31%" alt="添加连接"> <img src="docs/AvailableModels.png" width="31%" alt="可选型号"></p>

## 连接到自己的 Hermes

手机负责交互，[Hermes Agent](https://github.com/NousResearch/hermes-agent) 在你的电脑或服务器上运行模型和工具。只安装 IPA 即可体验离线话题和宠物。在线任务需要另行部署并配置 Hermes 的模型、工具和 API Server。

1. 在主机的 `~/.hermes/.env` 中设置 `API_SERVER_ENABLED=true` 和 `API_SERVER_KEY`。可用 `openssl rand -hex 32` 生成随机密钥。不要把密钥写进仓库、聊天或 URL。
2. 执行 `hermes gateway`，已有服务则重启。默认监听 `127.0.0.1:8642`。参见[上游 API Server 文档](https://github.com/NousResearch/hermes-agent/blob/main/apps/docs/content/en/user-guide/features/api-server.md)。
3. 让手机通过受信任的 HTTPS 地址访问该服务。推荐私网 VPN 和 HTTPS 反向代理，保留 Authorization、/api 和 /v1 路径，关闭 SSE 响应缓冲。请勿将无认证的网关或本地终端直接暴露到公网。使用 Tailscale 时，可在主机已加入同一私网且启用 HTTPS 后通过 `tailscale serve --bg http://127.0.0.1:8642` 获取私网 HTTPS 地址。手机需连接同一私网。
4. 在手机进入「资源库 → 模型与连接 → Hermes Agent」，输入 HTTPS 根地址或以 /v1 结尾的地址，以及主机上的 `API_SERVER_KEY`。这是网关密钥，和模型供应商密钥不同。不要填手机自己的 localhost 或主机的 Dashboard 地址。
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


**iPhone 模拟器**　[交互检查](https://github.com/1846702260-ops/xiaopacai/actions/workflows/simulator.yml) 使用单独的测试入口，点按聊天编辑器后等待四秒，检查系统键盘高度与焦点，并用测试值验证钥匙串。发布包只使用 lib/main.dart 入口。


**nanoMuse 协议联调**　在安装了上述 nanoMuse 版本及其依赖的独立 Python 环境中运行 `python tool/nanomuse_fixture.py`，并将 Dart 加入 PATH。测试仅在本机临时端口启动官方运行时，使用临时目录、随机令牌和 MockLLM，验证会话、纯图片、目标、记忆、提醒和列表端点。
