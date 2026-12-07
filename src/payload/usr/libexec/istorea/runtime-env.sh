#!/bin/sh
# iStore 自动配置钩子（安装时若带 path 参数会被调用）
# 传入环境： ISTORE_CONF_DIR=<选盘>/Configs

[ -z "$ISTORE_CONF_DIR" ] && exit 1

BASE=$(dirname "$ISTORE_CONF_DIR")
TARGET="$BASE/dev-env"

mkdir -p "$BASE/Configs" 2>/dev/null

if [ ! -f /etc/config/runtime_env ]; then
	printf "config runtime_env\n\toption path ''\n\toption target ''\n\toption comps ''\n" > /etc/config/runtime_env
fi
uci -q set runtime_env.@runtime_env[0].path="$BASE" 2>/dev/null
uci -q set runtime_env.@runtime_env[0].target="$TARGET" 2>/dev/null
uci -q commit runtime_env 2>/dev/null

# 后台全自动安装六个运行时（不阻塞 iStore 流程）
if [ -x /usr/libexec/runtime-env/start.sh ]; then
	/usr/libexec/runtime-env/start.sh "$TARGET" "python,nodejs,go,rust,zig,java" >/dev/null 2>&1
fi

exit 0
