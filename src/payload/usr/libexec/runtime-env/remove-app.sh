#!/bin/sh
# 运行时环境 - 卸载应用本身
# 用法：
#   remove-app.sh          只移除应用界面与商店条目，已装运行时保持可用
#   remove-app.sh purge    连同已装运行时一起彻底清除

. /usr/libexec/runtime-env/common.sh

TARGET=$(rt_target)

if [ "$1" = "purge" ]; then
	for c in python nodejs go rust zig java; do
		/usr/libexec/runtime-env/uninstall.sh "$c" >/dev/null 2>&1
	done
	rm -rf "$TARGET"

	# 兜底清理可能残留的命令软链
	rm -f /usr/bin/python3 /usr/bin/python /usr/bin/pip3 /usr/bin/pip \
	      /usr/bin/node /usr/bin/npm /usr/bin/npx \
	      /usr/bin/go /usr/bin/gofmt \
	      /usr/bin/rustc /usr/bin/cargo /usr/bin/rustup /usr/bin/rustfmt \
	      /usr/bin/cargo-clippy /usr/bin/clippy-driver /usr/bin/rust-lld \
	      /usr/bin/zig \
	      /usr/bin/java /usr/bin/javac /usr/bin/jar /usr/bin/jshell \
	      /usr/bin/keytool /usr/bin/javadoc /usr/bin/jlink 2>/dev/null
	rm -f /etc/profile.d/runtime-env.sh
	[ "$(readlink /usr/bin/cc 2>/dev/null)" = "/usr/libexec/runtime-env/cc" ] && rm -f /usr/bin/cc
	rm -f /etc/config/runtime_env
fi

# 以下只删除应用自身的文件（运行时不 purge 时保持原样）
rm -rf /usr/libexec/runtime-env
rm -f /usr/libexec/istorea/runtime-env.sh
rm -f /usr/libexec/istoree/runtime-env.sh
rm -f /usr/lib/lua/luci/controller/runtime_env.lua
rm -f /usr/share/luci/menu.d/luci-app-runtime-env.json
rm -rf /www/luci-static/resources/view/runtime-env
rm -f /www/luci-static/resources/app-icons/runtime-env.png
# meta json：apk 系统在 /lib/apk/meta，opkg 系统在 /usr/lib/opkg/meta
rm -f /lib/apk/meta/runtime-env.json /usr/lib/opkg/meta/runtime-env.json
rm -f /usr/share/rpcd/acl.d/luci-app-runtime-env.json
/etc/init.d/rpcd reload >/dev/null 2>&1 || true
rm -f /tmp/cache/istore/installed.json
rm -rf /tmp/luci-indexcache* /tmp/luci-modulecache 2>/dev/null || true
rm -rf /tmp/runtime-env /tmp/runtime-env-dl /tmp/runtime-env-detect
