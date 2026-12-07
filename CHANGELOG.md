# 更新日志

## v1.0.6（2026-12-07）

- 新增「已安装组件处理」单选：**跳过已安装**（默认）/ **覆盖重装**（先删除组件目录再装）
  - 覆盖时逐组件清理：Python/Node/Java/Zig 主目录、Go（`go` + `go-path`）、Rust（`cargo` + `rustup`）、`zig-cache`
  - 清理路径限定在安装基准目录内，避免误删；选项记入 uci（`runtime_env.mode`），命令行第三参数亦可指定
- 新增 `cc` 链接垫片：系统无 `cc` 时让 `rustc hello.rs` 直接可用（把 `-Wl,` 参数翻译给 `rust-lld`）
  - 不覆盖真实 `cc`，卸载 Rust / 移除应用时自动清理
- 自定义镜像若含 `<镜像>/rust/dist/channel-rust-stable.toml`，Rust 工具链也走镜像（探测失败则回退 rsproxy → 官方）
- `rt_target` 无记录时跟随磁盘探测结果，不再落到不存在的默认路径
- 页面底部版本号 1.0.6

## v1.0.5（2026-12-07）

- 应用作者改为 **一叶秋枫**，iStore 卡片「官网」按钮直接指向本 GitHub 仓库
- 页面底部增加作者与仓库链接；安装脚本启动横幅显示项目主页
- 版本号统一到 1.0.5，构建脚本 `build.sh` 支持仓库地址占位符替换
- 首个公开版本，仓库开源（MIT）

## v1.0.4（2026-12-07）

- 修复 Rust 在 x86_64 上 `rustc` 缺 `libgcc_s.so.1` 无法运行（内置副本兜底 + `apk add libgcc1`）
- `rt_download` 改为「候选源逐个尝试 + `.part` 临时文件 + SHA256 校验」，坏源自动跳过
- `detect.sh` 过滤单文件挂载点；无独立数据盘且根分区 ≥4 GB 时回退到 `/opt`
- `install.sh` 六组件幂等跳过，`RTENV_FORCE=1` 强制重装；补齐 `/usr/bin` 软链
- 自定义镜像（`uci runtime_env.@runtime_env[0].mirror`）优先于内置源

## v1.0.3

- 增加自定义下载源与页面输入框
- 安装日志轮询、进度自动滚动

## v1.0.0 – v1.0.2

- 首版：六运行时一键安装到指定磁盘、自动配置镜像与 PATH、iStore/LuCI 双入口
