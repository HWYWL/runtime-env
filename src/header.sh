#!/bin/sh
# 运行环境安装器 - iStore 自解压安装器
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

VER=1.0.20
echo "=============================================="
echo " 运行环境安装器 v$VER  ·  作者 一叶秋枫"
echo " 项目主页： https://github.com/HWYWL/runtime-env"
echo " 目标系统：$(. /etc/openwrt_release 2>/dev/null; echo "$DISTRIB_DESCRIPTION")"
echo " 架构：$(uname -m)    包管理：$PKGMGR"
echo "=============================================="

N=$(awk '/^__PAYLOAD_BELOW__$/{print NR+1; exit}' "$0")
[ -n "$N" ] || { echo "错误：找不到载荷标记，安装包可能损坏"; exit 1; }

echo "正在解包..."
tail -n +"$N" "$0" | tar -xzf - -C / || { echo "错误：解包失败"; exit 1; }

chmod 755 /usr/libexec/runtime-installer/*.sh 2>/dev/null || true
chmod 755 /usr/libexec/istorea/runtime-installer.sh 2>/dev/null || true
chmod 755 /usr/libexec/istoree/runtime-installer.sh 2>/dev/null || true
chown -R root:root /usr/libexec/runtime-installer /usr/libexec/istorea/runtime-installer.sh \
	/usr/libexec/istoree/runtime-installer.sh \
	/usr/share/rpcd/acl.d/luci-app-runtime-installer.json \
	/usr/share/luci/menu.d/luci-app-runtime-installer.json \
	/usr/lib/lua/luci/controller/runtime_installer.lua \
	/www/luci-static/resources/view/runtime-installer \
	/www/luci-static/resources/app-icons/runtime-installer.png 2>/dev/null || true

# 两套 meta 目录都规范化权限（apk 与 opkg 各一份 json，各自系统只读自己那份），
# 并把版本号改成当前安装包版本，iStore 卡片与「已安装」列表才会显示正确版本
for d in /lib/apk /usr/lib/opkg; do
	f="$d/meta/runtime-installer.json"
	[ -f "$f" ] || continue
	sed -i 's/"version": *"[^"]*"/"version": "'"$VER"'"/' "$f" 2>/dev/null || true
	chown root:root "$f" 2>/dev/null
done

# 新装/升级 ACL 后必须让 rpcd 重新加载，否则前端 fs.exec 会被拒绝
/etc/init.d/rpcd reload >/dev/null 2>&1 || /etc/init.d/rpcd restart >/dev/null 2>&1 || true

mkdir -p /etc/config
# 先保证新配置文件存在：uci add 对不存在的配置文件会直接失败（rc=3）
[ -f /etc/config/runtime_installer ] || \
	printf "config runtime_installer\n\toption path ''\n\toption target ''\n\toption comps ''\n\toption mode 'skip'\n" > /etc/config/runtime_installer

# ---------------------------------------------------------------
# 旧版（≤ v1.0.17）叫什么「运行时环境」，包名 runtime-env / uci runtime_env。
# 装上新版后如果不清掉旧的菜单与 meta，「服务」里会同时出现两项：
#  · 旧 uci 配置里的安装路径/组件搬到新配置（只搬一次，搬完删旧配置，避免以后覆盖新值）
#  · 旧菜单、ACL、控制器、meta、脚本目录、图标一并清除
# ---------------------------------------------------------------
OLD_UPGRADED=0
if [ -f /etc/config/runtime_env ]; then
	uci -q get runtime_installer.@runtime_installer[0] >/dev/null 2>&1 || \
		uci -q add runtime_installer runtime_installer >/dev/null 2>&1
	for o in path target comps mode; do
		v=$(uci -q get runtime_env.@runtime_env[0].$o 2>/dev/null) || v=""
		[ -n "$v" ] && uci -q set runtime_installer.@runtime_installer[0].$o="$v"
	done
	uci -q commit runtime_installer >/dev/null 2>&1 || true
	rm -f /etc/config/runtime_env 2>/dev/null || true
	OLD_UPGRADED=1
fi
rm -f /usr/share/luci/menu.d/luci-app-runtime-env.json \
	/usr/share/rpcd/acl.d/luci-app-runtime-env.json \
	/usr/lib/lua/luci/controller/runtime_env.lua \
	/lib/apk/meta/runtime-env.json /usr/lib/opkg/meta/runtime-env.json \
	/etc/profile.d/runtime-env.sh \
	/www/luci-static/resources/app-icons/runtime-env.png 2>/dev/null || true
rm -rf /usr/libexec/runtime-env /www/luci-static/resources/view/runtime-env 2>/dev/null || true
[ "$OLD_UPGRADED" = "1" ] && echo "已从旧版「运行时环境」升级：原安装路径与组件选择已迁移，旧入口已移除。"


# 让 iStore 立即识别为已安装应用（其判定依据就是 meta json 是否存在，
# 而 meta 根目录在 apk 系统是 /lib/apk、opkg 系统是 /usr/lib/opkg）
mkdir -p "$META_DIR/meta"
rm -f /tmp/run/istore-meta 2>/dev/null || true
ln -sf "$META_DIR" /tmp/run/istore-meta 2>/dev/null || true
rm -f /tmp/cache/istore/installed.json 2>/dev/null || true

rm -rf /tmp/luci-indexcache* /tmp/luci-modulecache 2>/dev/null || true

echo ""
echo "安装完成。"
echo "  入口一： LuCI → 服务 → 运行环境安装器"
echo "  入口二： iStore → 已安装 → 运行环境安装器 → 打开"
LUA_LUCI=0
if [ ! -f /www/luci-static/resources/luci.js ]; then
	LUA_LUCI=1
	echo ""
	echo "注意：本固件的 LuCI 是旧版（Lua 界面），本应用只能显示状态，图形化安装/切换版本不可用。"
	echo "      命令行安装： /usr/libexec/runtime-installer/start.sh <安装目录> python,nodejs"
fi
echo ""

# ---------------------------------------------------------------
# 安装完应用后默认【不】自动下载任何运行时：由用户打开页面后逐个点「安装」
#  · 需要旧版的全自动补缺：RTENV_AUTO_INSTALL=1 ./xxx.run（只补缺失的核心六件）
#  · 需要全量覆盖重装：RTENV_FORCE=1 ./xxx.run（隐含 RTENV_AUTO_INSTALL=1）
# ---------------------------------------------------------------
if [ "${RTENV_AUTO_INSTALL:-0}" != "1" ] && [ "${RTENV_FORCE:-0}" != "1" ]; then
	if [ "${LUA_LUCI:-0}" = "1" ]; then
		echo "安装完成（未自动下载运行时）。用上面的 start.sh 命令按需安装。"
	else
		echo "安装完成（未自动下载运行时）。打开页面后，点哪个运行时的「安装」就只下载哪个。"
	fi
	echo ""
	exit 0
fi

DISK=$(/usr/libexec/runtime-installer/detect.sh 2>/dev/null | sed -n 's/.*"current":"\([^"]*\)".*/\1/p')

