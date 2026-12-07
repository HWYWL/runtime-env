#!/bin/sh
# 运行时环境 - 安装器
# 用法： install.sh <安装基准目录> <组件,逗号分隔>

. /usr/libexec/runtime-env/common.sh
. /usr/libexec/runtime-env/versions.conf

TARGET="$1"
COMPS="$2"

[ -n "$TARGET" ] || die "缺少安装目录参数"
[ -n "$COMPS" ] || die "未选择要安装的运行时"

ARCH=$(rt_arch)
RTENV_TARGET="$TARGET"
export RTENV_TARGET

mkdir -p "$TARGET" || die "无法创建目录：$TARGET"
RTENV_TMP="$TARGET/.rtdl"
rm -rf "$RTENV_TMP"
mkdir -p "$RTENV_TMP"
export RTENV_TMP

comp_size() {
	case "$1" in
		python) echo "$SIZE_python" ;;
		nodejs) echo "$SIZE_nodejs" ;;
		go) echo "$SIZE_go" ;;
		rust) echo "$SIZE_rust" ;;
		zig) echo "$SIZE_zig" ;;
		java) echo "$SIZE_java" ;;
		*) echo 0 ;;
	esac
}

NEED=0
for c in $(echo "$COMPS" | tr ',' ' '); do
	NEED=$((NEED + $(comp_size "$c")))
done

FREE=$(rt_free_mb "$TARGET")
log "安装基准目录：$TARGET"
log "CPU 架构：$ARCH    可用空间：${FREE} MB    预计需要：${NEED} MB"
[ "$FREE" -ge "$NEED" ] || die "空间不足：需要 ${NEED} MB，$TARGET 仅剩 ${FREE} MB"

