#!/bin/sh
# geo 数据播种：daed.init 与 daed-geo-update 共用的一份实现。
#
# 两个脚本都要在首次运行时，把 v2ray-geoip / v2ray-geosite 拥有的
# /usr/share/v2ray/*.dat 复制一份到本包自有的 /etc/daed/geo 作为基线
# （审查 N02：不要写别的包拥有的文件）。规则只有一份，避免两处漂移。
#
# 调用方约定：
#   daed_seed_geo [目标目录] [来源目录]
#   DAED_SEED_LOG=1 时，每复制一个文件调一次调用方的 log()（daed-geo-update 用）。
# 返回：目标目录建不出来时返回 1，其余情况返回 0（缺文件不算错，交给调用方判断）。

DAED_GEO_FILES="${DAED_GEO_FILES:-geoip.dat geosite.dat}"

daed_seed_geo() {
	local dir src f

	dir="${1:-/etc/daed/geo}"
	src="${2:-/usr/share/v2ray}"

	mkdir -p "$dir" 2>/dev/null || return 1

	for f in $DAED_GEO_FILES; do
		[ -s "$dir/$f" ] && continue
		[ -s "$src/$f" ] || continue
		cp -f "$src/$f" "$dir/$f" 2>/dev/null || continue
		[ "${DAED_SEED_LOG:-0}" = "1" ] && log "$f: 已从 $src 播种"
	done

	return 0
}
