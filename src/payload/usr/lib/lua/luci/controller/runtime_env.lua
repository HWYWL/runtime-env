-- 运行时环境增强 - 菜单与页面注册
module("luci.controller.runtime_env", package.seeall)

function index()
	local page = entry({"admin", "services", "runtime-env"}, view("runtime-env/main"), _("运行时环境"), 88)
	page.dependent = false
	page.leaf = true
end
