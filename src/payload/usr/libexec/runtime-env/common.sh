#!/bin/sh
# 运行时环境 - 公共函数库

RTENV_BASE=/usr/libexec/runtime-env
RTENV_TMP=${RTENV_TMP:-/tmp/runtime-env-dl}
RTENV_LOGDIR=/tmp/runtime-env
RTENV_LOG=$RTENV_LOGDIR/install.log
RTENV_PID=$RTENV_LOGDIR/install.pid

log() { printf '%s %s\n' "$(date '+%H:%M:%S')" "$*"; }
warn() { printf '%s [警告] %s\n' "$(date '+%H:%M:%S')" "$*" >&2; }
die() { printf '%s [错误] %s\n' "$(date '+%H:%M:%S')" "$*" >&2; exit 1; }
step() { printf '\n%s ==== %s ====\n' "$(date '+%H:%M:%S')" "$*"; }

rt_arch() {
	local m
	m=$(uname -m)
	case "$m" in
		aarch64|arm64) echo aarch64 ;;
		x86_64|amd64) echo x86_64 ;;
		*) die "不支持的 CPU 架构：$m" ;;
	esac
}

# 安装基准目录：优先生效环境变量，其次 uci 记录
rt_target() {
	if [ -n "$RTENV_TARGET" ]; then
		echo "$RTENV_TARGET"
		return
	fi
	local p
	p=$(uci -q get runtime_env.@runtime_env[0].target 2>/dev/null)
	if [ -z "$p" ]; then
		p=$(uci -q get runtime_env.@runtime_env[0].path 2>/dev/null)
		[ -n "$p" ] && p="$p/dev-env"
	fi
	if [ -z "$p" ]; then
		p=$(uci -q get istore.istore.last_path 2>/dev/null)
		[ -n "$p" ] && p="$p/dev-env"
	fi
	if [ -z "$p" ]; then
		# 尚无记录时跟随磁盘探测结果，避免落到不存在的默认路径
		p=$(/usr/libexec/runtime-env/detect.sh 2>/dev/null | sed -n 's/.*"current":"\([^"]*\)".*/\1/p')
		[ -n "$p" ] && p="$p/dev-env"
	fi
	[ -n "$p" ] || p=/opt/dev-env
	echo "$p"
}

# 已安装组件的处理方式：skip（默认，已装跳过）| overwrite（覆盖重装）
rt_mode() {
	if [ -n "$RTENV_MODE" ]; then
		echo "$RTENV_MODE"
		return
	fi
	local m
	m=$(uci -q get runtime_env.@runtime_env[0].mode 2>/dev/null)
	[ -n "$m" ] || m=skip
	echo "$m"
}

rt_free_mb() {
	local f
	# busybox 的 df 未必支持 -P，取不到时退回普通 -k
	f=$(df -kP "$1" 2>/dev/null | sed -n '2p' | awk '{print $4}')
	[ -n "$f" ] || f=$(df -k "$1" 2>/dev/null | sed -n '2p' | awk '{print $4}')
	printf '%s' "${f:-0}" | awk '{printf "%d", $1/1024}'
}

# 所选 JDK LTS 版本（8/11/17/21/25）：环境变量优先，其次 uci，留空则由 install.sh 取默认
rt_java_ver() {
	if [ -n "$RTENV_JAVA_VER" ]; then
		echo "$RTENV_JAVA_VER"
		return
	fi
	uci -q get runtime_env.@runtime_env[0].java_ver 2>/dev/null
}

# 自定义镜像根地址（可选）：uci runtime_env.mirror 或环境变量 RTENV_MIRROR
# 约定：镜像根下直接放各安装包，文件名与官方一致（rustup-init 例外，见 install.sh）
rt_mirror() {
	if [ -n "$RTENV_MIRROR" ]; then
		echo "$RTENV_MIRROR"
		return
	fi
	uci -q get runtime_env.@runtime_env[0].mirror 2>/dev/null
}

# rt_urls <文件名> <备用地址...>：拼出候选地址列表（镜像优先）
rt_urls() {
	local file="$1" m
	shift
	m=$(rt_mirror)
	[ -n "$m" ] && printf '%s/%s ' "$m" "$file"
	printf '%s\n' "$*"
}

# 统一下载原语：优先 curl（支持重试/断点），系统没装 curl 时退回 busybox wget
# 原生 OpenWrt 镜像不带 curl，iStoreOS 等则自带，这里两种都要能用
rt_has_curl() { command -v curl >/dev/null 2>&1; }

rt_fetch() {
	local u="$1" out="$2"
	if rt_has_curl; then
		# 速度过低（<8KB/s 持续 60s）直接判失败，避免卡在慢源上耗尽时间
		curl -fsSL --retry 1 --retry-delay 2 --connect-timeout 15 \
			--speed-limit 8192 --speed-time 60 --max-time 3600 \
			-o "$out" "$u" 2>/dev/null
	else
		wget -q -O "$out" -T 60 "$u" 2>/dev/null
	fi
}

