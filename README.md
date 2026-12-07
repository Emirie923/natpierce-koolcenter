# 皎月连 for KoolCenter（华硕官改路由器）

把 [皎月连（NatPierce）](https://www.natpierce.cn/) 官方 Linux ARM64 客户端打包成 **KoolCenter 软件中心插件**，可直接在刷了官改固件的华硕路由器（如 ROG 魔盒 GS7 / MTK / HND 平台）上安装、开机自启、看门狗守护，并在路由器 Web 管理页面里直接使用皎月连自带的原生管理界面。

> 本仓库只做安装包封装与自动更新，**不修改、不破解皎月连客户端**。客户端二进制由构建脚本从皎月连官方源下载并校验。账号与配置请通过皎月连官网注册。

---

## 📦 版本信息

| 项目 | 说明 |
| --- | --- |
| 插件版本 | v1.1.0 |
| 内置程序 | 皎月连官方发布版 v1.06（`natpierce` ARM64 静态链接 ELF） |
| 适用平台 | Asuswrt 3.0.0.6 (3006) 官改固件 / KoolCenter，ARM64 |
| 管理端口 | 默认 33272（可改为 10000-65535） |
| 官方下载页 | https://www.natpierce.cn/pc/downloads/index_new.html |

---

## ✨ 功能

> **v1.1.0 修复重启后不自启**：旧版关机脚本会把“服务已启用”写成关闭，导致重启后不自动启动。现已移除该脚本，改为 `S98natpierce.sh` 在后台执行 `boot`：等待 `skipd` 就绪、恢复看门狗计划任务，并在网络未准备好时延迟重试。覆盖安装后也会按原启用状态自动恢复服务。

- 一键安装 / 卸载，覆盖安装保留账号配置
- 开机自启 + 进程看门狗（异常退出自动拉起）
- 自动准备 `/dev/net/tun`、IP 转发与必要的 iptables 规则
- 插件页面内嵌皎月连原生 Web 管理界面，也支持新窗口打开
- 管理端口可自定义，改变后自动更新内嵌页面地址
- 运行日志与任务日志在线查看
- **每日自动检查皎月连官方版本**：发现新版后自动下载、校验、重新打包并发布 Release

---

## 🚀 安装

1. 打开本仓库 [Releases](../../releases/latest)，下载 `natpierce.tar.gz`。
2. 进入路由器 Web 管理页面 → **软件中心** → **离线安装**，上传该压缩包。
3. 安装完成后刷新软件中心页面，进入“皎月连”插件。
4. 点击 **启动服务**，在“管理界面”标签页中登录皎月连账号，然后按需配置端口映射或组网。

> 原有 SSH 用户也可以上传后执行：
> ```sh
> tar -xzf natpierce.tar.gz -C /tmp
> sh /tmp/natpierce/install.sh
> ```

---

## 🛠 使用说明

- **账号与业务配置**：全部在皎月连自己的 Web 界面中完成（登录后配置服务端/客户端、映射、组网），配置保存在路由器 `/koolshare/configs/natpierce` 目录，覆盖安装插件不会丢失。
- **端口冲突**：插件设置页可修改管理端口，范围 10000-65535，默认 33272。修改后点“保存并应用”会重启服务。
- **HTTPS 管理页面**：如果路由器后台使用 HTTPS，浏览器可能阻止在 iframe 中加载 HTTP 的管理页；点“新窗口打开管理页”即可正常使用。
- **SSH 手动控制**：
  ```sh
  sh /koolshare/scripts/natpierce_config.sh start
  sh /koolshare/scripts/natpierce_config.sh stop
  sh /koolshare/scripts/natpierce_config.sh restart
  sh /koolshare/scripts/natpierce_config.sh status
  ```

---

## 🔄 自动更新

仓库启用了 **Auto Update NatPierce Core** 工作流，每天检查一次皎月连官方版本源：

- 版本源：`natpierce/update_resources` 的 `update_info.json`
- 发现更新后：下载官方 ARM64 客户端 → 校验 ELF 架构 → 更新所有版本号 → 重新打包 → 提交代码 → 创建/更新 Release
- 不希望自动更新：仓库 Settings → Actions → General 中禁用工作流

路由器上的插件**不会自动更新**：需要去 Releases 下载新的 `natpierce.tar.gz`，在软件中心“离线安装”上传覆盖。

---

## 👨‍💻 本地构建 / 开发者

```sh
python3 scripts/fetch_core.py            # 按 CORE_VERSION 下载官方二进制并校验
python3 scripts/fetch_core.py --version 1.06  # 切换到指定版本
python3 scripts/check_upstream.py --current 1.06  # 检查官方是否有新版（输出 JSON）
python3 pack.py                          # 生成 natpierce.tar.gz 与 .md5
```

- `natpierce/CORE_VERSION` 是核心版本的唯一来源；`scripts/fetch_core.py` 会自动同步到 `config.json.js`、`install.sh`、Web 页面和本 README。
- 仓库不保存二进制文件：`natpierce/bin/natpierce` 由构建脚本按需从官方源下载，`SHA256SUMS` 记录校验值。
- 官方源不可达时会自动回退到 `update_info.json` 中的 GitHub / Gitee 镜像。

---

## ⚠️ 注意事项

- 皎月连客户端为官方闭源软件，版权归皎月连所有；本插件仅做部署封装。使用前请遵守皎月连官方服务条款。
- 组网模式依赖 TUN 虚拟网卡；如果固件缺少 `tun` 模块或不允许创建 `/dev/net/tun`，端口映射仍可用，但组网功能会失败。
- 皎月连 Web 服务默认监听所有网卡，管理端口请勿对公网开放；建议只在内网使用，必要时在防火墙中限制来源。

---

## 📄 许可

本仓库的封装脚本与页面代码采用 [MIT License](LICENSE)；内置皎月连客户端版权归官方所有。
