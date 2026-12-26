# mmdvm-webui :: 独立端口的 MMDVM 面板（不依赖 LuCI）
#
# 用法：把本目录整个放进 OpenWrt buildroot 的 package/ 下
#   cp -r mmdvm-webui <buildroot>/package/
#   make menuconfig   ->  Network -> mmdvm-webui
#   make package/mmdvm-webui/compile V=s
#
include $(TOPDIR)/rules.mk

PKG_NAME:=mmdvm-webui
PKG_VERSION:=1.0.0
PKG_RELEASE:=2

PKG_LICENSE:=GPL-2.0
PKG_MAINTAINER:=BI4PCS

include $(INCLUDE_DIR)/package.mk

# 只有静态文件 + Lua 脚本，与架构无关
PKGARCH:=all

define Package/mmdvm-webui
  SECTION:=net
  CATEGORY:=Network
  SUBMENU:=MMDVM
  TITLE:=MMDVM standalone dashboard on its own port (no LuCI)
  URL:=https://github.com/lazywalker/mmdvm-openwrt
  # SNAPSHOT / 25.x 树里 Lua 包名叫 lua；23.05 / 24.10 老树里叫 lua5.1，按你的树改
  DEPENDS:=+uhttpd +lua
endef

define Package/mmdvm-webui/description
  MMDVM 独立 Web 面板：完全绕开 LuCI，自带一个 uhttpd 实例监听独立端口
  （默认 8888），提供仪表盘、通联记录、实时日志、大屏显示四个页面。
  后端是纯 Lua 5.1 脚本（cgi-bin），只依赖 uhttpd 与 lua，不使用 ucode。
endef

define Package/mmdvm-webui/conffiles
/etc/config/mmdvm-webui
endef

define Build/Prepare
	mkdir -p $(PKG_BUILD_DIR)
endef

define Build/Configure
endef

define Build/Compile
endef

define Package/mmdvm-webui/install
	$(INSTALL_DIR) $(1)/usr/lib/mmdvm-webui
	$(CP) ./files/usr/. $(1)/usr/
	$(INSTALL_DIR) $(1)/etc/init.d $(1)/etc/uci-defaults $(1)/etc/config
	$(CP) ./files/etc/. $(1)/etc/
	chmod 0755 $(1)/etc/init.d/mmdvm-webui
	chmod 0755 $(1)/etc/uci-defaults/90_mmdvm-webui
	chmod 0755 $(1)/usr/lib/mmdvm-webui/www/cgi-bin/api
endef

define Package/mmdvm-webui/postinst
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] && exit 0
chmod 0755 /etc/init.d/mmdvm-webui 2>/dev/null
[ -f /etc/uci-defaults/90_mmdvm-webui ] && sh /etc/uci-defaults/90_mmdvm-webui
/etc/init.d/mmdvm-webui enable
/etc/init.d/mmdvm-webui restart >/dev/null 2>&1
exit 0
endef

define Package/mmdvm-webui/prerm
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] && exit 0
/etc/init.d/mmdvm-webui stop >/dev/null 2>&1
/etc/init.d/mmdvm-webui disable >/dev/null 2>&1
exit 0
endef

$(eval $(call BuildPackage,mmdvm-webui))
