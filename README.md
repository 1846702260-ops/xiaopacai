# 小趴菜 · Flutter 2.0

全新的 Flutter iPhone 客户端，支持 iOS 16 及以上版本。

[macOS 构建记录](https://github.com/1846702260-ops/xiaopacai/actions/workflows/ios.yml) · [旧版存档](https://github.com/1846702260-ops/xiaopacai/tree/20508e8)

使用自己的证书和描述文件重新签名 IPA，并确保同时签名 App.framework 和 Flutter.framework。首次启动提供离线体验，在线聊天需要在设置中填写 HTTPS Chat Completions 地址、模型名与 API Key。密钥保存在 iOS 钥匙串，聊天记录保存在本机。旧版 WebKit 会话不会自动迁移。在线请求携带最近 16 条消息及其中的图片，请使用可信服务商。语音识别可能由 Apple 处理。
