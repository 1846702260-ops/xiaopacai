# 小趴菜远程设备接口 v1

供负责 SSH 连接的开发者接入。iOS 宿主在 FlutterViewController 的 binaryMessenger 上注册 FlutterMethodChannel，名称为 `com.xiaopacai.pocket/devices.v1`，使用 FlutterStandardMethodCodec。Dart 调用在 lib/devices.dart，示例契约测试在 test/device_test.dart。不要修改聊天桥 pocket 的处理器。

本版不预设跳板机、反向隧道、域名、端口或凭证。连接组件负责识别目标设备，管理会话和凭据，校验云服务器与家庭电脑各自的主机密钥并处理断线。手机不应从聊天内容、二维码或模型返回值自动信任主机。生产环境保持系统钥匙串和主机校验开启。

## list

在打开「我的设备」或手动刷新时请求。参数为 `{"version":1}`。六秒内返回当前缓存，连接状态更新后可再次刷新。设备 ID 为不含密钥、账号、主机和地址的稳定标识。

```json
[
  {
    "id": "home-01",
    "name": "Linux Mint XFCE",
    "online": true,
    "capabilities": ["desktop", "files", "terminal", "tasks", "status", "permissions"]
  }
]
```

未配对返回空数组。离线设备显示为离线。未安装组件时应用显示未接入状态。请仅声明已实现并获设备所有者授权的能力。

## open

用户点击具体能力后调用。参数示例为 `{"version":1,"id":"home-01","capability":"desktop"}`。由适配器重新校验身份、设备在线状态与权限，打开相应界面。成功打开后返回 null。每次调用必须且只能回调一次。失败时返回 FlutterError，建议使用 offline、denied、unsupported、cancelled 或 unavailable，错误说明不得包含凭据。

| capability | 对应界面 |
| --- | --- |
| desktop | 用户授权的 XFCE 实时桌面与触控 |
| files | 授权目录下的文件传输 |
| terminal | 用户打开的交互式终端 |
| tasks | 任务进度、停止和审批 |
| status | 设备健康状态和资源占用 |
| permissions | 授权范围和断开设备 |

此接口没有命令字符串参数。打开终端不代表允许模型执行命令。远程操作前的权限检查、敏感操作确认、撤销和审计由连接组件实施。不要把私钥、密码、Token、主机指纹或完整隧道配置返回给 Flutter。

## nanoMuse 服务

已有可信 HTTPS 接入地址可直接在「我的设备」中添加，填写服务根地址和令牌。此路径由 lib/nanomuse.dart 负责，独立于桌面连接通道。仅有 SSH 端口不等同于 HTTPS 地址。后续如需通过隧道连接服务，应在连接组件中另行实现受限传输并回归测试，禁止把服务直接暴露到公网。
