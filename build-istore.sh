#!/bin/sh
# 构建 iStore / OpenWrt 24.10 的 ipk 安装包（x86_64 与 aarch64_cortex-a53）
#
# 产出：
#   dist/istore/ipk/x86_64/luci-app-runtime-installer_<ver>-1_x86_64.ipk
#   dist/istore/ipk/aarch64_cortex-a53/luci-app-runtime-installer_<ver>-1_aarch64_cortex-a53.ipk
#
# 内置二进制（unzip / glibc 兼容层 / LuaJIT）按 PKG_SOURCE 从 GitHub Release 下载，
# 不进 git 仓库；iStore 元数据（meta json、图标、istorea/istoree 钩子）由
# app-meta-runtime-installer 包提供（见 istore/app-meta-runtime-installer）。
#
# 用法： sh build-istore.sh
set -e
cd "$(dirname "$0")"

VER=$(sed -n 's/^VER=//p' src/header.sh | head -1)
REL=1
GH_REPO=${GH_REPO:-HWYWL/runtime-env}
EPOCH=${SOURCE_DATE_EPOCH:-$(date +%s)}
PKG=luci-app-runtime-installer
OUTROOT=dist/istore/ipk
BUILD=.build-istore
CACHE=dist/istore/.cache

rm -rf "$BUILD" "$OUTROOT"
mkdir -p "$BUILD" "$CACHE" "$OUTROOT"

# ---------- 下载并校验资产包 ----------
ASSET_VER="runtime-installer-${VER}-assets.tar.gz"
ASSET_URL="https://github.com/${GH_REPO}/releases/download/v${VER}/${ASSET_VER}"
ASSET_SHA=$(sed -n 's/^PKG_HASH:=//p' istore/${PKG}/Makefile | head -1)
if [ ! -f "$CACHE/$ASSET_VER" ]; then
	echo "下载资产包：$ASSET_URL"
	curl -fL --retry 3 -o "$CACHE/$ASSET_VER.part" "$ASSET_URL"
	mv "$CACHE/$ASSET_VER.part" "$CACHE/$ASSET_VER"
fi
if [ -n "$ASSET_SHA" ]; then
	printf '%s  %s\n' "$ASSET_SHA" "$CACHE/$ASSET_VER" | sha256sum -c - >/dev/null
fi
tar -xzf "$CACHE/$ASSET_VER" -C "$BUILD"
ASSETS="$BUILD/assets"

# 去掉 CRLF，避免 busybox 报 "\r: not found"
fix_crlf() {
	for f in $(grep -rlI "$(printf '\r')" "$1" 2>/dev/null || true); do
		sed -i 's/\r$//' "$f"
	done
}

# 打包 ipk（外层为 gzip 压缩的 tar：debian-binary + control.tar.gz + data.tar.gz）
pack_ipk() {
	_pkg="$1" _data="$2" _ctrl="$3" _out="$4"
	rm -rf "$BUILD/outer"
	mkdir -p "$BUILD/outer"
	printf '2.0\n' > "$BUILD/outer/debian-binary"
	tar -czf "$BUILD/control.tar.gz" --owner=0 --group=0 --numeric-owner --sort=name -C "$_ctrl" .
	tar -czf "$BUILD/data.tar.gz" --owner=0 --group=0 --numeric-owner --sort=name -C "$_data" .
	cp "$BUILD/control.tar.gz" "$BUILD/data.tar.gz" "$BUILD/outer/"
	tar -czf "$_out" --owner=0 --group=0 --numeric-owner --sort=name \
		-C "$BUILD/outer" ./debian-binary ./control.tar.gz ./data.tar.gz
	chmod 644 "$_out"
}

