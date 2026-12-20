# 小趴菜 v4.0.0 · iPhone 完整版

[下载未签名 IPA](https://github.com/1846702260-ops/xiaopacai/releases/download/v4.0.0/Pacai-v4.0.0.ipa) · [SHA-256](SHA256SUMS) · [完整构建](https://github.com/1846702260-ops/xiaopacai/actions/workflows/full.yml) · [旧版 v2.5.0](https://github.com/1846702260-ops/xiaopacai/releases/tag/v2.5.0)

适用于 iOS 16 及以上的 arm64 设备。以 [nanoMuse iOS 1.0.12 源码](https://github.com/nano-muse/nanoMuse/tree/b5fe247f916ec0779dd750a808b393ad785a9240/android/src/ios) 为应用工程，嵌入 Flutter 3.32.8 的小趴菜界面。内置原生智能体、iSH、Alpine 文件系统、FFmpeg、语音活动检测和三个系统扩展。没有内置大语言模型权重。原生聊天需要配置模型服务商或登录可用账户，可独立于 Python 服务使用。

## 从五个页签开始

1. **聊天**　打开即用快捷聊天，可连接 Hermes、通用模型或自托管 nanoMuse。左上角星光按钮切到智能对话，叠页按钮回到对应的本地内容。点输入框的模型按钮可查看智能对话的当前型号，点旁边的调节按钮直接选择。首次连接可在「模型与连接」里横滑找到「连接向导」。
2. **动态和点子**　直接浏览 nanoMuse 动态、讨论帖子、将点子转为目标或定时任务。叠页按钮可查看本机动态和提示词模板。
3. **目标**　智能目标和本机待办共用一页。页面显示未完成总数和前三条待办，轻点圆圈即可完成。点「我的待办」查看全部、编辑或撤销完成。打开待办、资料或消息可以带入智能对话，确认后才会发送文字。
4. **资源库**　默认查看智能对话的文件和媒体。点叠页按钮可查看快捷聊天的收藏、笔记、图片和「全部工具」。也可从聊天右上角「···」搜索工具，包括设备、权限、技能、网络、存储和终端。
5. **会话与设置**　左上角打开共用抽屉，可搜索两类聊天的标题。底部齿轮打开设置，叠页图标进入空间与快捷会话管理。左上角星光或叠页可以切换当前页签的内容来源，应用在本次运行中记住各页选择。

快捷聊天保留已有的数据、密钥和附件。智能对话使用 nanoMuse 原来的账户、服务商与权限。两者共享导航、模型选择入口、主题和内置宠物形象，密钥不会自动从一套服务复制到另一套服务。切换时保留原草稿。智能对话使用自定义视频或形象时，会优先显示该形象。使用 Linux、设备连接和文件共享前，请核对权限范围和目标设备。

### 快捷聊天组件预览

以下图片来自 Flutter 组件测试，完整安装包由 SwiftUI 提供统一底栏和抽屉。

<p><img src="docs/Scroll.png" width="31%" alt="滚动中的聊天"> <img src="docs/Native.png" width="31%" alt="工具搜索"> <img src="docs/Actions.png" width="31%" alt="更多操作"></p>

## 动态刷新和发热控制

支持 ProMotion 的 iPhone 在滚动、抽屉拖动等交互中由系统动态调度，最高 120 Hz。普通 60 Hz 屏幕、系统「限制帧速率」、低电量模式和温度保护都会影响实际刷新率。应用不会常驻计时器来维持高帧率。

- 首页入场约 3 秒后停止装饰动画，点击宠物仍有反馈。语音输入和朗读期间保留状态提示。原生语音指示器最多每秒更新 30 次。
- iOS 报告热状态达到 fair 或开启低电量模式时，降低 Flutter 实时模糊和动画负载，原生流式文字直接显示。系统恢复后自动解除。此策略读取系统状态，不读取电池温度。
- 通用接口和 Hermes 的流式文字合并排版，正常约 33 毫秒一次，节能时约 80 毫秒一次。最终回复直接显示，触控和列表滚动不受文字更新间隔限制。

### 性能回归验证

运行 `flutter test --dart-define=PACAI_FULL=true` 检查静置动画回调、原生页遮挡、热状态切换、宠物互动和流式输出。界面测试仅验证调度行为。真机对比建议使用相同机型、亮度和会话，断开充电，冷却至相同初始状态，在 Instruments 中用 Animation Hitches 和 Energy Log 分别记录静置 60 秒、连续滚动 30 秒、长回复 5 分钟的卡顿与能耗。120 Hz 下单帧时间预算约 8.33 毫秒。比较 v3.0.0 与 v4.0.0 时保持系统设置一致。

## 自签注意事项

安装前备份旧版数据。保持原签名团队和包名 com.xiaopacai.pocket 才有机会继续读取旧版沙盒和钥匙串。使用能处理所有内嵌 framework、动态库与扩展的签名工具，分别签名 ShareExtension、FileProvider、AgentWidget 和主程序。应用与扩展需要匹配各自的描述文件。共享容器标识为 group.com.xiaopacai.pocket。没有 App Groups 时原生聊天目录回退到应用内，跨进程共享、文件提供器和小组件可能不可用。CloudKit、健康、家庭、NFC、后台任务等受证书、账号与系统权限限制。普通自签不能保证这些授权。不要直接照搬上游签名。

## 聊天快捷操作

右滑或轻点左上角打开抽屉，左滑或轻点露出的页面关闭。输入框「＋」打开附件面板，可拍照、选相册图片、复用最近发送的图片、导入文本文件或从视频等距提取四帧拼图。轻点「显示最近照片和视频」授权预览近期缩略图，可仅开放部分照片。未授权时仍可通过「查看全部」使用系统选择器。每次最多可附六张图片，发送前可分别移除，发送前后均可点开缩放、横滑切换。纯图片消息不附加文字，模型需支持相应的图片数量和格式。视频在设备上处理，原片与声音不会发给模型。

麦克风左边的叠层图标用于切换已保存的模型，选中项带勾。切换会新建对话并保留待发内容。离线时也能先选图片，发送前需接入支持图片的模型。

<p><img src="docs/Drawer.png" width="31%" alt="快捷会话管理"> <img src="docs/Attachments.png" width="31%" alt="附件面板"> <img src="docs/QuickModels.png" width="31%" alt="模型切换"></p>

## 可选的 nanoMuse 远程服务

小趴菜通过 HTTPS 复用 [nanoMuse 1.0.11 官方运行时](https://github.com/nano-muse/nanoMuse/tree/85b5b789224bc308ec37446fdecffdcc2afab07e)（GPL-3.0-or-later）。服务端独立部署，Flutter 客户端通过 App API 与它通信。IPA 中不包含 Python 运行时。

本仓库通过 Git 子模块固定上游源码。快捷聊天右上角「···」可以打开「nanoMuse 远程服务」，绑定远程会话后可在这里重命名。服务端按上游 [许可证](https://github.com/nano-muse/nanoMuse/blob/85b5b789224bc308ec37446fdecffdcc2afab07e/LICENSE) 和 [版权声明](https://github.com/nano-muse/nanoMuse/blob/85b5b789224bc308ec37446fdecffdcc2afab07e/NOTICE) 独立分发。

在 Linux 或 macOS 主机上使用 Python 3.11 以上版本和 Git。脚本会在用户数据目录创建虚拟环境，安装固定版本并生成配置，默认绑定 127.0.0.1 的 8787 端口。请先设置独立的长随机服务令牌和自己的模型密钥。默认模型读取 DEEPSEEK_API_KEY，其他提供商可编辑 ~/.local/share/pacai-runtime/config.toml。密钥不要提交到 Git。

```bash
git submodule update --init -- runtime/nanoMuse
# 通过环境变量注入 NANOMUSE_SERVER_TOKEN 和 DEEPSEEK_API_KEY
bash runtime/serve.sh
```

开发者可在已安装 Flutter 的环境下运行 `bash runtime/serve.sh check`。此命令在临时目录启动实际 nanoMuse 服务和本地模拟模型，运行 Dart 客户端收发、会话改名、记忆与目标检查，退出后删除临时数据。它不会使用日常对话或真实模型密钥。

1. 参阅[自托管文档](https://github.com/nano-muse/nanoMuse/blob/85b5b789224bc308ec37446fdecffdcc2afab07e/docs/self-hosting.md)，部署 app 服务，配置模型和 NANOMUSE_SERVER_TOKEN，使用受信任证书的 HTTPS 反向代理。只连接你信任的服务器。
2. 点快捷聊天「··· → nanoMuse 远程服务」，输入服务根地址（例如 https://muse.example.com ）和服务令牌。不要把令牌放在网址中。测试会读取会话列表。保存后令牌留在 iOS 钥匙串。使用已有连接时，在叠层按钮切换即可。
3. 在聊天页发消息会创建独立旁聊。要延续已有主聊天，请在「工作台 → 远程会话」打开目标会话。支持图片上传、查看处理状态、一次性审批与停止。离开页面后服务端可能继续运行，重新打开远程会话即可刷新最近 100 条事件。远端历史中未缓存的附件显示占位文字。
4. 从动态、点子和目标进入相应服务端列表。在工作台管理长期记忆和目标、创建每日 08:00 提醒（服务端时区）、查看技能和文件路径、将点子或技能带入聊天。使用服务时，消息、附件和需要保存的资料会发送至所选运行时。抽屉空间只在本机归类对话，删除空间保留原对话。

<p><img src="docs/DraftPhotos.png" width="31%" alt="多图草稿"> <img src="docs/NanoMuse.png" width="31%" alt="nanoMuse 工作台"></p>

## 各页的本地内容

参考 [Muse from Meta 的公开页面](https://apps.apple.com/us/app/id6760173601) 中的灵感、任务和审批功能，结合 Hermes 与本地笔记设计了五个入口。底栏从左到右为聊天、动态、点子、目标、资源库。轻点或横滑切换。再次轻点聊天可滚动到最新消息。顶栏右侧的波形按钮可启动语音对话。

- 聊天 · 在顶栏与宠物互动，引用消息、复制代码、分享文字或保存收藏。
- 动态 · 回看本机对话与目标进展。点击继续聊，或点爱心收藏内容。这里没有接入外部新闻源。
- 点子 · 选择旅行、购物等模板，修改提示词后再发送。
- 目标 · 管理本地待办，查看 Hermes 执行记录。本地待办不会自动发送给代理。
- 资源库 · 管理会话、收藏、笔记和聊天图片。可导入不超过 64 KB 的 UTF-8 文本文件，支持 TXT、Markdown、CSV 和 JSON。通过聊天「＋」导入时会填入草稿，发送前请检查是否包含隐私信息。

<p><img src="docs/Scroll.png" width="31%" alt="滚动中的聊天"> <img src="docs/Feed.png" width="31%" alt="动态"> <img src="docs/Ideas.png" width="31%" alt="点子"></p>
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
4. 在手机进入「快捷聊天 → ··· → 模型与思考强度 → Hermes Agent」，输入 HTTPS 根地址或以 /v1 结尾的地址，以及主机上的 `API_SERVER_KEY`。这是网关密钥，和模型供应商密钥不同。不要填手机自己的 localhost 或主机的 Dashboard 地址。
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

完整版使用 [full.yml](.github/workflows/full.yml) 在 macOS 26 上构建。入口脚本为 [full/build.sh](full/build.sh)。在全新检出目录下准备 Xcode、Flutter 3.32.8、Go 1.25 和工作流所列 Homebrew 依赖后执行以下命令。脚本只修改 upstream 里的临时检出，重新构建时请使用新的临时检出。根目录 build.sh 仅能编译旧版独立 Flutter 客户端。

```sh
git clone --no-checkout https://github.com/nano-muse/nanoMuse.git upstream
git -C upstream checkout --detach b5fe247f916ec0779dd750a808b393ad785a9240
git -C upstream submodule update --init --recursive -- android/deps/ish
(cd upstream/android && ./deps/build_lame.sh && ./deps/build_ffmpeg.sh && ./deps/build_ish.sh && ./deps/prepare_alpine_rootfs.sh && ./deps/build_rclone_ios.sh)
flutter pub get
flutter analyze
flutter test --dart-define=PACAI_FULL=true
# 如调整了宠物画法，重新导出三个内置形象
flutter test tool/render_pets.dart
bash full/checks.sh
bash full/build.sh
python3 full/verify.py build/Pacai-v4.0.0.ipa
```

组合应用按 [GPL-3.0-or-later](LICENSE) 发布，见 [NOTICE](NOTICE)。完整修改包括 lib、ios/Runner/AppDelegate.m、full 及工作流。上游完整代码由上述固定提交和 iSH 子模块提供。Flutter 和第三方库保留各自许可。默认不使用 Apple 分发证书。组件测试截图由 Flutter 测试渲染，不能验证真机帧率、原生授权或自签后的行为。

**协议联调** 使用 [Hermes 上游 050b618](https://github.com/NousResearch/hermes-agent/tree/050b618bfbc732d0c5c8ad3994a3bd121758d752)。在安装了这个版本的 Hermes 与 aiohttp 的 Python 环境中执行 `python tool/hermes_fixture.py`，需要 PATH 中包含 Dart。测试在回环地址启动上游 API Server，用模拟代理代替模型与工具执行，验证能力发现、两轮会话、工具事件、增量回复、拒绝审批、追加指令和停止请求。未接入个人网关，真机自签、系统权限、语音及真实模型执行仍需实测。


**iPhone 模拟器**　[交互检查](https://github.com/1846702260-ops/xiaopacai/actions/workflows/simulator.yml) 使用单独的测试入口，点按聊天编辑器后等待四秒，检查系统键盘高度与焦点，并用测试值验证钥匙串。此检查仅适用于独立 Flutter 壳。完整版依赖 arm64 真机库。


**nanoMuse 协议联调**　在安装了上述 nanoMuse 版本及其依赖的独立 Python 环境中运行 `python tool/nanomuse_fixture.py`，并将 Dart 加入 PATH。测试仅在本机临时端口启动官方运行时，使用临时目录、随机令牌和 MockLLM，验证会话、纯图片、目标、记忆、提醒和列表端点。
