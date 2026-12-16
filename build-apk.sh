#!/bin/sh
# 构建 iStore / OpenWrt 25.12+ 的 apk 安装包（未签名，x86_64 与 aarch64_generic）
#
# 产出：
#   dist/istore/apk/x86_64/luci-app-runtime-installer-<ver>-r1.apk
#   dist/istore/apk/aarch64_generic/luci-app-runtime-installer-<ver>-r1.apk
#
# 需要 Linux（WSL 也可）root 环境 + chroot，使用 Alpine minirootfs 里的
# apk-tools 3.x（apk mkpkg）生成 OpenWrt 25.12 的 ADB 容器包；若已有 Linux
# 机器带 apk-tools 3.x，可设 APK_ROOT 跳过 Alpine 下载。
# 用法（WSL 中）： cd /mnt/e/GitHub/runtime-env && sh build-apk.sh
set -e

PROJ=$(cd "$(dirname "$0")" && pwd)
cd "$PROJ"
VER=$(sed -n 's/^VER=//p' src/header.sh | head -1)
REL=1
APK_VER="${VER}-r${REL}"
GH_REPO=${GH_REPO:-HWYWL/runtime-env}
PKG=luci-app-runtime-installer
OUTROOT="$PROJ/dist/istore/apk"
WORK=${WORK:-/tmp/runtime-installer-apk-build}
ALPINE_URL=${ALPINE_URL:-https://mirrors.tuna.tsinghua.edu.cn/alpine/v3.23/releases/x86_64/alpine-minirootfs-3.23.8-x86_64.tar.gz}
CACHE="$PROJ/dist/istore/.cache"
SEED_ASSET=${ASSET_TAR:-}

[ "$(id -u)" = 0 ] || { echo "请以 root 运行（需要 chroot 调用 apk mkpkg）" >&2; exit 1; }
rm -rf "$OUTROOT" "$WORK"
mkdir -p "$OUTROOT" "$WORK" "$CACHE"

# ---------- 下载并校验资产包 ----------
ASSET_VER="runtime-installer-${VER}-assets.tar.gz"
ASSET_URL="https://github.com/${GH_REPO}/releases/download/v${VER}/${ASSET_VER}"
ASSET_SHA=$(sed -n 's/^PKG_HASH:=//p' istore/${PKG}/Makefile | head -1)
if [ -n "$SEED_ASSET" ] && [ -f "$SEED_ASSET" ]; then
	cp "$SEED_ASSET" "$WORK/$ASSET_VER"
fi
if [ ! -f "$CACHE/$ASSET_VER" ]; then
	if [ -f "$WORK/$ASSET_VER" ]; then
		cp "$WORK/$ASSET_VER" "$CACHE/$ASSET_VER"
	else
		echo "下载资产包：$ASSET_URL"
		curl -fL --retry 3 -o "$CACHE/$ASSET_VER.part" "$ASSET_URL"
		mv "$CACHE/$ASSET_VER.part" "$CACHE/$ASSET_VER"
	fi
fi
if [ -n "$ASSET_SHA" ]; then
	printf '%s  %s\n' "$ASSET_SHA" "$CACHE/$ASSET_VER" | sha256sum -c - >/dev/null
fi
tar -xzf "$CACHE/$ASSET_VER" -C "$WORK"
ASSETS="$WORK/assets"

# ---------- Alpine minirootfs（提供 apk mkpkg） ----------
if [ -z "${APK_ROOT:-}" ]; then
	APK_ROOT="$WORK/alpine"
	[ -f "$WORK/alpine.tar.gz" ] || curl -fsSL -o "$WORK/alpine.tar.gz" "$ALPINE_URL"
	rm -rf "$APK_ROOT"
	mkdir -p "$APK_ROOT"
	tar -xzf "$WORK/alpine.tar.gz" -C "$APK_ROOT"
	APK_CMD="chroot $APK_ROOT /sbin/apk"
	VIS="/work"
	WORK_IN_CHROOT="$APK_ROOT/work"
else
	APK_CMD="apk"
	VIS="$WORK"
	WORK_IN_CHROOT="$WORK"
fi
rm -rf "$WORK_IN_CHROOT"
mkdir -p "$WORK_IN_CHROOT/out" "$WORK/scripts"

# ---------- 主程序包 staging ----------
# 用法：stage_root <资产架构 x86_64|aarch64> <目标根目录>
stage_root() {
	_arch="$1" _dest="$2"
	rm -rf "$_dest"
	mkdir -p "$_dest/usr/libexec/runtime-installer/assets" \
		"$_dest/usr/libexec/runtime-installer/lib" \
		"$_dest/usr/lib/lua/luci/controller" \
		"$_dest/usr/lib/lua/luci/view/runtime-installer" \
		"$_dest/usr/share/luci/menu.d" \
		"$_dest/usr/share/rpcd/acl.d" \
		"$_dest/www/luci-static/resources/view/runtime-installer" \
		"$_dest/etc/config" \
		"$_dest/lib/apk/packages"

	cp "$PROJ"/src/payload/usr/libexec/runtime-installer/*.sh \
		"$_dest/usr/libexec/runtime-installer/"
	cp "$PROJ"/src/payload/usr/libexec/runtime-installer/versions.conf \
		"$_dest/usr/libexec/runtime-installer/"
	if [ "$_arch" = "x86_64" ]; then
		cp "$PROJ"/src/payload/usr/libexec/runtime-installer/lib/libgcc_s.so.1.x86_64 \
			"$_dest/usr/libexec/runtime-installer/lib/"
	fi
	cp "$ASSETS/unzip-$_arch" "$ASSETS/glibc-$_arch.tar.gz" "$ASSETS/luajit-$_arch.tar.gz" \
		"$_dest/usr/libexec/runtime-installer/assets/"
	cp "$PROJ"/src/payload/usr/lib/lua/luci/controller/runtime_installer.lua \
		"$_dest/usr/lib/lua/luci/controller/"
	cp "$PROJ"/src/payload/usr/lib/lua/luci/view/runtime-installer/fallback.htm \
		"$_dest/usr/lib/lua/luci/view/runtime-installer/"
	cp "$PROJ"/src/payload/usr/share/luci/menu.d/luci-app-runtime-installer.json \
		"$_dest/usr/share/luci/menu.d/"
	cp "$PROJ"/src/payload/usr/share/rpcd/acl.d/luci-app-runtime-installer.json \
		"$_dest/usr/share/rpcd/acl.d/"
	cp "$PROJ"/src/payload/www/luci-static/resources/view/runtime-installer/main.js \
		"$_dest/www/luci-static/resources/view/runtime-installer/"
	cp "$PROJ"/istore/${PKG}/config/runtime_installer "$_dest/etc/config/runtime_installer"

	# 去掉 CRLF
	for f in $(grep -rlI "$(printf '\r')" "$_dest" 2>/dev/null || true); do
		sed -i 's/\r$//' "$f"
	done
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

	# apk 包文件清单与 conffiles（与 OpenWrt include/package-pack.mk 一致）
	( cd "$_dest" && find . -type f -printf '/%P\n' | grep -v '^/lib/apk/packages/' | sort ) \
		> "$_dest/lib/apk/packages/${PKG}.list"
	printf '/etc/config/runtime_installer\n' > "$_dest/lib/apk/packages/${PKG}.conffiles"
	printf '/etc/config/runtime_installer %s\n' \
		"$(sha256sum "$_dest/etc/config/runtime_installer" | cut -d' ' -f1)" \
		> "$_dest/lib/apk/packages/${PKG}.conffiles_static"
	chmod 644 "$_dest/lib/apk/packages/"*
}

# ---------- 安装/卸载脚本（OpenWrt apk 约定） ----------
cat > "$WORK/scripts/post-install" <<'EOF'
#!/bin/sh
[ "${IPKG_NO_SCRIPT}" = "1" ] && exit 0
[ -s ${IPKG_INSTROOT}/lib/functions.sh ] || exit 0
. ${IPKG_INSTROOT}/lib/functions.sh
export root="${IPKG_INSTROOT}"
export pkgname="luci-app-runtime-installer"
default_postinst
[ -n "${IPKG_INSTROOT}" ] && exit 0

# 首次安装/升级：迁移旧版 runtime_env 配置，清理旧入口，刷新 LuCI 与 rpcd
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
{
	printf '#!/bin/sh\nexport PKG_UPGRADE=1\n'
	tail -n +2 "$WORK/scripts/post-install"
} > "$WORK/scripts/post-upgrade"

cat > "$WORK/scripts/pre-deinstall" <<'EOF'
#!/bin/sh
[ -s ${IPKG_INSTROOT}/lib/functions.sh ] || exit 0
. ${IPKG_INSTROOT}/lib/functions.sh
export root="${IPKG_INSTROOT}"
export pkgname="luci-app-runtime-installer"
default_prerm
[ -n "${IPKG_INSTROOT}" ] && exit 0
# 卸载/升级前停掉正在进行的安装任务；已装运行时在数据盘，保持不动
if [ -x /usr/libexec/runtime-installer/stop.sh ]; then
	/usr/libexec/runtime-installer/stop.sh >/dev/null 2>&1 || true
fi
exit 0
EOF

cat > "$WORK/scripts/post-deinstall" <<'EOF'
#!/bin/sh
[ -n "${IPKG_INSTROOT}" ] && exit 0
rm -rf /tmp/runtime-installer /tmp/runtime-installer-dl /tmp/runtime-installer-detect 2>/dev/null || true
rm -rf /tmp/luci-indexcache /tmp/luci-indexcache.* /tmp/luci-modulecache 2>/dev/null || true
rmdir /usr/libexec/runtime-installer/assets /usr/libexec/runtime-installer/lib \
	/usr/libexec/runtime-installer /www/luci-static/resources/view/runtime-installer 2>/dev/null || true
rmdir /usr/libexec/istorea /usr/libexec/istoree 2>/dev/null || true
/etc/init.d/rpcd reload >/dev/null 2>&1 || /etc/init.d/rpcd restart >/dev/null 2>&1 || true
exit 0
EOF
chmod 755 "$WORK/scripts/"*

# ---------- 逐个架构打包 ----------
for pair in "x86_64:x86_64" "aarch64:aarch64_generic"; do
	ASSET_ARCH=${pair%%:*}
	APK_ARCH=${pair##*:}
	ROOT="$WORK/host/root-$APK_ARCH"
	stage_root "$ASSET_ARCH" "$ROOT"
	mkdir -p "$OUTROOT/$APK_ARCH"

	if [ "$WORK_IN_CHROOT" != "$WORK" ]; then
		rm -rf "$WORK_IN_CHROOT/root-$APK_ARCH" "$WORK_IN_CHROOT/scripts"
		cp -a "$ROOT" "$WORK_IN_CHROOT/root-$APK_ARCH"
		cp -a "$WORK/scripts" "$WORK_IN_CHROOT/scripts"
		R_ROOT="$VIS/root-$APK_ARCH"
		S_DIR="$VIS/scripts"
		O_DIR="$VIS/out"
		HOST_O_DIR="$WORK_IN_CHROOT/out"
	else
		R_ROOT="$ROOT"
		S_DIR="$WORK/scripts"
		O_DIR="$WORK/out"
		HOST_O_DIR="$WORK/out"
		mkdir -p "$O_DIR"
	fi

	$APK_CMD mkpkg \
		--info "name:${PKG}" --info "version:${APK_VER}" \
		--info "description:运行时环境安装器 - 一键把 Python、Node.js、Go、Rust、Zig、Java、Deno、Bun、LuaJIT、PHP 装到数据盘" \
		--info "arch:${APK_ARCH}" --info "license:MIT" --info "origin:runtime-env" \
		--info "url:https://github.com/${GH_REPO}" \
		--info "maintainer:一叶秋枫 <https://github.com/HWYWL>" \
		--info "depends:libc luci-base luci-compat curl ca-bundle tar xz-utils coreutils-stat" \
		--script "post-install:$S_DIR/post-install" \
		--script "post-upgrade:$S_DIR/post-upgrade" \
		--script "pre-deinstall:$S_DIR/pre-deinstall" \
		--script "post-deinstall:$S_DIR/post-deinstall" \
		--files "$R_ROOT" --output "$O_DIR/${PKG}-${APK_VER}.apk"

	cp "$HOST_O_DIR/${PKG}-${APK_VER}.apk" "$OUTROOT/$APK_ARCH/${PKG}-${APK_VER}.apk"
	chmod 644 "$OUTROOT/$APK_ARCH/${PKG}-${APK_VER}.apk"
done

( cd "$OUTROOT" && find . -name '*.apk' -type f | sort | while read -r f; do
	printf '%s  %s\n' "$(sha256sum "$f" | cut -d' ' -f1)" "${f#./}"
done > SHA256SUMS )

printf '\n构建完成（iStore apk，未签名，适用于 OpenWrt 25.12+ / apk 版 iStore）：\n'
find "$OUTROOT" -name '*.apk' -type f | sort | while read -r f; do
	printf '  %s  %s 字节\n' "$f" "$(wc -c < "$f" | tr -d ' ')"
done
printf '  版本    v%s\n\n' "$APK_VER"
