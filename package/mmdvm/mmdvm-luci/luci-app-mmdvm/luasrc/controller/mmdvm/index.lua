-- Copyright 2019-2020 Michael BD7MQB <bd7mqb@qq.com>
-- This is free software, licensed under the GNU GENERAL PUBLIC LICENSE, Version 2.0

module("luci.controller.mmdvm.index", package.seeall)

-- 只保留登录页 + 电台（admin/mmdvm）页面：
-- 根路径直接指向 admin 下的 MMDVM 页面，未登录时由 LuCI 先弹登录页。
function index()
	local root = node()
	if not root.target then
		if nixio.fs.access("/etc/MMDVM.ini") then
			root.target = alias("admin", "mmdvm")
		else
			root.target = alias("admin")
		end
		root.index = true
	end
end
