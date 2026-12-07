#!/bin/sh
# 构建 iStore 自解压安装包（.run）
# 用法： ./build.sh [owner/repo]      也可用环境变量 GH_REPO=owner/repo
set -e
cd "$(dirname "$0")"

VER=$(sed -n 's/^VER=//p' src/header.sh | head -1)
GH_REPO=${1:-${GH_REPO:-}}

if [ -z "$GH_REPO" ]; then
	GH_REPO=$(sed -n 's|.*github\.com/\([A-Za-z0-9_.-]*/[A-Za-z0-9_.-]*\).*|\1|p' \
		src/payload/lib/apk/meta/runtime-installer.json | head -1)
fi
case "$GH_REPO" in
	"")
		echo "错误：仓库地址未设置，请执行 ./build.sh owner/repo 或 export GH_REPO=owner/repo"
		exit 1
		;;
	*/*) ;;
	*)
		echo "错误：仓库地址格式应为 owner/repo，当前为 $GH_REPO"
		exit 1
		;;
esac

BUILD=.build
rm -rf "$BUILD"
mkdir -p "$BUILD/payload" dist
cp -a src/payload/. "$BUILD/payload/"

# 去掉 CRLF：Windows 编辑器保存过的脚本到了 busybox 上会直接报 "\r: not found"
for f in $(grep -rlI "$(printf '\r')" "$BUILD" 2>/dev/null); do
	sed -i 's/\r$//' "$f"
done

# 把占位符换成真实仓库地址（源码里统一用 HWYWL/runtime-env 占位）
grep -rl 'HWYWL/runtime-env' "$BUILD" 2>/dev/null | while read -r f; do
	sed -i "s|HWYWL/runtime-env|$GH_REPO|g" "$f"
done

# 说明：文件权限由安装器统一 chmod，这里不做批量处理
# （Windows 下 find -exec 会因环境变量过大失败）

tar -czf "$BUILD/payload.tgz" --owner=0 --group=0 --numeric-owner --sort=name \
	-C "$BUILD/payload" .

OUT="dist/runtime-installer-$VER.run"
cat src/header.sh "$BUILD/payload.tgz" > "$OUT"
chmod 755 "$OUT"
rm -rf "$BUILD"

SZ=$(wc -c < "$OUT" | tr -d ' ')
SHA=$(sha256sum "$OUT" | cut -d' ' -f1)
printf '%s  runtime-installer-%s.run\n' "$SHA" "$VER" > "$OUT.sha256"

printf '\n构建完成：%s\n' "$OUT"
printf '  版本    v%s\n' "$VER"
printf '  仓库    https://github.com/%s\n' "$GH_REPO"
printf '  体积    %s KB\n' "$((SZ / 1024))"
printf '  SHA256  %s\n' "$SHA"
printf '  校验文件 %s.sha256\n\n' "$OUT"
