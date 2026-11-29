local m, s ,o

m = Map("daed")
m.title = translate("DAED")
m.description = translate("DAE is a Linux high-performance transparent proxy solution based on eBPF, And DAED is a modern dashboard for dae.")

m:section(SimpleSection).template = "daed/daed_status"

s = m:section(TypedSection, "daed", translate("Global Settings"))
s.addremove = false
s.anonymous = true

o = s:option(Flag,"enabled",translate("Enable"))
o.default = 0
o.rmempty = false

o = s:option(Value, "log_maxbackups", translate("Logfile retention count"))
o.default = 1
o.datatype = "uinteger"
o.rmempty = false

o = s:option(Value, "log_maxsize", translate("Logfile Max Size (MB)"))
o.default = 5
o.datatype = "range(1,100)"
o.rmempty = false

o = s:option(Flag, "delay_start", translate("Wait for WAN before start"),
	translate("Delay the boot-time start until the WAN interface is up. PPPoE usually needs about 20 seconds."))
o.default = 1
o.rmempty = false

o = s:option(Value, "wan_timeout", translate("WAN wait timeout (seconds)"))
o.default = 60
o.datatype = "range(0,600)"
o.rmempty = false
o:depends("delay_start", "1")

o = s:option(Value, "listen_addr",translate("Set the DAED listen address"))
o.default = '0.0.0.0:2023'
o.datatype = "hostport"
o.rmempty = false

o = s:option(Flag, "hijack_resolv", translate("Hijack /tmp/resolv.conf"),
	translate("Replace the system resolver with the WAN DNS servers while daed is running. Usually unnecessary."))
o.default = 0
o.rmempty = false

o = s:option(Flag, "geo_update", translate("Update geo data periodically"),
	translate("Refresh geoip.dat / geosite.dat on a schedule. daed only reads them at startup."))
o.default = 0
o.rmempty = false

o = s:option(Value, "geo_update_cron", translate("Geo update schedule (cron)"))
o.default = "0 3 * * 1"
o.placeholder = "0 3 * * 1"
o.rmempty = false
o:depends("geo_update", "1")

m.apply_on_parse = true

-- 只有会影响 daed 启动参数的选项变化时才重启进程。日志参数（backups/maxsize）
-- 是 procd 命令行参数，改了必须重启；geo 更新周期/开关只重启 daed-geo-update，
-- 不打断 daed 的连接（审查 N05）。
local restart_keys = {
	"enabled", "listen_addr", "log_maxbackups", "log_maxsize",
	"delay_start", "wan_timeout", "hijack_resolv",
}
local restart_before = {}

-- 快照必须在 Node.parse 之前取：CBI 在 parse 阶段就把表单值写进同一个 uci
-- cursor，等到 on_before_commit 再读已经是新值，比较永远相等、daed 永不重启
-- （审查 N05 修复的回归）。on_parse 里读到的才是旧值。
m.on_parse = function(self)
	for _, k in ipairs(restart_keys) do
		restart_before[k] = tostring(self.uci:get("daed", "config", k) or "")
	end
end

m.on_after_apply = function(self)
	local changed = false
	for _, k in ipairs(restart_keys) do
		-- apply 之后 cursor 里就是提交后的新值，直接和旧值比
		local new = self.uci:get("daed", "config", k) or ""
		if tostring(new) ~= (restart_before[k] or "") then
			changed = true
			break
		end
	end

	if changed then
		if luci.sys.call("/etc/init.d/daed enabled") == 0 then
			luci.sys.exec("/etc/init.d/daed restart")
		else
			luci.sys.exec("/etc/init.d/daed stop")
		end
	end

	-- geo 周期/开关改了要立刻反映到 crontab（这个服务重启很便宜）
	luci.sys.exec("/etc/init.d/daed-geo-update restart")
end

return m
