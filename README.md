# 小趴菜 · Flutter 2.0

[下载 Flutter 自签包 Pacai.ipa](https://github.com/1846702260-ops/xiaopacai/raw/refs/heads/main/Pacai.ipa) · [SHA-256](SHA256SUMS)

全新的 Flutter iPhone 客户端，支持 iOS 16 及以上版本。

[macOS 构建记录](https://github.com/1846702260-ops/xiaopacai/actions/workflows/ios.yml) · [旧版存档](https://github.com/1846702260-ops/xiaopacai/tree/20508e8)

使用自己的证书和描述文件重新签名 IPA，并确保同时签名 App.framework 和 Flutter.framework。首次启动提供离线体验，在线聊天需要在设置中填写 HTTPS Chat Completions 地址、模型名与 API Key。密钥保存在 iOS 钥匙串，聊天记录保存在本机。旧版 WebKit 会话不会自动迁移。在线请求携带最近 16 条消息及其中的图片，请使用可信服务商。语音识别可能由 Apple 处理。

## 预览

<p><img src="docs/Home.png" width="31%" alt="首页"> <img src="docs/Chat.png" width="31%" alt="聊天"> <img src="docs/Voice.png" width="31%" alt="语音对话"></p>

画面由 Flutter 组件测试渲染，使用离线内容和模拟语音回调。实机字体由 iOS 决定。

## 使用

- 底部「灵感」提供八个话题和按需生成的晚报。在线模式整理本次会话最近 15 条消息，离线模式摘录最近话题。
- 左上角打开历史记录，支持搜索、置顶和删除。右上角开始新对话。
- 点加号从系统相册选图，需要支持视觉的模型。点麦克风听写，点波形进入逐轮语音模式，确认文字后点箭头发送。语音模式自动朗读回答。
- 在「设置」中配置完整地址，例如 `https://api.openai.com/v1/chat/completions`。以 `/v1` 结尾的地址会自动补全。请使用自己的模型服务，按供应商规则计费。如果接口不支持 SSE，请关闭流式输出。更换接口后建议新建会话。
- 设置中的角色设定、朗读与流式开关在面板关闭时自动保存。模型连接需单独点「保存连接」。

## 开发与验证

界面位于 `lib/`，用 Flutter 3.32.8 构建。原生层在 `ios/Runner/AppDelegate.m`，通过 MethodChannel 提供 Keychain、URLSession、PHPicker、Speech 和 AVFoundation。未使用 WebView。

在装有 Xcode 和 Flutter 的 Mac 上运行以下命令。打包产物位于 `build/Pacai.ipa`。

```sh
flutter pub get
flutter test
bash build.sh
```

仓库根目录的成品可用 `python3 test/package.py` 核对 SHA-256、版本、CPU 架构、Flutter 引擎、AOT 代码和主视觉资源。签名安装、权限、实际语音和真实 API 响应仍需使用 iPhone 验证。
