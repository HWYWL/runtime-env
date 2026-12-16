#!/bin/sh
# 把 src/payload 同步到 iStore 打包目录（PR 给 openwrt-app-actions 用）
#
#  · assets/ 里的 unzip / glibc / luajit 二进制不打进 git，由 PKG_SOURCE 从 release 下载
#  · /etc/config/runtime_installer 不放进 src/payload（.run 解包会覆盖用户配置），
#    单独放在 config/ 下，同步时并入 files/etc/config（iStore 包走 conffiles 语义）
set -e
cd "$(dirname "$0")"

PKG=luci-app-runtime-installer
DEST=istore/$PKG/files

rm -rf "$DEST"
mkdir -p "$DEST"
cp -a src/payload/. "$DEST/"
rm -rf "$DEST/usr/libexec/runtime-installer/assets"
# iStore 元数据、图标与 istorea/istoree 钩子由 app-meta-runtime-installer 提供，
# 主包（luci-app-runtime-installer）不再重复安装，避免两个包文件冲突
rm -rf "$DEST/lib" "$DEST/usr/lib/opkg" "$DEST/usr/libexec/istorea" \
	"$DEST/usr/libexec/istoree" "$DEST/www/luci-static/resources/app-icons"

mkdir -p "$DEST/etc/config"
cp "istore/$PKG/config/runtime_installer" "$DEST/etc/config/runtime_installer"

# 同步后去掉 CRLF，避免 busybox 报 "\r: not found"
for f in $(grep -rlI "$(printf '\r')" "$DEST" 2>/dev/null); do
	sed -i 's/\r$//' "$f"
done

printf 'synced -> %s\n' "$DEST"
du -sh "$DEST"
find "$DEST" -type f | wc -l
