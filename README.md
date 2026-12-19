> [!IMPORTANT]
> **本仓库已归档（不再维护）。** 运行环境安装器已并入 [**HWYWL/LinuxBox**](https://github.com/HWYWL/LinuxBox)：
> 在 LinuxBox 页面顶部切换栏选择「运行环境安装器」即可使用，安装脚本、版本清单与内置资产随 LinuxBox 软件包一起发布。
> 新问题与更新请前往 https://github.com/HWYWL/LinuxBox 。

# 运行环境安装器 · Runtime Installer

[![Release](https://img.shields.io/github/v/release/HWYWL/runtime-env?color=2ea043)](https://github.com/HWYWL/runtime-env/releases)
[![License](https://img.shields.io/github/license/HWYWL/runtime-env?color=blue)](LICENSE)

面向 **OpenWrt 24.10+ / 25.x** 的 iStore 应用。一键把 Python、Node.js、Go、Rust、Zig、Java、Deno、Bun、LuaJIT、PHP 安装到你指定的磁盘，
自动完成国内镜像、缓存目录、PATH 和编译器配置，装完即可用 —— 不需要交叉编译，不需要手工解压。

![应用页面](docs/screenshots/rtenv-final.png)

<sub>上图为 ImmortalWrt 25.12（aarch64）实机。左栏里「运行时环境」是商店里 mise 的那个应用，
本应用叫「运行环境安装器」，两者并存不重名；x86_64 原生 OpenWrt 24.10 页面见
[docs/screenshots/rtenv-x86.png](docs/screenshots/rtenv-x86.png)。</sub>

<sub>安装过程中的实时进度：每个运行时一行进度条 + 顶部一条整体进度，日志区逐行显示当前在下载还是解压：
[docs/screenshots/rtenv-progress.png](docs/screenshots/rtenv-progress.png)。</sub>

<sub>想中途停下就点「停止安装」，已装完的组件保留，未完成的再点「开始安装」续装。
已装组件的版本可以在行内下拉框切换（Python 3.11–3.15、Node 22/24/26、JDK 8/11/17/21/25、
Deno 2.8/2.9、PHP 8.2–8.6），所选与已装不一致时会提示「点开始安装会替换」。</sub>

<sub>v1.0.13 起新增 Deno（2.8 / 2.9）、Bun（1.4.x）、LuaJIT（2.1）；v1.0.16 起新增 PHP（8.2–8.6，8.6 因上游暂无静态构建改用 Alpine musl 版本）：
[docs/screenshots/rtenv-php.png](docs/screenshots/rtenv-php.png)。</sub>

<sub>界面自带样式，不随 LuCI 主题变化：换主题、开深色模式时，卡片、按钮、下拉框、字号保持一致。</sub>

## 和商店里那个「运行时环境」有什么不同

iStore 里另有一个叫 **「运行时环境」** 的应用（mise，*Persistent runtime environments*），它是 asdf 式的**多语言版本管理器**：
负责在同一台机器上切换工具版本，装在用户目录里。本应用叫 **「运行环境安装器」**，做的是另一件事：

| | 运行环境安装器（本应用） | 运行时环境（mise） |
|---|---|---|
| 定位 | 把整套运行时**装到指定数据盘**并配好系统环境 | 多语言**版本管理**（切换/固定版本） |
| 装完的状态 | `/usr/bin` 软链、`PATH`、pip/npm/cargo 镜像与缓存、Rust 链接器全部就绪，SSH 登录即用 | 需要 `mise` 参与，按项目目录切换版本 |
| 体积控制 | 运行时本体不占系统分区，可选盘、可单组件卸载 | 装在用户目录，随用户目录所在分区 |
| 安装方式 | 应用内勾选 + 实时进度条，支持随时停止、断点续装 | 命令行 / 应用内按工具安装 |

> **固件兼容性**：自带图形界面需要新版 LuCI（JS 界面，OpenWrt 21.02 及之后的官方版、ImmortalWrt、iStoreOS 等）。
> 仍在使用旧版 Lua LuCI 的第三方固件（如 QWRT）装上后，「服务 → 运行环境安装器」会显示状态页并给出命令行用法，
> 不会影响 LuCI 其它页面（v1.0.18 及更早版本在这种固件上会导致整站 500，请升级到 v1.0.19）。

> **v1.0.18 改名说明**：本应用原名「运行时环境增强」，与 mise 的「运行时环境」在「服务」菜单里只差两个字，
> 装上后会出现两个几乎同名的入口。现统一改为「运行环境安装器 / Runtime Installer」，
> 包名也改为 `luci-app-runtime-installer`，旧版升级会自动迁移设置并清理旧入口。

## 为什么需要它

路由器上的 OpenWrt 是 **musl libc** 环境，官方发布的 Python / Node / Java 二进制几乎都是 glibc 版，直接拿过来跑不起来；
而系统分区（overlay）通常只有几十到几百 MB，九个运行时全装进去能把路由器的系统分区撑爆。

这个应用解决三件事：

1. **选对二进制** —— 只用 musl 版本：python-build-standalone（musl）、Node 官方 unofficial-builds（musl）、
   Adoptium Temurin（alpine = musl）、Rust `*-unknown-linux-musl` 工具链、Go/Zig 官方静态构建；
2. **装到大分区** —— 自动列出所有可写磁盘（含 `/opt` 回退），默认选中剩余空间最多的那个；
3. **装完就能用** —— 镜像源、pip/npm/cargo 缓存目录、`/usr/bin` 软链、`/etc/profile.d` 环境变量、Rust 的 `rust-lld` 链接器全部配好。

## 特性

| 能力 | 说明 |
|---|---|
| 十运行时 | Python / Node.js / Go / Rust / Zig / Java / Deno / Bun / LuaJIT / PHP，可任意勾选，「全选 / 全不选」一键切换 |
| 版本可选 | Python 可选 3.11 / 3.12 / 3.13 / 3.14 / 3.15，Node.js 可选 22 / 24 / 26 三条 LTS 主线，Java 可选 JDK 8 / 11 / 17 / 21 / 25，Deno 可选 2.8 / 2.9 线，Bun 取 1.4.x 稳定线，LuaJIT 为 2.1，PHP 可选 8.2 / 8.3 / 8.4 / 8.5 / 8.6；切换后重装自动替换旧版本 |
| 界面自带样式 | 不依赖主题的 `btn / cbi-*` 类，自备字体、配色与控件样式；换主题、开深色模式外观都不变（实测 maofan / bootstrap / bootstrap-dark 一致） |
| 实时进度 | 每个运行时行内一条进度条 + 当前动作（下载 xx/共 xx MB、解压、校验、配置…），顶部另有整体进度条 |
| 随时停止 | 运行中可点「停止安装」，连同子进程一起结束；已装完的保留，再点开始即续装 |
| 失败可见 | 组件失败标红并提示重试；已完成/等待中的组件分别用绿条与灰条区分 |
| 按需安装 | 装好应用、打开页面都不会自动下载；每行有「安装」按钮，点哪个就只下载哪个 |
| 磁盘自选 | 下拉列出所有分区（容量、可用、文件系统），默认空闲最多 |
| 镜像优先 | 每个组件内置多个下载源，逐个尝试，SHA256 校验通过才采用 |
| 自定义镜像 | 填一个镜像根地址（Gitee / 自建 NAS / 本地 HTTP），优先从它下载，失败自动回退 |
| 升级策略 | 已安装时可单选「跳过」或「覆盖重装」，覆盖会先清空该组件目录再装；按钮旁实时显示当前策略 |
| 升级不误删 | 升级安装默认只补缺失的核心组件，六个都装过时一个字节都不下载（Deno / Bun / LuaJIT / PHP 体积大，按需安装） |
| 幂等 | 已装组件自动跳过；`RTENV_FORCE=1` 可强制重装 |
| 可单独卸载 | 每个运行时独立卸载，应用卸载后运行时仍可用 |

## 支持矩阵

| 运行时 | 版本 | 安装后体积 | aarch64 | x86_64 |
|---|---|---:|---|---|
| Python | 可选 3.11.18 / 3.12.16 / 3.13.18 / 3.14.10 / 3.15.2（python-build-standalone, musl） | 130–150 MB | ✅ | ✅ |
| Node.js | 可选 v22.23.5 / v24.23.0 / v26.14.0（unofficial-builds, musl） | 205–232 MB | ✅ | ✅ |
| Go | 1.27.4（官方静态） | ≈277 MB | ✅ | ✅ |
| Rust | stable（rustup minimal，musl + `rust-lld`） | ≈810 MB | ✅ | ✅ |
| Zig | 0.17.1（官方） | ≈475 MB | ✅ | ✅ |
| Java | 可选 JDK 8 / 11 / 17 / 21 / 25 LTS（Azul Zulu / Temurin, musl） | 260–500 MB | ✅ | ✅ |
| Deno | 可选 2.8.3 / 2.9.8（官方 gnu 构建 + 内置 glibc 兼容层） | 85–106 MB | ✅ | ✅ |
| Bun | 1.4.x 稳定线（v1.4.5，官方 musl 构建） | ≈96 MB | ✅ | ✅ |
| LuaJIT | 2.1.0-beta3（OpenWrt 官方 feed 构建，二进制内置） | ≈0.5 MB | ✅ | ✅ |
| PHP | 可选 8.2.32 / 8.3.32 / 8.4.23 / 8.5.8（static-php.dev 静态 CLI） | ≈13 MB | ✅ | ✅ |
| PHP | 8.6.0（上游暂无静态构建，用 Alpine musl 构建 + 随包依赖库） | ≈45 MB | ✅ | ✅ |

系统要求：root 权限、≥512 MB 内存、目标磁盘 ≥ 预计体积 + 10%。

### 24.10 与 25.x 的差异（已自动适配）

OpenWrt 从 25.x 起把包管理器从 **opkg** 换成了 **apk**，两套体系的命令、依赖名和 iStore 元数据目录都不同。
本应用在运行时自动识别，不需要你手工区分版本：

| 项目 | OpenWrt 24.10 及更早 | OpenWrt 25.x |
|---|---|---|
| 判据 | `/etc/apk/arch` 不存在 | `/etc/apk/arch` 存在 |
| 包管理器 | `opkg` | `apk` |
| 查已安装 | `opkg status <pkg>` | `apk info -e <pkg>` |
| 装/卸 | `opkg install` / `opkg remove` | `apk add` / `apk del` |
| iStore 元数据 | `/usr/lib/opkg/meta/<name>.json` | `/lib/apk/meta/<name>.json` |
| iStore 软链 | `/tmp/run/istore-meta → /usr/lib/opkg` | `/tmp/run/istore-meta → /lib/apk` |

### 原生 OpenWrt 与 iStoreOS 的差异（已自动适配）

本应用不依赖 iStore 也能跑在**原生 OpenWrt**（24.10+ / 25.x）上，实测包括 x86_64 与 aarch64：

| 差异点 | 处理方式 |
|---|---|
| 原生 OpenWrt 的 LuCI 不再加载 Lua 控制器 | 额外投递 `/usr/share/luci/menu.d/luci-app-runtime-installer.json`，老版 LuCI 仍走 Lua 控制器 |
| 默认不带 `curl` | 自动装 `curl`，装不上就用 busybox 的 `wget` 下载 |
| busybox 的 `tar` 不支持 `-J`（xz） | 自动装 `xz`，改用 `xz -dc | tar -xf -` 解包 |
| Node.js 的 musl 构建动态依赖 libstdc++ | 自动装 `libstdcpp6` |
| 没有 `stat` 命令 | pip 包装脚本修复改用 `wc -c` 取文件大小 |
| 软件包索引在 `/var`（重启清空） | 装包失败时自动 `opkg update` 后重试 |

安装包会**在两处各放一份 meta json**，由系统各读自己那份；安装器开头的横幅会打印 `包管理：opkg` 或 `包管理：apk`，方便确认走了哪条分支。
两个平台都已实机验证：iStoreOS 25.12.6（apk）与 iStoreOS 24.10.8（opkg）。

## 安装

### 方式一：iStore 商店

已向 iStore 应用商店提交上架审核，合并后可在 iStore 搜索「运行环境安装器」安装（商店卡片的官网按钮指向本仓库）：

- 商店元数据：<https://github.com/istoreos/openwrt-app-meta/pull/760>（`app-meta-runtime-installer`）
- 安装包：<https://github.com/istoreos/istore-repo/pull/875>（`luci-app-runtime-installer`，x86_64 / aarch64，含 ipk 与 apk）

审核通过前请使用方式二或方式三安装 `.run`，或自行构建 ipk、apk 手动安装。

### 方式二：命令行安装 `.run`

```sh
wget https://github.com/HWYWL/runtime-env/releases/latest/download/runtime-installer-1.0.20.run
chmod +x runtime-installer-1.0.20.run
./runtime-installer-1.0.20.run
```

装完**不会自动下载任何运行时**，打开页面后点哪个运行时的「安装」就只下载哪个。
需要旧版的自动补缺行为时显式开启：

```sh
RTENV_AUTO_INSTALL=1 ./runtime-installer-1.0.20.run
```

需要像以前一样全量覆盖重装（删旧目录再下）：

```sh
RTENV_FORCE=1 ./runtime-installer-1.0.20.run
```

### 方式三：装到指定目录

```sh
RTENV_TARGET=/mnt/sda1/dev-env ./runtime-installer-1.0.20.run
```

## 使用

打开 **LuCI → 服务 → 运行环境安装器**（或 iStore → 已安装 → 打开）：

1. 「安装位置」选择磁盘 —— 默认已选剩余空间最多的分区；
2. 在「选择运行时」里找到需要的运行时，点该行右侧的蓝色 **「安装」** 按钮 —— 只下载安装这一个组件，
   不会自动装其它运行时；已装好的组件按钮变为「重装」（可重装 / 切换版本），卸载后恢复「安装」；
   Python / Node.js / Java / Deno / Bun / LuaJIT / PHP 行右侧的下拉框可选具体版本（Python 3.11–3.15、Node 22/24/26 LTS、
   JDK 8/11/17/21/25、Deno 2.8/2.9、Bun 1.4.x、LuaJIT 2.1、PHP 8.2–8.6），选择与已装版本不同时，再次点「安装」会自动替换旧版本目录；
3. 「已安装组件处理」选 **跳过**（默认）或 **覆盖重装** —— 覆盖会先删除该组件目录，再重新下载；
4. 安装过程中每个运行时行内会出现进度条，并实时显示当前动作（`下载 Python 3.13.18 · 35 / 160 MB · 2.1 MB/s`、
   `校验 SHA256`、`解压 py.tar.gz`、`写入 pip 镜像配置`…）；顶部另有一条整体进度条，
   显示「第 1 / 1 个 · 45%」。失败的行会标红并提示重试；
   中途想停就点「停止安装」，已装完的组件保留，未完成的再点该行「安装」即可续装；
5. 重新登录 SSH，或执行 `. /etc/profile.d/runtime-installer.sh` 使命令生效。

命令行等价用法：

```sh
/usr/libexec/runtime-installer/start.sh /opt/dev-env python,nodejs,rust overwrite
```

安装后的目录结构（以 `/mnt/data/dev-env` 为例）：

```
/mnt/data/dev-env/
├── python/          Python 3.13 + pip（缓存、pip.conf 已指向阿里源）
├── nodejs/          Node.js + npm（registry 已指向 npmmirror）
├── go/  go-path/    Go + GOPATH/GOCACHE（GOPROXY=goproxy.cn）
├── rustup/ cargo/   Rust 工具链 + cargo（rsproxy 源，链接器 rust-lld）
├── zig/ zig-cache/  Zig + 全局缓存目录
├── java/            OpenJDK LTS（版本由界面下拉框决定）
├── deno/            Deno（含 compat/ 内置 glibc 兼容层，cache/ 为 DENO_DIR）
├── bun/             Bun + bunx（BUN_INSTALL 指向此目录）
├── luajit/          LuaJIT 2.1 + libluajit（自带库路径，无需系统装）
└── php/             PHP CLI（bin/php 包装脚本、etc/php.ini；8.6 另带 lib/ 依赖库）
```

## 下载源

| 组件 | 默认源（按顺序尝试） |
|---|---|
| Python | gh-proxy → GitHub Releases（astral-sh/python-build-standalone） |
| Node.js | unofficial-builds.nodejs.org（musl 唯一官方来源，国内无镜像） |
| Go | 阿里云镜像 → 中科大镜像 |
| Rust | rsproxy.cn → static.rust-lang.org |
| Zig | ziglang.org |
| Java 21 / 25 | GitHub Releases（adoptium/temurin*-binaries, alpine/musl）→ gh-proxy |
| Java 8 / 11 / 17 | cdn.azul.com（Zulu musl，唯一提供 aarch64 构建的来源） |
| Deno | 自建镜像 `/deno/v<版本>/` → gh-proxy → GitHub Releases（denoland/deno） |
| Bun | 自建镜像 `/bun/<版本>/` → gh-proxy → GitHub Releases（oven-sh/bun，musl 包） |
| LuaJIT | 无下载：二进制随应用内置（取 OpenWrt 官方 feed 的 LuaJIT 2.1 构建） |
| PHP 8.2–8.5 | 自建镜像 `/php/<版本>/` → gh-proxy → dl.static-php.dev（static-php-cli 静态 CLI） |
| PHP 8.6 | 自建镜像 `php86-rootfs-<arch>.tar.gz` → gh-proxy → GitHub Releases（本项目的 musl rootfs 包） |

所有包都用内置 SHA256 校验（见 `src/payload/usr/libexec/runtime-installer/versions.conf`），校验不通过会自动换下一个源，
所以镜像地址填错也不会装出坏包。

**自定义镜像**：页面「下载源（可选）」填镜像根地址即可，例如

```
https://gitee.com/<用户名>/<仓库>/releases/download/v1.0.20
```

镜像目录里文件名需与官方一致（`node-v26.13.1-linux-arm64-musl.tar.xz` 等）；Rust 走 `rustup-init-<arch>`；
Deno / Bun 的 zip 按版本分子目录：`deno/v2.9.8/deno-x86_64-unknown-linux-gnu.zip`、
`bun/v1.4.5/bun-linux-x64-musl.zip`。
也可以直接写 `uci runtime_installer.@runtime_installer[0].mirror='http://192.168.1.10:8899'`。

![自定义下载源](docs/screenshots/rtenv-mirror.png)

## 构建

源码即 `src/`：`header.sh` 是自解压头，`payload/` 是要落到根目录的文件树。

```sh
./build.sh <owner>/<repo>      # 或 export GH_REPO=owner/repo
# 产物：dist/runtime-installer-1.0.20.run（+ .sha256）
```

`.run` 的结构就是 `header.sh` + `payload.tgz`，`__PAYLOAD_BELOW__` 之后是 tar.gz 载荷，
安装时解包到自己身上再 `tar -xzf` 到 `/`。源码里的 `HWYWL/runtime-env` 占位符在构建时替换为真实仓库地址。

### iStore 软件包（ipk / apk）

> 发布 v1.0.20 时，Release 需同时上传 `runtime-installer-1.0.20-assets.tar.gz`（结构：根下 `assets/unzip-<arch>`、
> `assets/glibc-<arch>.tar.gz`、`assets/luajit-<arch>.tar.gz`，与 v1.0.19 相同），`build-istore.sh` / `build-apk.sh` 会据此构建。


除 `.run` 外，仓库也提供上架 iStore 官方商店用的标准安装包：

```sh
sh build-istore.sh      # OpenWrt 24.10（opkg）：dist/istore/ipk/<arch>/*.ipk
sh build-apk.sh         # OpenWrt 25.12+（apk）：dist/istore/apk/<arch>/*.apk（需 Linux root，WSL 亦可）
```

- 架构：ipk 为 `x86_64`、`aarch64_cortex-a53`；apk 为 `x86_64`、`aarch64_generic`
- 主包 `luci-app-runtime-installer` 只装脚本与 LuCI 界面；内置的 unzip / glibc 兼容层 / LuaJIT 按架构区分，
  构建时按 `istore/luci-app-runtime-installer/Makefile` 里的 `PKG_HASH` 从 GitHub Release 下载并校验
- iStore 元数据（`runtime-installer.json`）、图标、`istorea/istoree` 钩子由 `app-meta-runtime-installer` 提供
  （见 `istore/app-meta-runtime-installer/`，提交到 `istoreos/openwrt-app-meta` 后由 CI 构建发布）
- 安装/升级会迁移旧版 `runtime_env` 配置并清理旧入口；卸载会停止进行中的安装任务、清理空目录，已装运行时保留在数据盘

## 常见问题

**Q：为什么一定要 musl 版？**
OpenWrt 用的是 musl libc，glibc 二进制会直接报 `not found`（缺 ld-linux）。本应用只选 musl 构建。

**Q：能装到 U 盘 / NAS 挂载点吗？**
可以，只要能写且剩余空间够，下拉里会出现。注意卸载前别拔盘。

**Q：Rust 为什么要装 `rust-lld`？**
musl 目标默认用 `cc` 当链接器，路由器上通常没有可用的 gcc/binutils，所以配置 `[target.*-musl] linker = "rust-lld"`，
并用工具链自带的 `rust-lld` 建软链。`cargo build` 直接可用；应用还会在系统本来没有 `cc` 时放一个
`/usr/bin/cc` 链接垫片，把 gcc 风格的 `-Wl,` 参数翻译给 `rust-lld`，因此 `rustc hello.rs` 也能直接编译。
该垫片只用于链接 Rust 产物，**不提供 C 编译能力**，也不会覆盖系统已有的 `cc`。

**Q：覆盖重装会丢数据吗？**
会清掉该组件的目录，包括 Python 的 pip 包、Go 的模块缓存、cargo 与 zig 缓存；其他组件不受影响。默认是「跳过已安装」。

**Q：升级新版本会把我已装的运行时重新下载一遍吗？**
不会（v1.0.10 起）。升级安装默认走「跳过已安装」：六个都装过时只替换程序与界面，不下载任何运行时，
你手动 `pip install` / `npm i -g` 的东西也不会被动。确实想全量覆盖时用 `RTENV_FORCE=1`。

**Q：Deno 官方不是只有 glibc 版吗，为什么这里能跑？**
Deno 官方 Linux 产物（`deno-<arch>-unknown-linux-gnu.zip`）是 glibc 动态链接的，OpenWrt 是 musl，直接执行只会得到
`not found`。本应用在安装 Deno 时会释放一份约 3.5 MB 的 glibc 兼容层（加载器 + libc/libm/libpthread 等），
`/usr/bin/deno` 是一个包装脚本，用 `ld.so --library-path` 启动真正的二进制，所以 `deno run / eval / test / fmt / lint`
与 `fetch`（DNS + TLS）都正常。副作用有两点：`Deno.execPath()` 会显示成加载器路径；`deno compile` 生成的单文件
仍是 glibc 程序，需带兼容层启动：

```sh
/opt/dev-env/deno/compat/ld-linux-x86-64.so.2 \
  --library-path /opt/dev-env/deno/compat ./hello     # aarch64 用 ld-linux-aarch64.so.1
```

**Q：为什么升级不会自动装 Deno / Bun / LuaJIT / PHP？**
这三个体积大（Deno ≈ 100 MB、Bun ≈ 96 MB）且并非人人需要，升级安装只自动补齐核心六个，
避免在几十 GB 的小数据盘上突然吃掉 200 MB。要装就打开页面勾选；`RTENV_FORCE=1` 全量重装时才会带上它们。

**Q：为什么 Gitee 镜像里没有 Java / rustc？**
Gitee Release 单个附件上限 100 MB，Java（133 MB）和 rustc（112 MB / 105 MB）超限，需要分卷或继续走官方源。

## 许可证

[MIT](LICENSE) © 2026 一叶秋枫

第三方运行时分别遵循其各自的许可证（Python PSF、Node.js MIT、Go BSD-3-Clause、Rust MIT/Apache-2.0、
Zig MIT、OpenJDK GPLv2+CE）。
