#!/bin/sh
# 兼容旧调用： setjava.sh <8|11|17|21|25> 等价于 setver.sh java <版本键>

. /usr/libexec/runtime-env/common.sh

exec /usr/libexec/runtime-env/setver.sh java "$1"