# rt_download <候选地址列表（空格分隔）> <输出文件> <sha256|空> <描述>
# 按顺序逐个尝试，SHA256 通过即采用；全部失败才报错
rt_download() {
	local urls="$1" out="$2" sha="$3" what="$4"
	local u got size t0 t1 el sp ok=0

	mkdir -p "$(dirname "$out")"
	log "下载 ${what:-组件}"
	for u in $urls; do
		log "      源 $u"
		t0=$(date +%s)
		if ! rt_fetch "$u" "$out.part"; then
			warn "该源不可用，换下一个"
			rm -f "$out.part"
			continue
		fi
		t1=$(date +%s)
		if [ -n "$sha" ]; then
			got=$(sha256sum "$out.part" 2>/dev/null | awk '{print $1}')
			if [ "$got" != "$sha" ]; then
				warn "校验不符（$(printf '%s' "$got" | cut -c1-12)…），换下一个源"
				rm -f "$out.part"
				continue
			fi
		fi
		mv "$out.part" "$out"
		size=$(du -m "$out" 2>/dev/null | awk '{print $1}')
		el=$((t1 - t0))
		sp=""
		if [ "$el" -gt 0 ]; then
			sp=$(awk -v s="${size:-0}" -v d="$el" 'BEGIN{ printf " (%.1f MB/s)", s/d }')
		fi
		log "已下载 ${size:-?} MB${sp}"
		[ -n "$sha" ] && log "SHA256 校验通过"
		ok=1
		break
	done
	rm -f "$out.part"

	if [ "$ok" != 1 ]; then
		[ -n "$sha" ] || warn "该组件未提供校验值"
		die "全部下载源均失败：$urls"
	fi
	[ -n "$sha" ] || warn "该组件未提供校验值，跳过 SHA256"
}

# rt_extract <文件> <目标目录> <strip|no>
# 注意：原生 OpenWrt 的 busybox tar 不支持 -J（xz），需要 xz 命令配合管道解包
rt_untar_xz() {
	local f="$1" dest="$2"
	if tar -xJf "$f" -C "$dest" 2>/dev/null; then
		return 0
	fi
	if command -v xz >/dev/null 2>&1; then
		xz -dc "$f" | tar -xf - -C "$dest"
	elif command -v unxz >/dev/null 2>&1; then
		unxz -c "$f" | tar -xf - -C "$dest"
	else
		return 1
	fi
}

