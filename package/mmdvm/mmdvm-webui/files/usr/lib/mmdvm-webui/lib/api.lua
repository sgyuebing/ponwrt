#!/usr/bin/lua
--[[
 mmdvm-webui :: standalone CGI backend
 不依赖 LuCI / nixio / ubus-lua，只使用 lua 5.1 标准库 + busybox 工具。
 输出:
   ?action=dashboard           -> application/json
   ?action=log&type=host&pos=N -> text/plain (增量日志)
   ?action=dmrid&call=XX       -> application/json
 Copyright 2019-2020 Michael BD7MQB (original LuCI app), standalone port.
 Licensed under GPL-2.0
--]]

local LOGDIR   = os.getenv("MMDVM_LOG_DIR") or "/var/log/mmdvm/"
local MMDVMINI = os.getenv("MMDVM_INI") or "/etc/MMDVM.ini"
if LOGDIR:sub(-1) ~= "/" then LOGDIR = LOGDIR .. "/" end

------------------------------------------------------------------
-- 基础工具
------------------------------------------------------------------
local function sh(cmd)
	local f = io.popen(cmd)
	if not f then return "" end
	local out = f:read("*a") or ""
	f:close()
	return out
end

local function trim(s)
	if not s then return "" end
	s = s:gsub("^%s+", "")
	s = s:gsub("%s+$", "")
	return s
end

local function file_exists(p)
	local f = io.open(p, "r")
	if f then f:close() return true end
	return false
end

