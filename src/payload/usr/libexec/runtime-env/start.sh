#!/bin/sh
# 运行时环境 - 后台启动安装任务
# 用法： start.sh <基准目录> <组件,逗号分隔>

. /usr/libexec/runtime-env/common.sh

TARGET="$1"
COMPS="$2"

[ -n "$TARGET" ] || die "缺少安装目录"
[ -n "$COMPS" ] || die "未选择运行时"

if rt_is_running; then
	echo '{"ok":false,"msg":"已有安装任务正在运行"}'
	exit 0
fi

mkdir -p "$RTENV_LOGDIR"
: > "$RTENV_LOG"
rm -f "$RTENV_PID"

cat > "$RTENV_LOGDIR/run.sh" << EOF
#!/bin/sh
/usr/libexec/runtime-env/install.sh '$TARGET' '$COMPS' >>'$RTENV_LOG' 2>&1
echo "__RTENV_DONE__ rc=\$?" >>'$RTENV_LOG'
EOF
chmod 755 "$RTENV_LOGDIR/run.sh"

start-stop-daemon -S -b -m -p "$RTENV_PID" -x "$RTENV_LOGDIR/run.sh" || {
	echo '{"ok":false,"msg":"任务启动失败"}'
	exit 0
}

sleep 1
echo '{"ok":true,"msg":"安装任务已启动"}'
