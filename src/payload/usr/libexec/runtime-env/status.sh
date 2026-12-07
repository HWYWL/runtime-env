#!/bin/sh
# 输出各运行时安装状态（JSON）

. /usr/libexec/runtime-env/common.sh
. /usr/libexec/runtime-env/versions.conf

TARGET=$(rt_target)
DISK=$(dirname "$TARGET")

FREE=$(rt_free_mb "$DISK" 2>/dev/null)
[ -n "$FREE" ] || FREE=0

MIRROR=$(rt_mirror 2>/dev/null)
MODE=$(rt_mode 2>/dev/null)
[ -n "$MODE" ] || MODE=skip

printf '{"ok":true,"base":"%s","target":"%s","free_mb":%s,"mirror":"%s","mode":"%s","comps":[' \
	"$DISK" "$TARGET" "$FREE" "$MIRROR" "$MODE"

first=1
emit() {
	# emit <name> <标记目录> <期望版本> <显示名> [附加占用目录]
	local name="$1" dir="$2" want="$3" title="$4" extra="$5"
	local installed=false ver="" size="0" n=0
	if [ -d "$dir" ] && [ -f "$dir/.rtenv-version" ]; then
		installed=true
		ver=$(cat "$dir/.rtenv-version" 2>/dev/null)
		n=$(rt_size_num "$dir")
		[ -n "$extra" ] && [ -d "$extra" ] && n=$(( n + $(rt_size_num "$extra") ))
		size=$(rt_human "$n")
	fi
	[ "$first" = 1 ] || printf ','
	printf '{"name":"%s","title":"%s","installed":%s,"version":"%s","latest":"%s","size":"%s","dir":"%s"}' \
		"$name" "$title" "$installed" "$ver" "$want" "$size" "$dir"
	first=0
}

emit python "$TARGET/python"  "$PY_VER"     "Python"
emit nodejs "$TARGET/nodejs"  "$NODE_VER"   "Node.js"
emit go     "$TARGET/go"      "$GO_VER"     "Go"
emit rust   "$TARGET/cargo"   "stable"      "Rust"  "$TARGET/rustup"
emit zig    "$TARGET/zig"     "$ZIG_VER"    "Zig"
emit java   "$TARGET/java"    "$JAVA_VER"   "Java"

printf ']}\n'
