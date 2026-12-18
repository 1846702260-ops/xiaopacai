# 小趴菜 · iPhone

[下载自签包 Pacai.ipa](https://github.com/1846702260-ops/xiaopacai/raw/refs/heads/main/Pacai.ipa) · [SHA-256 校验值](SHA256SUMS)

适用于 iOS 16.0 及以上的 ARM64 iPhone。包名为 `com.xiaopacai.pocket`。独立聊天客户端，界面资源随包提供。

<p><img width="31%" src="docs/Home.png" alt="小趴菜首页"> <img width="31%" src="docs/Chat.png" alt="图文聊天"> <img width="31%" src="docs/Voice.png" alt="语音对话"></p>

以上为移动尺寸的界面测试截图，聊天内容和语音回调使用模拟数据。

## 安装和连接

1. 下载仓库根目录的 `Pacai.ipa`，用自己的 iOS 签名工具、证书和匹配的描述文件重新签名并安装。按系统提示信任开发者或开启开发者模式。升级时尽量保持签名团队和包名一致，以便访问原有数据。
2. 首次进入为离线体验，可点灵感卡片查看预设回复。自由对话需要自己提供模型服务和 API Key。ChatGPT 订阅不会自动提供 API 额度。
3. 进入「设置」，填写可信的 HTTPS Chat Completions 地址、模型名和密钥，再点「保存连接」。示例地址为 `https://api.openai.com/v1/chat/completions`。输入以 `/v1` 结尾的地址会自动补齐路径。按服务商实际支持的模型填写。保存成功仅说明凭据已存入钥匙串，发送一条消息才能验证连接。
4. 默认接收 SSE 流式回复。如果服务仅返回普通 JSON，可在设置关闭流式输出。图片需要支持视觉的模型。接口调用按所选服务商计费。

## 使用

- 点左上角管理会话，可搜索正文、置顶和删除。右上角新建对话。
- 点加号选图，点麦克风听写。点顶部小趴菜或空输入框旁的波形按钮进入语音对话。点麦克风开始说话，点箭头确认发送，回复自动朗读。左侧按钮取消本轮，右侧挂断。这是逐轮语音交互。
- 在「灵感」里点「小趴菜晚报」，在线模式整理当前会话最近 15 条消息。离线模式仅摘录最近的话题。
- 在「设置」可修改角色提示词、切换自动朗读、移除密钥或清空会话。

## 数据与权限

密钥由 iOS 钥匙串保存。会话、压缩图片和角色设定存储在本机 WebKit 本地存储中，容量有限，清理应用数据前请另存重要内容。发送在线消息时会向所选接口提交角色设定和当前会话最近 16 条消息（含本次输入与其中的图片）。更换接口后建议新建会话。语音识别使用系统普通话识别服务，音频可能由 Apple 处理。应用未内置任何用户密钥。

## 编译与检查

在装有 Xcode 和 iPhoneOS SDK 的 Mac 上，进入仓库目录执行以下命令。

```sh
bash build.sh
python3 tests/package.py build/Pacai.ipa
```

产物为 `build/Pacai.ipa`。Linux 构建使用 Clang 19、ld64.lld-19、zip 和由环境变量 `SDK` 指向的 iPhoneOS 16.5 SDK。仓库不包含 SDK、证书或描述文件。

对已下载的包可运行 `python3 tests/package.py Pacai.ipa`。界面测试需要 Python Playwright 和 Chromium，在一个终端运行 `python3 -m http.server 8033 --bind 127.0.0.1 --directory Web`，另一个终端运行 `mkdir -p build && python3 tests/ui.py`。测试使用模拟原生接口，不需真实密钥。

当前包已做静态校验和界面交互测试。签名安装、系统权限、钥匙串读写、设备语音和真实模型联网仍需在 iPhone 上实测。
