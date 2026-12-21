# 小趴菜 · Linux Mint 后端
## Mint 小主机 · Python 方案

未安装 Docker 时选用 [mint-native.sh](../tool/mint-native.sh)。以下操作仅在家中小主机进行。无需修改 frp、防火墙或 VPS。请由普通用户运行，系统安装时由机主在本地授权 sudo，不要把密码或令牌发到聊天中。

1. 运行 `bash mint-native.sh check`。检查系统 Python ≥ 3.11、虚拟环境支持、Git、sudo、systemd、8787 端口和已有文件。优先使用 /usr/bin/python3，缺少 ensurepip 时尝试使用当前 Python 的 pip 安装至独立环境。若二者都不可用，先通过 Mint 软件管理器安装 python3-venv。
2. 检查通过后运行 `bash mint-native.sh install`。固定 nanoMuse 1.0.11 源码提交，依赖从 Python 软件源获取。先以普通用户构建，再用 sudo 安装到 /opt/pacai-mint。系统服务 pacai-mint.service 采用独立动态用户和严格审批模式，禁止访问家目录，内存上限 3 GiB，CPU 配额相当于两个核心。状态保存在 /var/lib/pacai-mint。暂未安装浏览器和可选通道扩展。
3. 脚本在本机生成 /etc/pacai-mint.env，权限 600。保留 NANOMUSE_SERVER_TOKEN。用 sudoedit 在该文件另起三行设置 NANOMUSE_LLM_BASE_URL、NANOMUSE_LLM_MODEL 和 NANOMUSE_LLM_API_KEY，使用自己可用的 Chat Completions 接口。执行 `bash mint-native.sh restart`。仅安装服务不会自动获得模型权限。
4. 运行 `bash mint-native.sh verify`。预期显示 OK。使用 `systemctl is-enabled pacai-mint.service` 和 `systemctl is-active pacai-mint.service` 检查状态。使用 `bash mint-native.sh stop` 停止并取消自启，保留数据。已安装时不要重复 install。未验证通过前不对外开放。
5. 手机远程访问另需配置可信 HTTPS 入口并转发 Authorization。服务只监听 127.0.0.1:8787。禁止将 8787 明文暴露到公网。63390 仅供 SSH 使用。

## 备选 Docker 方案 · 不与 Python 方案同时安装


先在家中小主机以普通用户运行 `bash mint.sh check`。默认只读，检查系统、资源、Docker 和本机端口。不收集密钥和聊天内容。先返回检查结果，暂不安装。

## 部署阶段

确认本机有 Python 3、Git、可用的本地 Docker Engine 28 或更高版本，能下载 GitHub、Docker Hub 和 PyPI 资源，Docker 数据盘预留数 GB 空间。使用默认本地 Docker 上下文。检查 8787 空闲、没有同名容器及数据卷。无需改动 SSH 或 frp。

如需指定模型，安装前在本机创建权限为 700 的 ~/.local/share/pacai-mint 目录，在该目录下创建权限为 600 的 runtime.env 文件。第一行写 NANOMUSE_SERVER_TOKEN= 后接由本机 openssl rand -hex 32 生成的随机值。另起三行分别设置 NANOMUSE_LLM_BASE_URL、NANOMUSE_LLM_MODEL、NANOMUSE_LLM_API_KEY，使用可信的 Chat Completions 服务。不要将文件、密钥或含令牌的日志发送到聊天或 GitHub。若无该文件，脚本自动生成服务令牌，尚需配置模型才能推理。

执行 `bash mint.sh install`。使用固定版本的上游 Dockerfile，后台启动容器 pacai-mint，数据和工作区使用 pacai-mint-data、pacai-mint-work 两个持久卷。容器不挂载家庭目录、SSH 密钥或 Docker 套接字。服务仅发布到 127.0.0.1:8787。容器能访问网络，Docker 管理员可读取环境变量。

`bash mint.sh verify` 验证健康、匿名拒绝和带令牌访问目标接口。此检查不调用付费模型。用 `bash mint.sh stop` 和 `bash mint.sh start` 管理服务，保留数据。修改环境文件后需重新创建容器，单纯重启不会刷新变量。

手机连接需要单独配置可信 HTTPS 入口并保留 Authorization 请求头。禁止将 8787 明文暴露在公网。63390 是 SSH 端口，不能作为手机 API 地址。
