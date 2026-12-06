# Windows

Windows 发布包包含 Lunet `v0.21.6` 运行时、DMZ backproxy、echo worker、Conduit
worker，以及运行本地 stack 所需的脚本。支持原生 Windows amd64。

## 前置条件

PowerShell 7 或 Windows PowerShell 5.1，以及 Windows 10 及以上自带的
`curl.exe`。Conduit 示例所需的 SQLite 已包含在 Lunet 运行时中。只有测试可选
的前置 NGINX 配置时才需要安装 NGINX；默认 stack 测试直接通过 loopback 测试
backproxy。

## 脚本

- `package.ps1` 下载并校验固定版本的 Lunet 运行时，生成 release 格式的
  Windows ZIP。
- `start-stack.ps1` 在 `127.0.0.1` 上启动 DMZ 和 echo worker。
- `stop-stack.ps1` 只停止本 checkout 记录的进程。
- `test.ps1` 启动 stack，并通过真实 worker tunnel 检查 `/health` 和 `/hello`。

在解压后的仓库目录运行：

```powershell
Set-ExecutionPolicy -Scope Process Bypass
& .\windows\test.ps1
& .\windows\start-stack.ps1
```

默认 HTTP 端口为 `8080`，backflow 端口为 `9000`。如果端口被占用，可以在启动
前设置 `HTTP_PORT` 或 `BACKFLOW_PORT`。所有本地原生监听默认绑定 `127.0.0.1`。