# ---------------------------------------------------------------- Python
fix_python_wrappers() {
	local dest="$1" f line size
	line="'''exec' $dest/bin/python3.13 \"\$0\" \"\$@\""
	for f in "$dest"/bin/*; do
		# 只处理真正的文本包装脚本：跳过软链与二进制
		[ -L "$f" ] && continue
		[ -f "$f" ] || continue
		size=$(stat -c %s "$f" 2>/dev/null)
		[ -n "$size" ] && [ "$size" -lt 16384 ] || continue
		head -n 1 "$f" 2>/dev/null | grep -q '^#!/bin/sh' || continue
		grep -q 'realpath' "$f" 2>/dev/null || continue
		awk -v repl="$line" 'NR==2 && /realpath/ { print repl; next } { print }' "$f" > "$f.new" \
			&& mv "$f.new" "$f" && chmod 755 "$f"
		log "  修正包装脚本：$(basename "$f")"
	done
}

install_python() {
	step "Python $PY_VER"
	local dest="$TARGET/python" pyarch file url sha
	rt_skip "$dest" "Python" && return 0
	case "$ARCH" in
		aarch64) pyarch=aarch64-unknown-linux-musl ;;
		x86_64)  pyarch=x86_64-unknown-linux-musl ;;
	esac
	file="cpython-$PY_VER+$PY_TAG-$pyarch-install_only.tar.gz"
	eval "sha=\$PY_SHA_$ARCH"
	urls=$(rt_urls "$file" \
		"https://gh-proxy.com/https://github.com/astral-sh/python-build-standalone/releases/download/$PY_TAG/$file" \
		"https://github.com/astral-sh/python-build-standalone/releases/download/$PY_TAG/$file")

	rt_download "$urls" "$RTENV_TMP/py.tar.gz" "$sha" "Python $PY_VER ($ARCH)"

	# 与 apk 版冲突时先卸载，否则软链会被覆盖
	if rt_pkg_installed python3; then
		log "检测到 apk 版 python3，先卸载以避免冲突"
		apk del python3 python3-pip >/dev/null 2>&1 || warn "apk 卸载 python3 失败，继续"
	fi

	rt_extract "$RTENV_TMP/py.tar.gz" "$dest" strip
	rm -f "$RTENV_TMP/py.tar.gz"
	fix_python_wrappers "$dest"

	rt_link "$dest/bin/python3" python3
	rt_link "$dest/bin/python3" python
	rt_link "$dest/bin/pip3" pip3
	rt_link "$dest/bin/pip3" pip

	mkdir -p "$dest/pip-cache"
	cat > /etc/pip.conf << EOF
[global]
index-url = https://mirrors.aliyun.com/pypi/simple/
trusted-host = mirrors.aliyun.com
cache-dir = $dest/pip-cache
disable-pip-version-check = true
timeout = 60
EOF

	rt_mark "$dest" "$PY_VER"
	log "Python 完成：$dest（$(rt_size "$dest")）"
}

# ---------------------------------------------------------------- Node.js
install_nodejs() {
	step "Node.js $NODE_VER"
	local dest="$TARGET/nodejs" narch file url sha
	rt_skip "$dest" "Node.js" && return 0
	case "$ARCH" in
		aarch64) narch=arm64 ;;
		x86_64)  narch=x64 ;;
	esac
	file="node-$NODE_VER-linux-$narch-musl.tar.xz"
	eval "sha=\$NODE_SHA_$ARCH"
	urls=$(rt_urls "$file" \
		"https://unofficial-builds.nodejs.org/download/release/$NODE_VER/$file")

	rt_download "$urls" "$RTENV_TMP/node.tar.xz" "$sha" "Node.js $NODE_VER ($ARCH musl)"
	rt_extract "$RTENV_TMP/node.tar.xz" "$dest" strip
	rm -f "$RTENV_TMP/node.tar.xz"

	rt_link "$dest/bin/node" node
	rt_link "$dest/bin/npm" npm
	rt_link "$dest/bin/npx" npx

	mkdir -p "$dest/etc" "$dest/npm-cache"
	cat > "$dest/etc/npmrc" << EOF
registry=https://registry.npmmirror.com
cache=$dest/npm-cache
fund=false
audit=false
EOF

	rt_mark "$dest" "$NODE_VER"
	log "Node.js 完成：$dest（$(rt_size "$dest")）"
}

# ---------------------------------------------------------------- Go
install_go() {
	step "Go $GO_VER"
	local dest="$TARGET/go" garch file url sha gopath
	rt_skip "$dest" "Go" && return 0
	case "$ARCH" in
		aarch64) garch=arm64 ;;
		x86_64)  garch=amd64 ;;
	esac
	file="go$GO_VER.linux-$garch.tar.gz"
	eval "sha=\$GO_SHA_$ARCH"
	urls=$(rt_urls "$file" \
		"https://mirrors.aliyun.com/golang/$file" \
		"https://mirrors.ustc.edu.cn/golang/$file")

	rt_download "$urls" "$RTENV_TMP/go.tar.gz" "$sha" "Go $GO_VER ($ARCH)"
	rt_extract "$RTENV_TMP/go.tar.gz" "$dest" strip
	rm -f "$RTENV_TMP/go.tar.gz"

	gopath="$TARGET/go-path"
	mkdir -p "$gopath/bin" "$gopath/pkg/mod" "$gopath/cache/build"
	export GOENV="$gopath/env"
	"$dest/bin/go" env -w GOPATH="$gopath" >/dev/null 2>&1
	"$dest/bin/go" env -w GOCACHE="$gopath/cache/build" >/dev/null 2>&1
	"$dest/bin/go" env -w GOMODCACHE="$gopath/pkg/mod" >/dev/null 2>&1
	"$dest/bin/go" env -w GOPROXY="https://goproxy.cn,direct" >/dev/null 2>&1
	"$dest/bin/go" env -w GOSUMDB="sum.golang.google.cn" >/dev/null 2>&1
	"$dest/bin/go" env -w GOFLAGS="-buildvcs=false" >/dev/null 2>&1

	rt_link "$dest/bin/go" go
	rt_link "$dest/bin/gofmt" gofmt

	rt_mark "$dest" "$GO_VER"
	log "Go 完成：$dest（$(rt_size "$dest")），GOPATH=$gopath"
}

# ---------------------------------------------------------------- Rust
install_rust() {
	step "Rust (rustup, musl 工具链)"
	local rustup_home="$TARGET/rustup" cargo_home="$TARGET/cargo"
	rt_skip "$cargo_home" "Rust" && return 0
	local triple="$ARCH-unknown-linux-musl" sha tc ver

	eval "sha=\$RUSTUP_SHA_$ARCH"
	urls=$(rt_urls "rustup-init-$ARCH" \
		"https://rsproxy.cn/rustup/dist/$triple/rustup-init" \
		"https://static.rust-lang.org/rustup/dist/$triple/rustup-init")
	rt_download "$urls" \
		"$RTENV_TMP/rustup-init" "$sha" "rustup-init ($ARCH musl)"
	chmod 755 "$RTENV_TMP/rustup-init"

	mkdir -p "$rustup_home" "$cargo_home"
	log "正在安装工具链（约 400 MB，请耐心等待）..."
	RUSTUP_HOME="$rustup_home" CARGO_HOME="$cargo_home" \
	RUSTUP_DIST_SERVER=https://rsproxy.cn RUSTUP_UPDATE_ROOT=https://rsproxy.cn/rustup \
		"$RTENV_TMP/rustup-init" -y --no-modify-path --profile minimal \
		--default-toolchain "stable-$triple" >>/dev/null 2>&1 \
		|| {
			warn "国内镜像失败，改用官方源重试"
			RUSTUP_HOME="$rustup_home" CARGO_HOME="$cargo_home" \
				"$RTENV_TMP/rustup-init" -y --no-modify-path --profile minimal \
				--default-toolchain "stable-$triple" >/dev/null 2>&1
		}
	[ -x "$cargo_home/bin/rustc" ] || die "Rust 工具链安装失败"
	rm -f "$RTENV_TMP/rustup-init"

	# x86_64 的 rustc/cargo 动态依赖 libgcc_s.so.1（musl 自身不提供，aarch64 产物不需要）
	if ! "$cargo_home/bin/rustc" -V >/dev/null 2>&1; then
		if [ ! -e /usr/lib/libgcc_s.so.1 ] && [ ! -e /lib/libgcc_s.so.1 ]; then
			log "补齐 libgcc_s.so.1（rustc 运行时依赖）"
			apk add --allow-untrusted libgcc1 >/dev/null 2>&1 || true
		fi
		if [ ! -e /usr/lib/libgcc_s.so.1 ] && [ ! -e /lib/libgcc_s.so.1 ]; then
			if [ -f "$RTENV_BASE/lib/libgcc_s.so.1.$ARCH" ]; then
				cp "$RTENV_BASE/lib/libgcc_s.so.1.$ARCH" /usr/lib/libgcc_s.so.1
				chmod 755 /usr/lib/libgcc_s.so.1
			else
				warn "缺少 libgcc_s.so.1，rustc 可能无法运行"
			fi
		fi
		"$cargo_home/bin/rustc" -V >/dev/null 2>&1 || warn "rustc 仍无法运行，请手动执行 apk add libgcc1"
	fi

	log "安装 rustfmt / clippy 组件"
	RUSTUP_HOME="$rustup_home" CARGO_HOME="$cargo_home" \
		"$cargo_home/bin/rustup" component add rustfmt clippy >/dev/null 2>&1 || warn "组件安装失败，不影响基本使用"

	cat > "$cargo_home/config.toml" << EOF
[source.crates-io]
replace-with = 'rsproxy-sparse'

[source.rsproxy-sparse]
registry = "sparse+https://rsproxy.cn/index/"

[net]
git-fetch-with-cli = true

[target.$triple]
linker = "rust-lld"
EOF

	tc=$(ls -d "$rustup_home"/toolchains/stable-* 2>/dev/null | head -1)
	if [ -n "$tc" ] && [ -e "$tc/lib/rustlib/$triple/bin/rust-lld" ]; then
		ln -sf "$tc/lib/rustlib/$triple/bin/rust-lld" /usr/bin/rust-lld
	fi

	for b in rustc cargo rustup rustfmt cargo-clippy clippy-driver; do
		[ -e "$cargo_home/bin/$b" ] && rt_link "$cargo_home/bin/$b" "$b"
	done

	# 让 cron / 服务无需环境变量也能找到
	rm -rf /root/.cargo /root/.rustup
	ln -sfn "$cargo_home" /root/.cargo
	ln -sfn "$rustup_home" /root/.rustup

	ver=$("$cargo_home/bin/rustc" -V 2>/dev/null | awk '{print $2}')
	rt_mark "$cargo_home" "${ver:-stable}"
	log "Rust 完成：$cargo_home（$(rt_size "$cargo_home") + 工具链 $(rt_size "$rustup_home")）"
}

# ---------------------------------------------------------------- Zig
install_zig() {
	step "Zig $ZIG_VER"
	local dest="$TARGET/zig" zarch file url sha
	rt_skip "$dest" "Zig" && return 0
	case "$ARCH" in
		aarch64) zarch=aarch64 ;;
		x86_64)  zarch=x86_64 ;;
	esac
	file="zig-$zarch-linux-$ZIG_VER.tar.xz"
	eval "sha=\$ZIG_SHA_$ARCH"
	urls=$(rt_urls "$file" \
		"https://ziglang.org/download/$ZIG_VER/$file")

	rt_download "$urls" "$RTENV_TMP/zig.tar.xz" "$sha" "Zig $ZIG_VER ($ARCH)"
	rt_extract "$RTENV_TMP/zig.tar.xz" "$dest" strip
	rm -f "$RTENV_TMP/zig.tar.xz"

	mkdir -p "$TARGET/zig-cache/global-cache"
	rt_link "$dest/zig" zig

	rt_mark "$dest" "$ZIG_VER"
	log "Zig 完成：$dest（$(rt_size "$dest")）"
}

# ---------------------------------------------------------------- Java
install_java() {
	step "Java (OpenJDK $JAVA_VER LTS, musl)"
	local dest="$TARGET/java" file url sha verurl
	rt_skip "$dest" "Java" && return 0
	eval "file=\$JAVA_FILE_$ARCH"
	eval "sha=\$JAVA_SHA_$ARCH"
	verurl=$(echo "$JAVA_VER" | sed 's/+/%2B/')
	urls=$(rt_urls "$file" \
		"https://github.com/adoptium/temurin25-binaries/releases/download/jdk-$verurl/$file" \
		"https://gh-proxy.com/https://github.com/adoptium/temurin25-binaries/releases/download/jdk-$verurl/$file")

	rt_download "$urls" "$RTENV_TMP/java.tar.gz" "$sha" "OpenJDK $JAVA_VER ($ARCH musl)"
	rt_extract "$RTENV_TMP/java.tar.gz" "$dest" strip
	rm -f "$RTENV_TMP/java.tar.gz"

	for b in java javac jar jshell keytool jlink; do
		[ -e "$dest/bin/$b" ] && rt_link "$dest/bin/$b" "$b"
	done

	rt_mark "$dest" "$JAVA_VER"
	log "Java 完成：$dest（$(rt_size "$dest")）"
}

# ---------------------------------------------------------------- 收尾
write_state() {
	local disk
	disk=$(dirname "$TARGET")
	[ -f /etc/config/runtime_env ] || printf "config runtime_env\n\toption path ''\n" > /etc/config/runtime_env
	uci -q set runtime_env.@runtime_env[0].path="$disk" || true
	uci -q set runtime_env.@runtime_env[0].target="$TARGET" || true
	uci -q set runtime_env.@runtime_env[0].comps="$COMPS" || true
	uci -q commit runtime_env || true
}

# ---------------------------------------------------------------- 主流程
log "=============================================="
log " 运行时环境 一键安装开始"
log "=============================================="

for c in $(echo "$COMPS" | tr ',' ' '); do
	case "$c" in
		python) install_python ;;
		nodejs) install_nodejs ;;
		go)     install_go ;;
		rust)   install_rust ;;
		zig)    install_zig ;;
		java)   install_java ;;
		*) warn "未知组件：$c" ;;
	esac
done

# 补齐 /usr/bin 命令软链（已安装但软链丢失时也能修复）
ensure_links() {
	local d="$TARGET" tc
	if [ -f "$d/python/.rtenv-version" ]; then
		[ -e /usr/bin/python3 ] || rt_link "$d/python/bin/python3" python3
		[ -e /usr/bin/python ]  || rt_link "$d/python/bin/python3" python
		[ -e /usr/bin/pip3 ]    || rt_link "$d/python/bin/pip3" pip3
		[ -e /usr/bin/pip ]     || rt_link "$d/python/bin/pip3" pip
	fi
	if [ -f "$d/nodejs/.rtenv-version" ]; then
		[ -e /usr/bin/node ] || rt_link "$d/nodejs/bin/node" node
		[ -e /usr/bin/npm ]  || rt_link "$d/nodejs/bin/npm" npm
		[ -e /usr/bin/npx ]  || rt_link "$d/nodejs/bin/npx" npx
	fi
	if [ -f "$d/go/.rtenv-version" ]; then
		[ -e /usr/bin/go ]    || rt_link "$d/go/bin/go" go
		[ -e /usr/bin/gofmt ] || rt_link "$d/go/bin/gofmt" gofmt
	fi
	if [ -f "$d/cargo/.rtenv-version" ]; then
		for b in rustc cargo rustup rustfmt cargo-clippy clippy-driver; do
			[ -e "/usr/bin/$b" ] || { [ -e "$d/cargo/bin/$b" ] && rt_link "$d/cargo/bin/$b" "$b"; }
		done
		if [ ! -e /usr/bin/rust-lld ]; then
			tc=$(ls -d "$d"/rustup/toolchains/stable-* 2>/dev/null | head -1)
			[ -n "$tc" ] && [ -e "$tc/lib/rustlib/$ARCH-unknown-linux-musl/bin/rust-lld" ] \
				&& ln -sf "$tc/lib/rustlib/$ARCH-unknown-linux-musl/bin/rust-lld" /usr/bin/rust-lld
		fi
	fi
	if [ -f "$d/zig/.rtenv-version" ]; then
		[ -e /usr/bin/zig ] || rt_link "$d/zig/zig" zig
	fi
	if [ -f "$d/java/.rtenv-version" ]; then
		for b in java javac jar jshell keytool jlink; do
			[ -e "/usr/bin/$b" ] || { [ -e "$d/java/bin/$b" ] && rt_link "$d/java/bin/$b" "$b"; }
		done
	fi
}

ensure_links

sync_profile() {
	rt_sync_profile "$TARGET"
	log "已写入 /etc/profile.d/runtime-env.sh"
}

sync_profile
write_state
rm -rf "$RTENV_TMP"

step "全部完成"
log "安装位置：$TARGET"
for c in $(echo "$COMPS" | tr ',' ' '); do
	case "$c" in
		rust) d="$TARGET/cargo" ;;
		*)    d="$TARGET/$c" ;;
	esac
	log "  $c -> $(cat "$d/.rtenv-version" 2>/dev/null || echo '已安装')"
done
log "重新登录 SSH 或执行 . /etc/profile.d/runtime-env.sh 即可生效"
