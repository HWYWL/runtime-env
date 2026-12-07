#!/bin/sh
# 运行时环境 - 记录界面所选的 JDK LTS 版本
# 用法： setjava.sh <8|11|17|21|25>

. /usr/libexec/runtime-env/common.sh
. /usr/libexec/runtime-env/versions.conf

V="$1"
[ -n "$V" ] || { echo '{"ok":false,"msg":"缺少版本参数"}'; exit 0; }

case " $JAVA_LTS " in
	*" $V "*) ;;
	*) echo "{\"ok\":false,\"msg\":\"不支持的 JDK 版本：$V\"}"; exit 0 ;;
esac

[ -f /etc/config/runtime_env ] || {
	mkdir -p /etc/config
	printf "config runtime_env\n\toption path ''\n\toption comps ''\n" > /etc/config/runtime_env
}
uci -q get runtime_env.@runtime_env[0] >/dev/null 2>&1 || uci -q add runtime_env runtime_env
uci -q set runtime_env.@runtime_env[0].java_ver="$V" || { echo '{"ok":false,"msg":"保存失败"}'; exit 0; }
uci -q commit runtime_env 2>/dev/null || { echo '{"ok":false,"msg":"保存失败"}'; exit 0; }

eval "JVER=\$JAVA_VER_$V"
eval "JVND=\$JAVA_VND_$V"
eval "JSZ=\$JAVA_SIZE_$V"

printf '{"ok":true,"v":"%s","ver":"%s","vnd":"%s","size":%s}\n' "$V" "$JVER" "$JVND" "$JSZ"
