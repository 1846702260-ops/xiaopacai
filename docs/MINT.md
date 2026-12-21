# 小趴菜 · Linux Mint 后端

先在家中小主机以普通用户运行 `bash mint.sh check`。默认只读，检查系统、资源、Docker 和本机端口。不收集密钥和聊天内容。先返回检查结果，暂不安装。

## 部署阶段

确认本机有 Python 3、Git、可用的本地 Docker Engine 28 或更高版本，能下载 GitHub、Docker Hub 和 PyPI 资源，Docker 数据盘预留数 GB 空间。使用默认本地 Docker 上下文。检查 8787 空闲、没有同名容器及数据卷。无需改动 SSH 或 frp。

如需指定模型，安装前在本机创建权限为 700 的 ~/.local/share/pacai-mint 目录，在该目录下创建权限为 600 的 runtime.env 文件。第一行写 NANOMUSE_SERVER_TOKEN= 后接由本机 openssl rand -hex 32 生成的随机值。另起三行分别设置 NANOMUSE_LLM_BASE_URL、NANOMUSE_LLM_MODEL、NANOMUSE_LLM_API_KEY，使用可信的 Chat Completions 服务。不要将文件、密钥或含令牌的日志发送到聊天或 GitHub。若无该文件，脚本自动生成服务令牌，尚需配置模型才能推理。

执行 `bash mint.sh install`。使用固定版本的上游 Dockerfile，后台启动容器 pacai-mint，数据和工作区使用 pacai-mint-data、pacai-mint-work 两个持久卷。容器不挂载家庭目录、SSH 密钥或 Docker 套接字。服务仅发布到 127.0.0.1:8787。容器能访问网络，Docker 管理员可读取环境变量。

`bash mint.sh verify` 验证健康、匿名拒绝和带令牌访问目标接口。此检查不调用付费模型。用 `bash mint.sh stop` 和 `bash mint.sh start` 管理服务，保留数据。修改环境文件后需重新创建容器，单纯重启不会刷新变量。

手机连接需要单独配置可信 HTTPS 入口并保留 Authorization 请求头。禁止将 8787 明文暴露在公网。63390 是 SSH 端口，不能作为手机 API 地址。
