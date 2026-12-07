#!/bin/sh
# 运行时环境增强 - iStore 自解压安装器
# 支持 OpenWrt 24.10+ / 25.x（apk 与 opkg 均可）

set -e

[ "$(id -u)" = "0" ] || { echo "请以 root 运行"; exit 1; }

# OpenWrt 25.x 起改用 apk，24.10 及更早仍是 opkg；
# iStore 判断「已安装」正是读 /etc/apk/arch 来区分两套 meta 目录
if [ -s /etc/apk/arch ]; then
	PKGMGR=apk
	META_DIR=/lib/apk
else
	PKGMGR=opkg
	META_DIR=/usr/lib/opkg
fi

VER=1.0.16
echo "=============================================="
echo " 运行时环境增强 v$VER  ·  作者 一叶秋枫"
echo " 项目主页： https://github.com/HWYWL/runtime-env"
echo " 目标系统：$(. /etc/openwrt_release 2>/dev/null; echo "$DISTRIB_DESCRIPTION")"
echo " 架构：$(uname -m)    包管理：$PKGMGR"
echo "=============================================="

N=$(awk '/^__PAYLOAD_BELOW__$/{print NR+1; exit}' "$0")
[ -n "$N" ] || { echo "错误：找不到载荷标记，安装包可能损坏"; exit 1; }

echo "正在解包..."
tail -n +"$N" "$0" | tar -xzf - -C / || { echo "错误：解包失败"; exit 1; }

chmod 755 /usr/libexec/runtime-env/*.sh 2>/dev/null || true
chmod 755 /usr/libexec/istorea/runtime-env.sh 2>/dev/null || true
chmod 755 /usr/libexec/istoree/runtime-env.sh 2>/dev/null || true
chown -R root:root /usr/libexec/runtime-env /usr/libexec/istorea/runtime-env.sh \
	/usr/libexec/istoree/runtime-env.sh \
	/usr/share/rpcd/acl.d/luci-app-runtime-env.json \
	/usr/share/luci/menu.d/luci-app-runtime-env.json \
	/usr/lib/lua/luci/controller/runtime_env.lua \
	/www/luci-static/resources/view/runtime-env \
	/www/luci-static/resources/app-icons/runtime-env.png 2>/dev/null || true

# 两套 meta 目录都规范化权限（apk 与 opkg 各一份 json，各自系统只读自己那份）
for d in /lib/apk /usr/lib/opkg; do
	[ -f "$d/meta/runtime-env.json" ] && chown root:root "$d/meta/runtime-env.json" 2>/dev/null
done

# 新装/升级 ACL 后必须让 rpcd 重新加载，否则前端 fs.exec 会被拒绝
/etc/init.d/rpcd reload >/dev/null 2>&1 || /etc/init.d/rpcd restart >/dev/null 2>&1 || true

mkdir -p /etc/config
if [ ! -f /etc/config/runtime_env ]; then
	printf "config runtime_env\n\toption path ''\n\toption comps ''\n" > /etc/config/runtime_env
fi

# 让 iStore 立即识别为已安装应用（其判定依据就是 meta json 是否存在，
# 而 meta 根目录在 apk 系统是 /lib/apk、opkg 系统是 /usr/lib/opkg）
mkdir -p "$META_DIR/meta"
rm -f /tmp/run/istore-meta 2>/dev/null || true
ln -sf "$META_DIR" /tmp/run/istore-meta 2>/dev/null || true
rm -f /tmp/cache/istore/installed.json 2>/dev/null || true

rm -rf /tmp/luci-indexcache* /tmp/luci-modulecache 2>/dev/null || true

echo ""
echo "安装完成。"
echo "  入口一： LuCI → 服务 → 运行时环境"
echo "  入口二： iStore → 已安装 → 运行时环境增强 → 打开"
echo ""

# ---------------------------------------------------------------
# 安装完应用即自动开始下载缺失的运行时
#  · 升级安装（覆盖旧版本）默认走 skip：已装组件原样保留，只补缺失的
#  · 只有 RTENV_FORCE=1 ./xxx.run 才会全量覆盖重装
#  · 完全不动运行时：RTENV_NO_AUTOSTART=1 ./xxx.run
# ---------------------------------------------------------------
if [ "${RTENV_NO_AUTOSTART:-0}" = "1" ]; then
	echo "已跳过自动下载（RTENV_NO_AUTOSTART=1）。打开页面点「开始安装」即可。"
	echo ""
	exit 0
fi

DISK=$(/usr/libexec/runtime-env/detect.sh 2>/dev/null | sed -n 's/.*"current":"\([^"]*\)".*/\1/p')