if [ -z "$DISK" ]; then
	echo "未找到可用安装磁盘（需 ≥4 GB 空闲且可写；无独立数据盘时会用系统分区）。"
	echo "请打开页面手动选择安装位置。"
	echo ""
	exit 0
fi

TARGET="$DISK/dev-env"

uci -q get runtime_installer.@runtime_installer[0] >/dev/null 2>&1 || uci -q add runtime_installer runtime_installer
uci -q set runtime_installer.@runtime_installer[0].path="$DISK"
uci -q set runtime_installer.@runtime_installer[0].target="$TARGET"
uci -q commit runtime_installer 2>/dev/null || true

# 十个运行时的全集（status.sh 的 comps 数组恒为 10 项，用于校验解析结果）
ALL_COMPS="python,nodejs,go,rust,zig,java,deno,bun,luajit,php"
# 升级安装时自动补缺只覆盖这套核心运行时；
# Deno / Bun / LuaJIT / PHP 体积大且按需，升级时不擅自下载，由页面勾选安装
AUTO_COMPS="python,nodejs,go,rust,zig,java"

# 还没装上的组件（status.sh 的 comps 数组里 installed=false 的项）
# status.sh 万一取不到结果，按「全都没装」处理，宁可多下也不漏装
missing_comps() {
	local out names n
	out=$(/usr/libexec/runtime-installer/status.sh 2>/dev/null)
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
if [ -f /etc/config/runtime_installer ]; then
	uci -q set runtime_installer.@runtime_installer[0].mode="$AUTO_MODE" 2>/dev/null || true
	uci -q commit runtime_installer 2>/dev/null || true
fi

if [ "$AUTO_MODE" = "skip" ] && [ -z "$COMPS" ]; then
	echo "核心运行时（Python / Node.js / Go / Rust / Zig / Java）均已安装，本次仅升级程序与界面。"
	echo "  Deno / Bun / LuaJIT / PHP 为按需安装：打开页面勾选后再点「开始安装」。"
	echo "  需要全量覆盖重装（含 Deno / Bun / LuaJIT / PHP）时： RTENV_FORCE=1 ./$(basename "$0")"
	echo ""
	exit 0
fi

RES=$(RTENV_MODE="$AUTO_MODE" /usr/libexec/runtime-installer/start.sh "$TARGET" "$COMPS" 2>/dev/null)

case "$RES" in
	*'"ok":true'*)
		echo "已在后台开始安装。"
		echo "  安装位置： $TARGET"
		if [ "$AUTO_MODE" = "overwrite" ]; then
			echo "  覆盖重装： $COMPS（旧目录先删除再重新下载）"
		else
			echo "  只补装缺失组件： $COMPS（已装的原样保留）"
		fi
		echo "  查看进度： LuCI → 服务 → 运行环境安装器（每行进度条，可随时点「停止安装」）"
		;;
	*)
		echo "自动安装未启动：$RES"
		echo "请打开页面点击「开始安装」。"
		;;
esac
echo ""
exit 0
__PAYLOAD_BELOW__