# 组装主程序包的文件树（只含脚本与界面；meta/图标/istorea/istoree 归 app-meta 包）
stage_main() {
	_arch="$1" _dest="$2"
	rm -rf "$_dest"
	mkdir -p "$_dest/usr/libexec/runtime-installer/assets" \
		"$_dest/usr/libexec/runtime-installer/lib" \
		"$_dest/usr/lib/lua/luci/controller" \
		"$_dest/usr/lib/lua/luci/view/runtime-installer" \
		"$_dest/usr/share/luci/menu.d" \
		"$_dest/usr/share/rpcd/acl.d" \
		"$_dest/www/luci-static/resources/view/runtime-installer" \
		"$_dest/etc/config"

	cp src/payload/usr/libexec/runtime-installer/*.sh "$_dest/usr/libexec/runtime-installer/"
	cp src/payload/usr/libexec/runtime-installer/versions.conf "$_dest/usr/libexec/runtime-installer/"
	if [ "$_arch" = "x86_64" ]; then
		cp src/payload/usr/libexec/runtime-installer/lib/libgcc_s.so.1.x86_64 \
			"$_dest/usr/libexec/runtime-installer/lib/"
	fi
	cp "$ASSETS/unzip-$_arch" "$ASSETS/glibc-$_arch.tar.gz" "$ASSETS/luajit-$_arch.tar.gz" \
		"$_dest/usr/libexec/runtime-installer/assets/"
	cp src/payload/usr/lib/lua/luci/controller/runtime_installer.lua \
		"$_dest/usr/lib/lua/luci/controller/"
	cp src/payload/usr/lib/lua/luci/view/runtime-installer/fallback.htm \
		"$_dest/usr/lib/lua/luci/view/runtime-installer/"
	cp src/payload/usr/share/luci/menu.d/luci-app-runtime-installer.json \
		"$_dest/usr/share/luci/menu.d/"
	cp src/payload/usr/share/rpcd/acl.d/luci-app-runtime-installer.json \
		"$_dest/usr/share/rpcd/acl.d/"
	cp src/payload/www/luci-static/resources/view/runtime-installer/main.js \
		"$_dest/www/luci-static/resources/view/runtime-installer/"
	cp istore/${PKG}/config/runtime_installer "$_dest/etc/config/runtime_installer"

	fix_crlf "$_dest"
	chmod 755 "$_dest/usr/libexec/runtime-installer/"*.sh \
		"$_dest/usr/libexec/runtime-installer/assets/unzip-$_arch"
	chmod 644 "$_dest/usr/libexec/runtime-installer/versions.conf" \
		"$_dest/usr/libexec/runtime-installer/assets/glibc-$_arch.tar.gz" \
		"$_dest/usr/libexec/runtime-installer/assets/luajit-$_arch.tar.gz" \
		"$_dest/usr/lib/lua/luci/controller/runtime_installer.lua" \
		"$_dest/usr/lib/lua/luci/view/runtime-installer/fallback.htm" \
		"$_dest/usr/share/luci/menu.d/luci-app-runtime-installer.json" \
		"$_dest/usr/share/rpcd/acl.d/luci-app-runtime-installer.json" \
		"$_dest/www/luci-static/resources/view/runtime-installer/main.js" \
		"$_dest/etc/config/runtime_installer"
	[ -f "$_dest/usr/libexec/runtime-installer/lib/libgcc_s.so.1.x86_64" ] && \
		chmod 644 "$_dest/usr/libexec/runtime-installer/lib/libgcc_s.so.1.x86_64"
	return 0
}

# 生成控制文件（postinst / prerm / postrm 与 build-apk.sh 的 apk 脚本保持一致）
make_ctrl() {
	_arch="$1" _ctrl="$2" _size="$3"
	rm -rf "$_ctrl"
	mkdir -p "$_ctrl"
	printf '/etc/config/runtime_installer\n' > "$_ctrl/conffiles"

	cat > "$_ctrl/postinst" <<'EOF'
#!/bin/sh
# 首次安装/升级：迁移旧版 runtime_env 配置，清理旧入口，刷新 LuCI 与 rpcd
[ -n "${IPKG_INSTROOT:-}" ] && exit 0

if [ -f /etc/config/runtime_env ]; then
	uci -q get runtime_installer.@runtime_installer[0] >/dev/null 2>&1 || \
		uci -q add runtime_installer runtime_installer >/dev/null 2>&1
	for o in path target comps mode; do
		v=$(uci -q get runtime_env.@runtime_env[0].$o 2>/dev/null) || v=""
		[ -n "$v" ] && uci -q set runtime_installer.@runtime_installer[0].$o="$v"
	done
	uci -q commit runtime_installer >/dev/null 2>&1 || true
	rm -f /etc/config/runtime_env 2>/dev/null || true
fi
rm -f /usr/share/luci/menu.d/luci-app-runtime-env.json \
	/usr/share/rpcd/acl.d/luci-app-runtime-env.json \
	/usr/lib/lua/luci/controller/runtime_env.lua \
	/lib/apk/meta/runtime-env.json /usr/lib/opkg/meta/runtime-env.json \
	/etc/profile.d/runtime-env.sh \
	/www/luci-static/resources/app-icons/runtime-env.png 2>/dev/null || true
rm -rf /usr/libexec/runtime-env /www/luci-static/resources/view/runtime-env 2>/dev/null || true
# 旧 .run 安装包会同时放两个架构的资产；清掉非本机架构的，避免包卸载后残留
if [ "$(uname -m)" = "x86_64" ]; then
	rm -f /usr/libexec/runtime-installer/assets/*aarch64* 2>/dev/null || true
else
	rm -f /usr/libexec/runtime-installer/assets/*x86_64* 2>/dev/null || true
fi
/etc/init.d/rpcd reload >/dev/null 2>&1 || /etc/init.d/rpcd restart >/dev/null 2>&1 || true
rm -rf /tmp/luci-indexcache /tmp/luci-indexcache.* /tmp/luci-modulecache 2>/dev/null || true
exit 0
EOF

	cat > "$_ctrl/prerm" <<'EOF'
#!/bin/sh
[ -n "${IPKG_INSTROOT:-}" ] && exit 0
# 卸载/升级前停掉正在进行的安装任务；已装运行时在数据盘，保持不动
if [ -x /usr/libexec/runtime-installer/stop.sh ]; then
	/usr/libexec/runtime-installer/stop.sh >/dev/null 2>&1 || true
fi
exit 0
EOF

	cat > "$_ctrl/postrm" <<'EOF'
#!/bin/sh
[ -n "${IPKG_INSTROOT:-}" ] && exit 0
rm -rf /tmp/runtime-installer /tmp/runtime-installer-dl /tmp/runtime-installer-detect 2>/dev/null || true
rm -rf /tmp/luci-indexcache /tmp/luci-indexcache.* /tmp/luci-modulecache 2>/dev/null || true
rmdir /usr/libexec/runtime-installer/assets /usr/libexec/runtime-installer/lib \
	/usr/libexec/runtime-installer /www/luci-static/resources/view/runtime-installer 2>/dev/null || true
rmdir /usr/libexec/istorea /usr/libexec/istoree 2>/dev/null || true
/etc/init.d/rpcd reload >/dev/null 2>&1 || /etc/init.d/rpcd restart >/dev/null 2>&1 || true
exit 0
EOF
	chmod 755 "$_ctrl/postinst" "$_ctrl/prerm" "$_ctrl/postrm"
	chmod 644 "$_ctrl/conffiles"

	cat > "$_ctrl/control" <<EOF
Package: ${PKG}
Version: ${VER}-${REL}
Depends: libc, luci-base, luci-compat, curl, ca-bundle, tar, xz-utils, coreutils-stat
Source: https://github.com/${GH_REPO}
SourceName: ${PKG}
License: MIT
Section: luci
SourceDateEpoch: ${EPOCH}
Maintainer: 一叶秋枫 <https://github.com/HWYWL>
Architecture: ${_arch}
Installed-Size: ${_size}
Description: 运行环境安装器 - 一键把 Python、Node.js、Go、Rust、Zig、Java、Deno、Bun、LuaJIT、PHP 装到数据盘
 自动配置国内镜像、缓存目录与 PATH，运行时本体不占系统分区，支持 OpenWrt 24.10+ 与 25.x。
EOF
	chmod 644 "$_ctrl/control"
}

# ---------- 逐个架构打包 ----------
for pair in "x86_64:x86_64" "aarch64:aarch64_cortex-a53"; do
	ASSET_ARCH=${pair%%:*}
	PKG_ARCH=${pair##*:}
	DATA="$BUILD/data-$PKG_ARCH"
	CTRL="$BUILD/ctrl-$PKG_ARCH"
	stage_main "$ASSET_ARCH" "$DATA"
	SIZE=$(find "$DATA" -type f -printf '%s\n' | awk '{s+=$1} END{print s}')
	make_ctrl "$PKG_ARCH" "$CTRL" "$SIZE"
	mkdir -p "$OUTROOT/$PKG_ARCH"
	pack_ipk "$PKG" "$DATA" "$CTRL" \
		"$OUTROOT/$PKG_ARCH/${PKG}_${VER}-${REL}_${PKG_ARCH}.ipk"
done

( cd "$OUTROOT" && find . -name '*.ipk' -type f | sort | while read -r f; do
	printf '%s  %s\n' "$(sha256sum "$f" | cut -d' ' -f1)" "${f#./}"
done > SHA256SUMS )

rm -rf "$BUILD"

printf '\n构建完成（iStore ipk）：\n'
find "$OUTROOT" -name '*.ipk' -type f | sort | while read -r f; do
	printf '  %s  %s 字节\n' "$f" "$(wc -c < "$f" | tr -d ' ')"
done
printf '  版本    v%s-%s\n' "$VER" "$REL"
printf '  校验    %s/SHA256SUMS\n\n' "$OUTROOT"
