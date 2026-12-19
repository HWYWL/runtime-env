# 更新日志

## 归档说明（2026-12-20）

- **本仓库已归档，不再维护**：运行环境安装器已并入 [HWYWL/LinuxBox](https://github.com/HWYWL/LinuxBox)（页面顶部切换栏「运行环境安装器」），后续更新与问题反馈请前往 LinuxBox 仓库
- 顺带修复（同步到 LinuxBox）：Rust 安装失败——`versions.conf` 中 `RUSTUP_SHA_*` 因 rustup-init 滚动更新而过时，现改为安装时优先读取官方 `rustup-init.sha256`，`versions.conf` 常量仅作兜底并更新为当前值；同时修正 `rustc -V` 检查缺少 `RUSTUP_HOME` 导致的误报

## v1.0.20（2026-12-19）

**不再自动下载：装完应用、打开页面都不会下载任何运行时；点哪个运行时的「安装」就只下载哪个。**

- 「选择运行时」每行新增蓝色「安装」按钮：点击只把该组件传给 `start.sh <目标> <单个组件> <mode>`，不会连带下载其它运行时；
  已安装后变为「重装」（可重装 / 切换版本），卸载后恢复「安装」
- 页面顶部与卡片标题补充说明；原「开始安装」批量按钮隐藏（代码保留，可随时恢复），
  「全选 / 全不选」仍可用于批量勾选
- `header.sh`（`.run` 安装器）：安装后默认**不再**后台自动下载缺失的核心六件；需要旧行为时设
  `RTENV_AUTO_INSTALL=1 ./runtime-installer-<ver>.run`，`RTENV_FORCE=1` 仍为全量覆盖重装（隐含开启自动安装）
- `istorea/runtime-installer.sh`（iStore 安装后的自动配置钩子）：同样默认不再自动装 `python,nodejs,go,rust,zig,java`；
  设 `RTENV_AUTO_INSTALL=1` 才恢复旧的全自动行为
- 顺带修复：行内进度条改为独占一行铺满（`flex:1 1 100%`），不再挤在按钮旁
- 版本号 v1.0.19 → v1.0.20（`src/header.sh`、meta json、istore Makefile、页面底部作者行）


## iStore 商店打包（2026-12-16）

**补齐 iStore 软件包（ipk / apk），提交上架审核。**

- 新增 `build-istore.sh`（opkg/ipk）与 `build-apk.sh`（apk）：按 `x86_64` 与 `aarch64` 分别产出
  `luci-app-runtime-installer` 安装包；内置资产按 `PKG_HASH` 从 GitHub Release 下载并校验
- 主包只装脚本与界面；iStore 元数据（meta JSON、图标、`istorea/istoree` 钩子）由 `app-meta-runtime-installer` 提供，
  避免两个包文件冲突（同步脚本与打包 Makefile 一并清理了重复的 meta/图标）
- 安装/升级自动迁移旧版 `runtime_env` 配置、清理旧入口与旧 `.run` 留下的另一架构资产；卸载停止安装任务、清理空目录，
  已装运行时保留在数据盘
- 提交审核：`openwrt-app-meta` PR #760（元数据）、`istore-repo` PR #875（x86_64/aarch64 ipk + apk）
- 验证：OpenWrt 24.10.8 x86_64 安装、LuCI 页面、iStore 同款卸载命令均通过；apk 在 Alpine apk-tools 3.0.9 测试根完成安装/卸载

## v1.0.19（2026-12-07）

**修一个会让整站 500 的兼容性问题：旧版 LuCI（Lua 界面）固件装完打不开网页。**

- 控制器里的 `view()` 只有新版 LuCI（JS 界面）才提供。在 QWRT 等仍用 Lua 版 LuCI 的固件上，
  这个调用会让 LuCI 构建菜单树时抛异常 —— 不只是本应用页面，**整个 Web 界面（含登录）全部 500**
- 控制器改为先探测 `type(view) == "function"`：有则照旧指向 JS 视图；没有则退回 Lua 模板页
  `view/runtime-installer/fallback.htm`，菜单项仍然在「服务」里，不会消失
- 这个 Lua 模板不是占位页：会读 `status.sh` 输出，列出十个运行时的安装状态、版本、占用与安装位置，
  并给出命令行安装/卸载命令（这类固件暂无图形化安装）
- 顺手把安装后清 LuCI 缓存改成 `rm -rf`，兼容把 `luci-indexcache` 做成目录的固件
- 安装时把 iStore 元数据里的 `version` 改成当前包版本，商店卡片不再显示旧版本号

## v1.0.18（2026-12-07）

**改名为「运行环境安装器」，不再和商店里的「运行时环境」撞名。**

- iStore 里已有 mise 做的「运行时环境」（*Persistent runtime environments*），本应用原名「运行时环境增强」，
  装完后「服务」菜单里会出现两个几乎同名的入口，容易点错。即日起统一改为 **运行环境安装器 / Runtime Installer**
- 包与内部标识一并更换：`luci-app-runtime-env` → `luci-app-runtime-installer`，
  应用 ID `runtime-env` → `runtime-installer`，uci 配置 `runtime_env` → `runtime_installer`，
  脚本目录 `/usr/libexec/runtime-env` → `/usr/libexec/runtime-installer`，
  菜单项 `admin/services/runtime-env` → `admin/services/runtime-installer`，页面视图与图标同名更换
- **旧版可平滑升级**：安装器发现 `/etc/config/runtime_env` 时，会把安装路径、已选组件、升级策略迁移到新配置，
  随后删除旧配置、旧菜单 / ACL / 控制器 / meta / 图标与旧脚本目录 —— 升级后「服务」里只会剩一个新入口
- 运行时本体位置不变（仍是 `<盘>/dev-env`），已装组件、`/usr/bin` 软链、`/etc/profile.d` 环境变量继续有效
- 环境变量前缀 `RTENV_`（`RTENV_TARGET` / `RTENV_FORCE` / `RTENV_NO_AUTOSTART` 等）保持不变，原有脚本与自动化无需改动

## v1.0.17（2026-12-07）

**运行时列表默认全部不勾选。**

- 之前每行默认勾上，误点「开始安装」就会按默认项批量下载（Rust / Go / Java 加起来上 GB）；
  现在默认全空，由用户按需勾选，未选任何项时点安装会提示「请至少选择一个运行时」
- 已安装的组件同样默认不勾选：勾选只表示「本次要不要装/重装」，与已装状态无关，
  各行仍照常显示版本、占用与「已安装」标记
- 「全选 / 全不选」按钮保留，批量场景一键到位

## v1.0.16（2026-12-07）

**新增 PHP 运行时，可选 8.2 / 8.3 / 8.4 / 8.5 / 8.6。**

- 8.2–8.5 用 [static-php.dev](https://dl.static-php.dev/static-php-cli/common/) 的**静态 CLI 构建**：
  单文件、零动态依赖，musl 上直接可跑；装完约 13 MB。四个版本都带常用扩展
  （openssl / curl / mbstring / gd / PDO / pdo_sqlite / pdo_mysql / pgsql / soap / zip / sodium…）
- 8.6 上游还没有 musl 静态构建（static-php.dev 与 Alpine 的 edge 仓库目前最高都只到 8.5），
  因此改用 **Alpine 官方的 musl 原生构建 + 随包依赖库**（php86-rootfs-<arch>.tar.gz，约 13 MB 压缩 / 45 MB 解压），
  放在 GitHub Release 资产里，安装时下载、解压进 `php/`，用包装脚本设 `LD_LIBRARY_PATH` 指向随包库
- 目录结构与其它运行时一致：`php/bin/php` 是包装脚本（固定 `PHPRC`，8.6 另设库路径），真实二进制为 `bin/php.real`，
  `php/etc/php.ini` 由应用生成（memory_limit 256M、Asia/Shanghai、phar 可写），`/usr/bin/php` 项目软链，
  `/etc/profile.d/runtime-installer.sh` 追加 `PATH` 与 `PHPRC`
- 版本切换、卸载、状态展示、行内下拉框（显示 `8.5（8.5.8）` 这种「主线（具体版本）」）全部接入；
  「全选」默认包含 PHP，但升级安装的自动补缺仍只覆盖核心六件（PHP 体积大，按需勾选）
- 实测：OpenWrt 24.10.8（x86_64）与 ImmortalWrt 25.12（aarch64）上 8.5（静态）与 8.6（musl rootfs）均正常，
  `php -v`、`php -m`、`curl_version()`、`json_encode()` 通过；8.6 ↔ 8.5 互相切换、卸载重装均正常
- `status.sh` 的 comps 从 9 项扩到 10 项，`header.sh` 的 `ALL_COMPS` 同步；老版本升级上来自动按 10 项校验

## v1.0.15（2026-12-07）

**修复 25.x 固件上勾选框（复选框）看不见的问题。**

- 现象：ImmortalWrt 25.12 / OpenWrt 25.x 的 maofan 主题把 `input[type=checkbox]` 设成
  `appearance:none`，再用 `::before`（方框）/`::after`（对勾）两个伪元素自行绘制；
  v1.0.14 为了「统一外观」把这两个伪元素 `content:none` 掉了，却仍依赖 `appearance:auto` 交给浏览器原生绘制——
  在 25.x 上 `appearance` 已被主题锁成 `none`，原生绘制不会发生，于是复选框整块消失（只剩 16px 空白）
- 现在勾选框完全自绘：`appearance:none` + 16px 方框（`#c9d2dd` 边、4px 圆角、白底），
  选中时 `#1f6feb` 填充 + 内联 SVG 白色对勾；单选按钮同样是自绘圆点
- 同时用 `!important` 屏蔽主题的 `::before/::after`（含 `mask`、`box-shadow`、`background`），
  避免 24.10 / 25.x 两代主题各画一份、叠成深色方块
- 24.10.8（x86_64）与 25.12（aarch64）实测：全选/全不透切换、逐项勾选、深色模式下均显示正常

## v1.0.14（2026-12-07）

**界面自带主题，不再随 LuCI 主题变化。**

- 原先卡片的边框、按钮、输入框、下拉框全部复用主题的 `btn / cbi-button / cbi-input-*` 类，
  所以同一页面在 maofan、bootstrap、bootstrap-dark 下长相完全不同（边框、圆角、按钮配色、字体都在变）
- 现在页面内所有控件改为自有的 `.re-btn / .re-input / .re-select / .re-check`，并给根容器 `#re-root` 固定
  字体栈、字号、前景色、背景色与 `color-scheme: light`，只用固定色值（不再用 `rgba(127,127,127,*)` 这类跟随明暗的半透明灰）
- 关键属性加 `#re-root` 前缀提高特异性，并对主题可能存在的 `min-height / appearance / ::before` 自绘做显式还原，
  因此换主题、开深色模式都保持同一外观（实测 maofan / bootstrap / bootstrap-dark 三种主题计算样式完全一致）
- 下拉框改用内联 SVG 箭头（`appearance:none` + 自带背景图），不再依赖主题的 select 装饰
- 复选框与单选按钮使用 `accent-color` 的原生绘制，主题自绘的伪元素已清除
- 视觉基线仍是 maofan 主题下的原有观感：`#f4f6f9` 页面底、白色卡片、`#e6eaf0` 细边、9px 圆角、13px 按钮文字

## v1.0.13（2026-12-07）

**新增三个运行时：Deno、Bun、LuaJIT。**

- **Deno**：可选 2.8 线（2.8.3）/ 2.9 线（2.9.8），默认 2.9.8
  - Deno 官方只发 glibc 动态链接的包（`deno-<arch>-unknown-linux-gnu.zip`），OpenWrt 是 musl，
    直接跑会 `ash: not found`（缺 `/lib64/ld-linux-x86-64.so.2`）
  - 安装时随包释放一份 **glibc 兼容层**（加载器 + libc/libm/libpthread/libdl/librt/libgcc_s/nss_dns/nss_files），
    由 `ld.so --library-path` 启动；实测 TypeScript 编译执行、`fetch`（DNS + TLS）在 aarch64 / x86_64 上均正常
  - 兼容层压缩后约 1.6 MB（解开 3.5 MB），两个版本共用，落在 `<目标目录>/deno/compat`
- **Bun**：1.4.x 稳定线（当前 v1.4.5），官方有 musl 原生构建，`bun` 与 `bunx` 装完即用
- **LuaJIT**：2.1.0-beta3（取 OpenWrt 官方 feed 的构建，musl 原生），约 0.5 MB；二进制随应用内置，安装时不产生下载
- OpenWrt 精简镜像普遍不带 `unzip`，而 Deno / Bun 只发 zip：应用内置一份 InfoZIP `unzip`（双架构各 ~150 KB），
  系统已有 unzip 时优先用系统的
- `status.sh` 的 `comps` 由 6 项扩到 9 项，`sel` 新增 `deno / bun / luajit`；页面沿用通用行渲染，没有为新组件写特例
- 升级 `.run` 的自动补缺只覆盖核心六个（Python / Node.js / Go / Rust / Zig / Java）：
  Deno / Bun / LuaJIT 体积大且按需，升级时不会擅自下载，由页面勾选安装；`RTENV_FORCE=1` 才会全量（含这三个）
- 修正 `missing_comps` 的筛选：组件列表是逗号分隔，早先按空格匹配会让「只补缺失」永远返回空
- 卸载脚本同步支持 `deno / bun / luajit`

## v1.0.12（2026-12-07）

**Python 与 Node.js 也能选版本了。**

- Python：可选 3.11 / 3.12 / 3.13 / 3.14 / 3.15（对应 3.11.18 / 3.12.16 / 3.13.18 / 3.14.10 / 3.15.2，
  python-build-standalone 20261201 的 musl 构建，aarch64 与 x86_64 齐全）
- Node.js：可选 22 / 24 / 26 三条 LTS 主线的最新版（v22.23.5 / v24.23.0 / v26.14.0，
  unofficial-builds 的 musl 构建），默认 26
- 选择与已装版本不同时，安装会自动删除该组件旧目录后重装，并在点「开始安装」前弹窗确认；
  未选中的组件保持不变
- 版本选择统一走新的 `setver.sh <python|nodejs|java> <版本键>`，`setjava.sh` 保留为兼容包装；
  `status.sh` 改为输出 `sel.{python,nodejs,java}.{def,sel,opts}`，界面按组件通用渲染下拉框
- 修正 `fix_python_wrappers` 里写死的 `python3.13`：换版本后包装脚本会指向不存在的解释器，
  现在按实际版本（`python3.11` … `python3.15`）生成
- 切换版本改为「下载并校验通过后才删除旧目录」，下载失败不会再把这个组件弄丢（Python / Node.js / Java 一致）
- Node.js 增加 `cdn.npmmirror.com/binaries/node-unofficial-builds/` 作为首选源（musl 包与官方
  unofficial-builds 逐字节一致，国内速度更快），官方源作为兜底
- 顺带把安装状态的 `installed` 与 `match` 拆开：切换版本后旧版本仍显示「已安装 x.y.z」，
  并提示「与所选版本不同」，不会误显示成未安装

## v1.0.11（2026-12-07）

**修掉一个状态错报。** 组件安装失败时，它会被同时记进 `done` 和 `failed` 两个列表，
导致 `progress.json` 里出现 `"done":"python","failed":"python"` 这种自相矛盾的记录
（界面因为先判断 failed 所以仍显示红条，但外部读取进度、以后做统计都会被误导）。

- 只有真正返回 0 的组件才计入 `done`；失败的组件只进 `failed`，也不再被后续的「处理结束」覆盖成 100%
- 触发场景：iStoreOS 24.10.8（aarch64 容器）无外网、内置源与镜像都取不到包时，Python 失败后
  `done` 里仍留了 python，Go 紧跟着开始下载，进度显示「第 2 / 2 个」时第一个已标红
- 实机验证：同环境下让 python 失败、go 成功，结果 `"done":"go","failed":"python"`，界面分别显示绿条与红条

## v1.0.10（2026-12-07）

**升级不再误删运行时，安装可以中途停。** 修掉「装个新版界面却把 2.2 GB 运行时全部重下」的坑。

- **升级安装默认走「跳过已安装」**
  - 之前 `.run` 结尾会无条件启动六个组件，并沿用 uci 里上次选的策略；如果上次点过「覆盖重装」，
    升级就等于删目录重装，pip / npm 装的包一并清空
  - 现在升级时先查一遍 `status.sh`：**六个都装过就只升级程序与界面，一个字节都不下载**；
    缺哪个补哪个，已装的原样保留
  - 仍要全量覆盖：`RTENV_FORCE=1 ./runtime-installer-1.0.10.run`；完全不动运行时：`RTENV_NO_AUTOSTART=1`
  - 自动启动后 uci 里的 `mode` 会被写成实际使用的 `skip`，页面单选与真实行为保持一致
- **新增「停止安装」按钮**
  - 任务运行期间可用，先 `TERM` 再 `KILL`，连同 `curl` / `tar` / `xz` / `rustup-init` 等子进程一起结束
    （busybox 没有 `pstree`，直接扫 `/proc/*/stat` 按 PPID 补齐子孙进程）
  - 停止后清理半截下载与下载哨兵 `w.dl`/`w.ex`，避免下次启动把残文件误判为「已下载完」
  - 已装完的组件保留，进度条变灰显示「已手动停止」，未装完的那一行标「已停止（未装完）」，
    再点「开始安装」即续装；退出码记为 130，与失败（非 0）区分开
  - 前端不再把 130 显示成红条「有组件未完成」
- **「开始安装」旁显示当前策略**：`当前策略：跳过已安装（只补缺失的组件）` /
  `当前策略：覆盖重装（删除旧目录后重新下载）`，切换单选即时更新，避免手滑点错
- 新增脚本 `stop.sh`，并在 rpcd ACL 里授权 `exec`
- 实测：ImmortalWrt 25.12 aarch64 覆盖升级，六个运行时已装 → 自动启动直接跳过（0 下载）；
  覆盖重装进行中点「停止安装」，进程树全部结束、进度转灰「已手动停止」，再点开始安装正常续装；
  OpenWrt 24.10.8 x86_64（opkg，busybox 较旧）同样验证 `RTENV_FORCE=1` 分支与停止逻辑

## v1.0.9（2026-12-07）

**看得见进度。** 安装过程从「只有滚动的日志」升级为「每行一条进度条 + 当前动作 + 整体百分比」。

- **每个运行时行内新增进度条**（页面中部原来空着的位置）
  - 下载阶段显示 `下载 Node.js 26.13.1 · 35 / 232 MB · 2.1 MB/s`（体积来自 HTTP 响应头里的 Content-Length，速度按每秒增量计算）
  - 解压阶段显示 `解压 node.tar.xz · 120 / 232 MB`（`.tar.xz` 用 `xz --robot -l` 取精确大小；`.tar.gz` 在 busybox 上无法取长度，按组件预估体积显示「约」）
  - 另有 校验 SHA256 / 写入镜像配置 / 建立命令软链 / 安装 rustup 工具链 等阶段文字
  - 已完成显示绿条「已完成」，失败显示红条「安装失败，再点开始安装会重试」，等待中的组件显示灰条「等待中」
  - 只对本次勾选的组件显示，未参与的组件保持空白，避免误以为在装
- **顶部整体进度条**：`第 3 / 6 个 · 45%` + 当前动作文字；结束后变为「已完成 100%」绿条，或有组件失败时红条「有组件未完成」
- 打开页面即按上次状态回填（安装中会继续每 1.5s 刷新），关掉页面再回来不会丢进度
- 后端新增 `progress.json`（`stage/pct/bytes/detail/idx/total/overall/done/failed/list`），
  由 `log.sh` 一并返回，界面轮询即可拿到结构化进度
- 顺带修掉两个健壮性问题
  - 目标盘写满时，哨兵文件写不进去导致等待循环永不退出（实测 iStoreOS 25.12 / 842 MB overlay 装 Go 时触发）→ 哨兵改放 `/tmp`，并加 1~2 小时超时保护
  - 原生 OpenWrt 没有 `stat` 时 `log.sh` 的日志长度始终为 0 → 改用 `wc -c`
- 实机验证：OpenWrt 24.10.8 x86_64（Hyper-V，opkg）六组件全量覆盖安装通过；
  iStoreOS / ImmortalWrt 25.12 aarch64（apk）下载与解压进度正常

## v1.0.8（2026-12-07）

**体验与兼容性更新。** 新增批量勾选与 JDK 版本选择，并修掉原生 OpenWrt（非 iStoreOS）上的一批环境差异。

- 「选择运行时」标题右侧新增 **全选 / 全不选**，一次开关六个复选框
- Java 支持选择 **JDK LTS 版本**：8 / 11 / 17 / 21 / 25（最新），aarch64 与 x86_64 都有 musl 原生构建
  - 8 / 11 / 17 用 Azul Zulu（唯一提供 aarch64 musl 构建的来源），21 / 25 用体积更小的 Eclipse Temurin alpine
  - 选择记入 `uci runtime_installer.java_ver`，再次安装时若版本不同会**自动删除旧 JDK 目录并重装**；相同版本仍按「跳过 / 覆盖」策略处理
  - 界面显示所选版本、厂商、下载体积；已安装版本与所选版本不一致时给出提示
- 原生 OpenWrt 兼容修复（实测 OpenWrt 24.10.8 x86_64）
  - **菜单注册**：24.10+ 的 LuCI 只认 ucode 菜单，新增 `menu.d` 注册，之前只装 `.run` 会在原生 OpenWrt 上 404
  - **没有 curl**：自动装 `curl`，失败退回 busybox `wget`；下载增加低速超时（<8 KB/s 持续 60s 即换源）
  - **没有 xz**：自动装 `xz`，`.tar.xz` 改用 `xz -dc | tar -xf -`（busybox tar 不支持 `-J`）
  - **Node.js 依赖 libstdc++**：运行失败时自动装 `libstdcpp6` 再验证
  - **没有 stat**：pip 包装脚本修复改用 `wc -c`
  - **opkg 索引在 /var**：装包失败自动 `opkg update` 后重试（`rt_pkg_ensure`）
  - 单个组件失败不再中断整批安装，结束时汇总失败组件；已完成的组件下次自动跳过，重试只补失败的
- 实机验证：OpenWrt 24.10.8 x86_64（Hyper-V 虚拟机，opkg），六个运行时全部安装并可运行

## v1.0.7（2026-12-07）

**修复 OpenWrt 24.10（opkg）上的兼容性问题。** 1.0.6 及更早版本的所有包管理调用都写死为 `apk`，
在 24.10 上会导致「商店不识别已安装」「系统 python3 无法卸载」「libgcc1 装不上」等问题。

- 新增 `rt_pkgmgr` / `rt_meta_dir` / `rt_pkg_installed` / `rt_pkg_install` / `rt_pkg_remove`，按 `/etc/apk/arch` 自动走两套分支
  - 查已安装：`apk info -e` / `opkg status`
  - 安装：`apk add --allow-untrusted` / `opkg install`
  - 卸载：`apk del` / `opkg remove --force-depends`
- iStore 元数据双份投递：`/lib/apk/meta/runtime-installer.json`（25.x）与 `/usr/lib/opkg/meta/runtime-installer.json`（24.10）
- `/tmp/run/istore-meta` 软链按系统指向对应目录（原来固定链到 `/lib/apk`）
- 安装横幅新增 `包管理：apk|opkg`，便于快速确认分支
- 移除应用时同时清理两处 meta json
- 实机验证：iStoreOS 24.10.8（aarch64, opkg）与 iStoreOS 25.12.6（aarch64, apk）

## v1.0.6（2026-12-07）

- 新增「已安装组件处理」单选：**跳过已安装**（默认）/ **覆盖重装**（先删除组件目录再装）
  - 覆盖时逐组件清理：Python/Node/Java/Zig 主目录、Go（`go` + `go-path`）、Rust（`cargo` + `rustup`）、`zig-cache`
  - 清理路径限定在安装基准目录内，避免误删；选项记入 uci（`runtime_installer.mode`），命令行第三参数亦可指定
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
- 自定义镜像（`uci runtime_installer.@runtime_installer[0].mirror`）优先于内置源

## v1.0.3

- 增加自定义下载源与页面输入框
- 安装日志轮询、进度自动滚动

## v1.0.0 – v1.0.2

- 首版：六运行时一键安装到指定磁盘、自动配置镜像与 PATH、iStore/LuCI 双入口