-- 纯文本分隔(按固定分隔串)
local function split(s, sep)
	local out, pos = {}, 1
	if s == nil or s == "" then return {""} end
	while true do
		local a, b = s:find(sep, pos, true)
		if not a then
			out[#out + 1] = s:sub(pos)
			break
		end
		out[#out + 1] = s:sub(pos, a - 1)
		pos = b + 1
	end
	return out
end

local function split_lines(txt)
	local out = {}
	for line in (txt .. "\n"):gmatch("(.-)\n") do
		line = line:gsub("\r$", "")
		if line ~= "" then out[#out + 1] = line end
	end
	return out
end

local function esc(s)
	s = tostring(s or "")
	s = s:gsub('[%c"\\]', function(c)
		if c == '"' then return '\\"'
		elseif c == "\\" then return "\\\\"
		elseif c == "\n" then return "\\n"
		elseif c == "\r" then return "\\r"
		elseif c == "\t" then return "\\t"
		else return string.format("\\u%04x", string.byte(c)) end
	end)
	return s
end

local function J(s)          -- JSON 字符串
	return '"' .. esc(s) .. '"'
end

local function n(v, d)       -- JSON 数字
	v = tonumber(v)
	if v == nil then return tostring(d or 0) end
	return tostring(v)
end

local function b(v)          -- JSON 布尔
	if v then return "true" end
	return "false"
end

------------------------------------------------------------------
-- CGI 参数
------------------------------------------------------------------
local qs = os.getenv("QUERY_STRING") or ""
local query = {}
for _, pair in ipairs(split(qs, "&")) do
	local k, v = pair:match("^([^=]*)=(.*)$")
	if k and k ~= "" then
		query[k] = (v or ""):gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end):gsub("%+", " ")
	end
end

local function header(ctype)
	io.write("Content-Type: " .. ctype .. "\r\n")
	io.write("Cache-Control: no-store, no-cache, must-revalidate\r\n")
	io.write("\r\n")
end

------------------------------------------------------------------
-- INI 读取
------------------------------------------------------------------
local function ini_parse(path)
	local t, sec = {}, nil
	local f = io.open(path, "r")
	if not f then return t end
	for line in f:lines() do
		local s = line:match("^%s*%[([^%]]+)%]%s*$")
		if s then
			sec = s
			t[sec] = t[sec] or {}
		else
			local k, v = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
			if k and sec and t[sec] then t[sec][k] = v end
		end
	end
	f:close()
	return t
end

------------------------------------------------------------------
-- 日志时间
------------------------------------------------------------------
local function datestr(offset)
	if offset then
		return os.date("%Y-%m-%d", os.time() - offset * 86400)
	end
	return os.date("%Y-%m-%d")
end

local function tail_lines(path, pattern)
	if not file_exists(path) then return "" end
	return trim(sh("tail -n 250 " .. path .. " 2>/dev/null | egrep -h '" .. pattern .. "' 2>/dev/null"))
end

-- MMDVMHost 日志: 最近 250 行里取 带 from/end/watchdog/lost 的行
local function get_mmdvm_log()
	local pattern = "from|end|watchdog|lost"
	local txt = tail_lines(LOGDIR .. "MMDVM-" .. datestr() .. ".log", pattern)
	local lines = split_lines(txt)

	if #lines < 20 then
		local old = tail_lines(LOGDIR .. "MMDVM-" .. datestr(1) .. ".log", pattern)
		if old ~= "" then
			txt = txt .. "\n" .. old
			lines = split_lines(txt)
		end
	end

	table.sort(lines, function(a, b) return a > b end)
	return lines
end

local function get_dapnet_log()
	local pattern = "Sending message"
	local txt = tail_lines(LOGDIR .. "DAPNETGateway-" .. datestr() .. ".log", pattern)
	local lines = split_lines(txt)

	if #lines < 20 then
		local old = tail_lines(LOGDIR .. "DAPNETGateway-" .. datestr(1) .. ".log", pattern)
		if old ~= "" then
			txt = txt .. "\n" .. old
			lines = split_lines(txt)
		end
	end

	table.sort(lines, function(a, b) return a > b end)
	return lines
end

------------------------------------------------------------------
-- 日志解析（与 luci.model.mmdvm 保持一致）
------------------------------------------------------------------
local function get_hearlist(loglines)
	local headlist = {}
	local duration, loss, ber

	for i = 1, #loglines do
		local logline = loglines[i]

		repeat
			if string.find(logline, "BS_Dwn_Act", 1, true) or
				string.find(logline, "invalid access", 1, true) or
				string.find(logline, "received RF header for wrong repeater", 1, true) or
				string.find(logline, "Error returned", 1, true) or
				string.find(logline, "unable to decode the network CSBK", 1, true) or
				string.find(logline, "overflow in the DMR slot RF queue", 1, true) or
				string.find(logline, "non repeater RF header received", 1, true) or
				string.find(logline, "Embedded Talker Alias", 1, true) or
				string.find(logline, "DMR Talker Alias", 1, true) or
				string.find(logline, "CSBK Preamble", 1, true) or
				string.find(logline, "Preamble CSBK", 1, true) or
				string.find(logline, "Preamble VSBK", 1, true) or
				string.find(logline, "Downlink Activate received", 1, true) or
				string.find(logline, "Received a NAK", 1, true) or
				string.find(logline, "0000", 1, true)
			then
				break
			end

			local mode = string.sub(logline, 28, (string.find(logline, ",", 1, true) or 0) - 1)

			if string.find(logline, "end of", 1, true)
				or string.find(logline, "watchdog has expired", 1, true)
				or string.find(logline, "ended RF data", 1, true)
				or string.find(logline, "ended network", 1, true)
				or string.find(logline, "RF user has timed out", 1, true)
				or string.find(logline, "transmission lost", 1, true)
				or string.find(logline, "D-Star", 1, true)
				or string.find(logline, "POCSAG", 1, true)
			then
				local linetokens = split(logline, ", ")
				local count_tokens = #linetokens

				if string.find(logline, "RF user has timed out", 1, true) then
					duration = "-1"
					ber = "-1"
				else
					if count_tokens >= 3 then
						local t3 = linetokens[3]
						duration = trim(string.sub(t3, 1, string.find(t3, " ", 1, true) or #t3))
					end
					if count_tokens >= 4 then
						loss = linetokens[4]
					end
				end

				if string.find(loss or "", "BER", 1, true) == 1 then
					ber = trim(string.sub(loss, 6, 8))
					loss = "0"
				else
					loss = trim(string.sub(loss or "", 1, -14))
					if count_tokens >= 5 then
						ber = trim(string.sub(linetokens[5] or "", 6, -2))
					end
				end
			end

			local timestamp = string.sub(logline, 4, 22)
			local callsign, target
			local source = "RF"

			if mode ~= "POCSAG" then
				local p_from = string.find(logline, "from", 1, true)
				local p_to   = string.find(logline, "to", 1, true)
				if p_from and p_to then
					callsign = string.gsub(trim(string.sub(logline, p_from + 5, p_to - 2)), " ", "")
					target = string.sub(logline, p_to + 3)
					target = string.gsub(trim(string.sub(target, 0, (string.find(target, ",", 1, true) or (#target + 1)))), ",", "")
				end
				if string.find(logline, "network", 1, true) then
					source = "Net"
				end
			end

			if mode == "DMR Slot 1" or mode == "DMR Slot 2" then
				if string.find(logline, "ended RF data", 1, true) or string.find(logline, "ended network", 1, true) then
					duration = "SMS"
				end
			elseif mode == "YSF" then
				if target and target:find("at", 1, true) then
					target = trim(string.sub(target, 14))
				end
			elseif mode == "P25" then
				if source == "Net" then
					if target == "TG 10" then callsign = "PARROT" end
					if callsign == "10999" then callsign = "MMDVM" end
				end
			elseif mode == "NXDN" then
				if source == "Net" then
					if target == "TG 10" then callsign = "PARROT" end
				end
			elseif mode == "POCSAG" then
				callsign = "DAPNET"
				source = "Net"
				target = "ALL"
				duration = "0.0"
				loss = "0"
				ber = "0.0"
			end

			if callsign and #trim(callsign) <= 11 then
				headlist[#headlist + 1] = {
					timestamp = timestamp,
					mode = mode,
					callsign = trim(callsign),
					target = target,
					source = source,
					duration = duration,
					loss = tonumber(loss) or 0,
					ber = tonumber(ber) or 0
				}
			end

		until true
	end

	return headlist
end

local function get_lastheard()
	local lh, calls = {}, {}
	local headlist = get_hearlist(get_mmdvm_log())

	for i = 1, #headlist do
		local key = headlist[i].callsign .. "@" .. headlist[i].mode
		if calls[key] == nil then
			calls[key] = true
			lh[#lh + 1] = headlist[i]
		end
	end

	return lh
end

local function get_last_pocsag()
	local logs = {}
	for _, logline in ipairs(get_dapnet_log()) do
		local linetokens = split(logline, ", ")
		if #linetokens < 3 then break end

		local timestamp = logline:sub(4, 22)
		local t1 = split(linetokens[1], " ")
		local timeslot = t1[8]
		local ric = t1[10]
		local msg = split(logline, '"')[2]

		logs[#logs + 1] = {
			timestamp = timestamp,
			timeslot = timeslot,
			target = ric,
			message = msg
		}
		if #logs > 20 then break end
	end
	return logs
end

------------------------------------------------------------------
-- 状态
------------------------------------------------------------------
local function service_state(prog)
	if trim(sh("pidof " .. prog .. " 2>/dev/null")) ~= "" then
		return "running"
	end
	return "stopped"
end

local function hostname()
	local h = trim(sh("cat /proc/sys/kernel/hostname 2>/dev/null"))
	if h == "" then h = "MMDVM" end
	return h
end

local function uptime_str()
	local f = io.open("/proc/uptime", "r")
	if not f then return "" end
	local line = f:read("*l") or ""
	f:close()
	local secs = tonumber(line:match("^(%d+)")) or 0
	local d = math.floor(secs / 86400)
	local h = math.floor((secs % 86400) / 3600)
	local m = math.floor((secs % 3600) / 60)
	if d > 0 then return string.format("%dd %dh %dm", d, h, m) end
	return string.format("%dh %dm", h, m)
end

local function mmdvm_version()
	return trim(sh("egrep -o -m1 'MMDVMHost-[0-9]+' " .. LOGDIR .. "MMDVM-*.log 2>/dev/null | head -n1"))
end

local function pocsag_enabled(ini)
	return (ini["POCSAG"] and ini["POCSAG"]["Enable"] == "1") and file_exists("/etc/init.d/dapnetgateway")
end

------------------------------------------------------------------
-- DMR ID 查询: 优先 ubus(dmrid 服务, 非 LuCI)，回退 DMRIds.dat
------------------------------------------------------------------
local function dmrid_lookup(callsign)
	local res = { callsign = callsign, name = "Unknown", city = "", country = "Somewhere" }
	if not callsign or callsign == "" then return res end
	local c = trim(callsign)

	if trim(sh("pidof dmrid 2>/dev/null")) ~= "" then
		local out = sh("ubus call dmrid get_by_callsign '{\"callsign\":\"" .. c .. "\"}' 2>/dev/null")
		if out and out ~= "" then
			local name = out:match('"name"%s*:%s*"([^"]*)"')
			local country = out:match('"country"%s*:%s*"([^"]*)"')
			local city = out:match('"city"%s*:%s*"([^"]*)"')
			if name and name ~= "" then
				res.name = name
				res.country = country or res.country
				res.city = city or ""
				return res
			end
		end
	end

	local dat = "/etc/mmdvm/DMRIds.dat"
	if file_exists(dat) then
		local out = trim(sh("awk -F'\\t' -v c=" .. c .. " '$1==c||$2==c{print $2\"|\"$3\" \"$4\"|\"$5; exit}' " .. dat .. " 2>/dev/null"))
		if out ~= "" then
			local f = split(out, "|")
			if f[2] and trim(f[2]) ~= "" then res.name = trim(f[2]) end
			if f[3] and trim(f[3]) ~= "" then res.country = trim(f[3]) end
		end
	end
	return res
end

local function s2t(strtime)
	local y, mo, d, h, mi, s = strtime:match("^(%d+)%-(%d+)%-(%d+)%s+(%d+):(%d+):(%d+)")
	if not y then return nil end
	return os.time({ year = tonumber(y), month = tonumber(mo), day = tonumber(d),
		hour = tonumber(h), min = tonumber(mi), sec = tonumber(s) })
end

------------------------------------------------------------------
-- 输出: dashboard
------------------------------------------------------------------
-- 单条“最新呼叫”的 JSON 片段（呼号查 DMR ID 库）
local function latest_obj(lh)
	local call = lh.callsign or ""
	if not tonumber(call) then
		if call:find("/", 1, true) then
			call = call:sub(1, (call:find("/", 1, true)) - 1)
		elseif call:find("-", 1, true) then
			call = call:sub(1, (call:find("-", 1, true)) - 1)
		end
	end
	local u = dmrid_lookup(call)

	local elapsed = nil
	if lh.duration == nil then
		local t0 = s2t(lh.timestamp)
		if t0 then elapsed = os.time() - t0 end
	end

	local slot = nil
	if lh.mode == "DMR Slot 1" then slot = "1"
	elseif lh.mode == "DMR Slot 2" then slot = "2" end

	return '{"call":' .. J(u.callsign or lh.callsign)
		.. ',"name":' .. J(u.name)
		.. ',"city":' .. J(u.city)
		.. ',"country":' .. J(u.country)
		.. ',"mode":' .. J(lh.mode)
		.. ',"slot":' .. J(slot)
		.. ',"target":' .. J(lh.target)
		.. ',"src":' .. J(lh.source)
		.. ',"dur":' .. J(lh.duration)
		.. ',"tx":' .. b(lh.duration == nil)
		.. ',"elapsed":' .. (elapsed and tostring(elapsed) or "null")
		.. ',"loss":' .. n(lh.loss, 0)
		.. ',"ber":' .. n(lh.ber, 0)
		.. '}'
end

local function action_dashboard()
	local ini = ini_parse(MMDVMINI)
	local lastheard = get_lastheard()

	local function je(name)
		return (ini[name] and ini[name]["Enable"] == "1")
	end

	local modes = {
		{ name = "DMR",   on = je("DMR") },
		{ name = "YSF",   on = je("System Fusion") },
		{ name = "P25",   on = je("P25") },
		{ name = "NXDN",  on = je("NXDN") },
		{ name = "DSTAR", on = je("D-Star") },
	}
	if file_exists("/etc/init.d/dapnetgateway") then
		modes[#modes + 1] = { name = "POCSAG", on = je("POCSAG") }
	end

	local buf = {}

	buf[#buf + 1] = '{"status":{"hostname":' .. J(hostname())
	buf[#buf + 1] = ',"uptime":' .. J(uptime_str())
	buf[#buf + 1] = ',"version":' .. J(mmdvm_version())
	buf[#buf + 1] = ',"services":['

	local svcs = {
		{ "MMDVMHost", "MMDVMHost", "/etc/init.d/mmdvmhost" },
		{ "YSFGateway", "YSFGateway", "/etc/init.d/ysfgateway" },
		{ "P25Gateway", "P25Gateway", "/etc/init.d/p25gateway" },
		{ "NXDNGateway", "NXDNGateway", "/etc/init.d/nxdngateway" },
		{ "DAPNETGateway", "DAPNETGateway", "/etc/init.d/dapnetgateway" },
		{ "ircDDBGateway", "ircddbgateway", "/etc/init.d/ircddbgateway" },
	}
	local first = true
	for _, s in ipairs(svcs) do
		if file_exists(s[3]) then
			if not first then buf[#buf + 1] = "," end
			first = false
			buf[#buf + 1] = '{"name":' .. J(s[1]) .. ',"state":' .. J(service_state(s[2])) .. '}'
		end
	end
	buf[#buf + 1] = ']'

	buf[#buf + 1] = ',"modes":['
	for i, m in ipairs(modes) do
		if i > 1 then buf[#buf + 1] = "," end
		buf[#buf + 1] = '{"name":' .. J(m.name) .. ',"on":' .. b(m.on) .. '}'
	end
	buf[#buf + 1] = ']'

	buf[#buf + 1] = ',"pocsag":' .. b(pocsag_enabled(ini))
	buf[#buf + 1] = '}'

	buf[#buf + 1] = ',"lastheard":['
	for i, lh in ipairs(lastheard) do
		if i > 1 then buf[#buf + 1] = "," end
		buf[#buf + 1] = '{"time":' .. J(lh.timestamp)
			.. ',"mode":' .. J(lh.mode)
			.. ',"call":' .. J(lh.callsign)
			.. ',"target":' .. J(lh.target)
			.. ',"src":' .. J(lh.source)
			.. ',"dur":' .. J(lh.duration)
			.. ',"tx":' .. b(lh.duration == nil)
			.. ',"loss":' .. n(lh.loss, 0)
			.. ',"ber":' .. n(lh.ber, 0)
			.. '}'
	end
	buf[#buf + 1] = ']'

	buf[#buf + 1] = ',"latest":'
	local lh = lastheard[1]
	if lh then
		buf[#buf + 1] = latest_obj(lh)
	else
		buf[#buf + 1] = 'null'
	end

	-- DMR 双时隙：各自取最近一次
	local s1, s2
	for i = 1, #lastheard do
		local e = lastheard[i]
		if e.mode == "DMR Slot 1" and not s1 then s1 = e end
		if e.mode == "DMR Slot 2" and not s2 then s2 = e end
		if s1 and s2 then break end
	end
	buf[#buf + 1] = ',"slot1":'
	buf[#buf + 1] = s1 and latest_obj(s1) or 'null'
	buf[#buf + 1] = ',"slot2":'
	buf[#buf + 1] = s2 and latest_obj(s2) or 'null'

	buf[#buf + 1] = ',"pocsag":['
	if pocsag_enabled(ini) then
		for i, ps in ipairs(get_last_pocsag()) do
			if i > 1 then buf[#buf + 1] = "," end
			buf[#buf + 1] = '{"time":' .. J(ps.timestamp)
				.. ',"slot":' .. J(ps.timeslot)
				.. ',"target":' .. J(ps.target)
				.. ',"message":' .. J((ps.message or ""):gsub("\n", ""))
				.. '}'
		end
	end
	buf[#buf + 1] = ']}'

	header("application/json; charset=utf-8")
	io.write(table.concat(buf))
end

------------------------------------------------------------------
-- 输出: 日志增量
------------------------------------------------------------------
local LOGMAP = {
	host   = "MMDVM",
	ysf    = "YSFGateway",
	p25    = "P25Gateway",
	nxdn   = "NXDNGateway",
	dapnet = "DAPNETGateway",
	ircddb = "ircDDBGateway",
}

local function action_log()
	local t = query["type"] or "host"
	local pos = tonumber(query["pos"] or "1") or 1
	if pos < 1 then pos = 1 end

	local name = LOGMAP[t]
	header("text/plain; charset=utf-8")
	if not name then return end

	local path = LOGDIR .. name .. "-" .. datestr() .. ".log"
	if not file_exists(path) then return end

	io.write(sh("tail -n +" .. pos .. " " .. path .. " 2>/dev/null"))
end

------------------------------------------------------------------
-- 输出: dmrid
------------------------------------------------------------------
local function action_dmrid()
	local call = query["call"] or ""
	local u = dmrid_lookup(call)
	header("application/json; charset=utf-8")
	io.write('{"callsign":' .. J(u.callsign) .. ',"name":' .. J(u.name) ..
		',"city":' .. J(u.city) .. ',"country":' .. J(u.country) .. '}')
end

------------------------------------------------------------------
-- dispatch
------------------------------------------------------------------
local action = query["action"] or "dashboard"

if action == "dashboard" then
	action_dashboard()
elseif action == "log" then
	action_log()
elseif action == "dmrid" then
	action_dmrid()
else
	header("application/json; charset=utf-8")
	io.write('{"error":"unknown action"}')
end
