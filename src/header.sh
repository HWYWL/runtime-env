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

VER=1.0.8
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
# 安装完应用即自动开始下载六个运行时（幂等：已装组件会跳过）
# 想只装界面不做下载时，执行 RTENV_NO_AUTOSTART=1 ./xxx.run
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

RES=$(/usr/libexec/runtime-env/start.sh "$TARGET" "python,nodejs,go,rust,zig,java" 2>/dev/null)

case "$RES" in
	*'"ok":true'*)
		echo "已在后台开始全自动安装（已装好的组件会自动跳过）。"
		echo "  安装位置： $TARGET"
		echo "  未装组件合计约 2.1 GB，视网速需要数分钟"
		echo "  查看进度： LuCI → 服务 → 运行时环境（页面会自动滚动日志）"
		;;
	*)
		echo "自动安装未启动：$RES"
		echo "请打开页面点击「开始安装」。"
		;;
esac
echo ""
exit 0
__PAYLOAD_BELOW__
