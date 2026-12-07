#!/bin/sh
# 运行时环境 - 返回安装进度（JSON）

. /usr/libexec/runtime-env/common.sh

RUNNING=false
rt_is_running && RUNNING=true

DONE=false
grep -q '__RTENV_DONE__' "$RTENV_LOG" 2>/dev/null && DONE=true

SIZE=$(stat -c %s "$RTENV_LOG" 2>/dev/null)
[ -n "$SIZE" ] || SIZE=0

TEXT=''
if [ -f "$RTENV_LOG" ]; then
	# 逐行转义为合法的 JSON 字符串（换行必须写成 \n 两个字符）
	TEXT=$(tail -n 120 "$RTENV_LOG" 2>/dev/null | awk '
	{
		gsub(/\\/, "\\\\");
		gsub(/"/, "\\\"");
		gsub(/\t/, "\\t");
		gsub(/\r/, "");
		printf "%s\\n", $0;
	}')
fi

printf '{"running":%s,"done":%s,"size":%s,"text":"%s"}\n' "$RUNNING" "$DONE" "$SIZE" "$TEXT"