rt_extract() {
	local f="$1" dest="$2" strip="$3" inner
	mkdir -p "$dest"
	rm -rf "$dest"/*
	mkdir -p "$RTENV_TMP/x"
	rm -rf "$RTENV_TMP/x"/*
	case "$f" in
		*.tar.xz)
			rt_untar_xz "$f" "$RTENV_TMP/x" \
				|| die "解包失败：$f（系统缺少 xz，可先安装 xz-utils）"
			;;
		*.tar.gz|*.tgz) tar -xzf "$f" -C "$RTENV_TMP/x" || die "解包失败：$f" ;;
		*) die "不支持的包格式：$f" ;;
	esac
	if [ "$strip" = "strip" ]; then
		inner=$(ls -A "$RTENV_TMP/x" | head -1)
		[ -d "$RTENV_TMP/x/$inner" ] || die "无法识别解包结构"
		mv "$RTENV_TMP/x/$inner"/* "$dest"/ 2>/dev/null
		mv "$RTENV_TMP/x/$inner"/.[!.]* "$dest"/ 2>/dev/null
	else
		mv "$RTENV_TMP/x"/* "$dest"/ 2>/dev/null
		mv "$RTENV_TMP/x"/.[!.]* "$dest"/ 2>/dev/null
	fi
	rm -rf "$RTENV_TMP/x"
}

rt_link() {
	ln -sf "$1" "/usr/bin/$2"
}

rt_mark() {
	printf '%s\n' "$2" > "$1/.rtenv-version"
}

# 已安装则跳过；RTENV_FORCE=1 可强制重装
rt_skip() {
	local dir="$1" name="$2"
	[ -n "$RTENV_FORCE" ] && return 1
	[ -f "$dir/.rtenv-version" ] || return 1
	log "$name 已安装（$(cat "$dir/.rtenv-version" 2>/dev/null)），跳过"
	return 0
}

# 覆盖安装前清除旧目录。只允许清安装基准目录内的路径，防止误删系统文件
rt_wipe() {
	local dir="$1" name="$2"
	[ -n "$RTENV_FORCE" ] || return 0
	[ -e "$dir" ] || return 0
	case "$dir" in
		"$RTENV_TARGET"/*) ;;
		*) warn "拒绝清除安装目录之外的路径：$dir"; return 0 ;;
	esac
	log "$name 覆盖安装：清除 $dir（$(rt_size "$dir")）"
	rm -rf "$dir"
}

rt_size() {
	du -sh "$1" 2>/dev/null | awk '{print $1}'
}

# 目录占用（KB 数值，用于相加）
rt_size_num() {
	du -sk "$1" 2>/dev/null | awk '{print $1+0}'
}

# KB 数值 -> 人类可读
rt_human() {
	awk -v k="${1:-0}" 'BEGIN{
		if (k >= 1048576) printf "%.1fG", k/1048576;
		else if (k >= 1024) printf "%.1fM", k/1024;
		else printf "%dK", k;
	}'
}

# ---------------------------------------------------------------
# 包管理器差异：OpenWrt 25.x 起用 apk，24.10 及更早用 opkg
# iStore 的判据同样是 /etc/apk/arch 是否存在（见 is-opkg 的 META_DIR）
# ---------------------------------------------------------------
rt_pkgmgr() {
	[ -s /etc/apk/arch ] && echo apk || echo opkg
}

# iStore 识别「已安装」的元数据目录（应用名.json 放这里的 meta/ 子目录）
rt_meta_dir() {
	[ -s /etc/apk/arch ] && echo /lib/apk || echo /usr/lib/opkg
}

rt_pkg_installed() {
	if [ "$(rt_pkgmgr)" = "apk" ]; then
		apk info -e "$1" >/dev/null 2>&1
	else
		opkg status "$1" 2>/dev/null | grep -q 'Status:.*installed'
	fi
}

rt_pkg_install() {
	if [ "$(rt_pkgmgr)" = "apk" ]; then
		apk add --allow-untrusted "$@" >/dev/null 2>&1
	else
		opkg install "$@" >/dev/null 2>&1
	fi
}

rt_pkg_remove() {
	if [ "$(rt_pkgmgr)" = "apk" ]; then
		apk del "$@" >/dev/null 2>&1
	else
		opkg remove --force-depends "$@" >/dev/null 2>&1
	fi
}

rt_pkg_update() {
	if [ "$(rt_pkgmgr)" = "apk" ]; then
		apk update >/dev/null 2>&1
	else
		opkg update >/dev/null 2>&1
	fi
}

# 装包：已装跳过；首次失败时刷新索引（OpenWrt 的索引在 /var，重启即清空）再试一次
rt_pkg_ensure() {
	local p
	for p in "$@"; do
		rt_pkg_installed "$p" && continue
		rt_pkg_install "$p" && continue
		log "刷新软件包索引后重试安装 $p"
		rt_pkg_update
		rt_pkg_installed "$p" && continue
		rt_pkg_install "$p" || return 1
	done
	return 0
}

# 根据已安装内容生成统一的 PATH / 环境文件
rt_sync_profile() {
	local TARGET="$1" p=""
	[ -d "$TARGET/python/bin" ] && p="$TARGET/python/bin:$p"
	[ -d "$TARGET/nodejs/bin" ] && p="$TARGET/nodejs/bin:$p"
	[ -d "$TARGET/go/bin" ]     && p="$TARGET/go/bin:$p"
	[ -d "$TARGET/go-path/bin" ] && p="$TARGET/go-path/bin:$p"
	[ -d "$TARGET/cargo/bin" ]  && p="$TARGET/cargo/bin:$p"
	[ -d "$TARGET/java/bin" ]   && p="$TARGET/java/bin:$p"
	[ -x "$TARGET/zig/zig" ]    && p="$TARGET/zig:$p"

	{
		echo "# 由「运行时环境」应用自动生成，请勿手工修改"
		echo "export PATH=\"$p\$PATH\""
		if [ -d "$TARGET/go" ]; then
			echo "export GOROOT=\"$TARGET/go\""
			echo "export GOPATH=\"$TARGET/go-path\""
			echo "export GOENV=\"$TARGET/go-path/env\""
		fi
		if [ -d "$TARGET/cargo/bin" ]; then
			echo "export RUSTUP_HOME=\"$TARGET/rustup\""
			echo "export CARGO_HOME=\"$TARGET/cargo\""
		fi
		[ -d "$TARGET/java/bin" ] && echo "export JAVA_HOME=\"$TARGET/java\""
		[ -x "$TARGET/zig/zig" ] && echo "export ZIG_GLOBAL_CACHE_DIR=\"$TARGET/zig-cache/global-cache\""
	} > /etc/profile.d/runtime-env.sh
	chmod 644 /etc/profile.d/runtime-env.sh
}

rt_is_running() {
	local p
	if [ -f "$RTENV_PID" ]; then
		p=$(cat "$RTENV_PID" 2>/dev/null)
		[ -n "$p" ] && [ -d "/proc/$p" ] && return 0
	fi
	ps w 2>/dev/null | grep -q '[r]untime-env/install\.sh'
}