if [ -z "$DISK" ]; then
	echo "未找到可用安装磁盘（需 ≥4 GB 空闲且可写；无独立数据盘时会用系统分区）。"
	echo "请打开页面手动选择安装位置。"
	echo ""
	exit 0
fi

TARGET="$DISK/dev-env"

uci -q get runtime_env.@runtime_env[0] >/dev/null 2>&1 || uci -q add runtime_env runtime_env
uci -q set runtime_env.@runtime_env[0].path="$DISK"
uci -q set runtime_env.@runtime_env[0].target="$TARGET"
uci -q commit runtime_env 2>/dev/null || true

# 十个运行时的全集（status.sh 的 comps 数组恒为 10 项，用于校验解析结果）
ALL_COMPS="python,nodejs,go,rust,zig,java,deno,bun,luajit,php"
# 升级安装时自动补缺只覆盖这套核心运行时；
# Deno / Bun / LuaJIT / PHP 体积大且按需，升级时不擅自下载，由页面勾选安装
AUTO_COMPS="python,nodejs,go,rust,zig,java"

# 还没装上的组件（status.sh 的 comps 数组里 installed=false 的项）
# status.sh 万一取不到结果，按「全都没装」处理，宁可多下也不漏装
missing_comps() {
	local out names n
	out=$(/usr/libexec/runtime-env/status.sh 2>/dev/null)
	[ -n "$out" ] || { echo "$ALL_COMPS"; return; }
	names=$(printf '%s' "$out" | sed 's/},{/}\
{/g' | sed -n 's/.*"name":"\([^"]*\)".*/\1/p')
	n=$(printf '%s\n' "$names" | grep -c .)
	[ "$n" = 10 ] || { echo "$ALL_COMPS"; return; }
	printf '%s' "$out" | sed 's/},{/}\
{/g' | grep '"installed":false' \
		| sed -n 's/.*"name":"\([^"]*\)".*/\1/p' \
		| while read -r c; do
			case ",$AUTO_COMPS," in
				*",$c,"*) printf '%s,' "$c" ;;
			esac
		done | tr -d '\n' | sed 's/,$//'
}

# 升级不改动已装运行时：默认 skip，只有 RTENV_FORCE=1 才全量覆盖
if [ "${RTENV_FORCE:-0}" = "1" ]; then
	AUTO_MODE=overwrite
	COMPS="$ALL_COMPS"
else
	AUTO_MODE=skip
	COMPS=$(missing_comps)
fi

# 页面单选与真实行为保持一致：记下这次实际使用的策略
if [ -f /etc/config/runtime_env ]; then
	uci -q set runtime_env.@runtime_env[0].mode="$AUTO_MODE" 2>/dev/null || true
	uci -q commit runtime_env 2>/dev/null || true
fi

if [ "$AUTO_MODE" = "skip" ] && [ -z "$COMPS" ]; then
	echo "核心运行时（Python / Node.js / Go / Rust / Zig / Java）均已安装，本次仅升级程序与界面。"
	echo "  Deno / Bun / LuaJIT 为按需安装：打开页面勾选后再点「开始安装」。"
	echo "  需要全量覆盖重装（含 Deno / Bun / LuaJIT）时： RTENV_FORCE=1 ./$(basename "$0")"
	echo ""
	exit 0
fi

RES=$(RTENV_MODE="$AUTO_MODE" /usr/libexec/runtime-env/start.sh "$TARGET" "$COMPS" 2>/dev/null)

case "$RES" in
	*'"ok":true'*)
		echo "已在后台开始安装。"
		echo "  安装位置： $TARGET"
		if [ "$AUTO_MODE" = "overwrite" ]; then
			echo "  覆盖重装： $COMPS（旧目录先删除再重新下载）"
		else
			echo "  只补装缺失组件： $COMPS（已装的原样保留）"
		fi
		echo "  查看进度： LuCI → 服务 → 运行时环境（每行进度条，可随时点「停止安装」）"
		;;
	*)
		echo "自动安装未启动：$RES"
		echo "请打开页面点击「开始安装」。"
		;;
esac
echo ""
exit 0
__PAYLOAD_BELOW__
