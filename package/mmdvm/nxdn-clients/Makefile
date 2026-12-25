#
# Copyright 2019-2020 Michael BD7MQB <bd7mqb@qq.com>
# This is free software, licensed under the GNU GENERAL PUBLIC LICENSE, Version 2.0
#

include $(TOPDIR)/rules.mk

PKG_NAME:=nxdn-clients
PKG_REV:=0c163b3
PKG_VERSION:=1.3.0
PKG_RELEASE:=2

PKG_SOURCE:=$(PKG_NAME)-$(PKG_VERSION).tar.bz2
PKG_SOURCE_URL:=https://github.com/lazywalker/NXDNClients.git
PKG_MIRROR_HASH:=7827b08f40fbd7b39e193b1f5994aa60c78183eedb5bed66a55a23ce4f668998
PKG_SOURCE_SUBDIR:=$(PKG_NAME)-$(PKG_VERSION)
PKG_SOURCE_VERSION:=$(PKG_REV)
PKG_SOURCE_PROTO:=git
PKG_LICENSE:=GPL-2.0
PKG_MAINTAINER:=Michael BD7MQB <bd7mqb@qq.com>


include $(INCLUDE_DIR)/package.mk

define Package/${PKG_NAME}
	SECTION:=net
	CATEGORY:=MMDVM
	TITLE:=MMDVM NXDNClients
	URL:=$(PKG_SOURCE_URL)
	DEPENDS:=+libpthread +libstdcpp
	USERID:=mmdvm:mmdvm
endef

define Package/${PKG_NAME}/description
Simple clients for NXDN. A gateway, parrot
endef

TARGET_CFLAGS += -std=c++0x -DOPENWRT=1

TARGET_LDFLAGS += \
        -Wl,-rpath-link=$(STAGING_DIR)/usr/lib \

MAKE_FLAGS +=\
        CFLAGS="$(TARGET_CFLAGS) $(TARGET_CPPFLAGS)" \
        LDFLAGS="$(TARGET_LDFLAGS)" \

define Package/${PKG_NAME}/install
	$(INSTALL_DIR) $(1)/usr/sbin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/NXDNGateway/NXDNGateway $(1)/usr/sbin/
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/NXDNParrot/NXDNParrot $(1)/usr/sbin/

	$(INSTALL_DIR) $(1)/etc/init.d
	$(INSTALL_BIN) ./files/etc/init.d/nxdngateway $(1)/etc/init.d/
	$(INSTALL_BIN) ./files/etc/init.d/nxdnparrot $(1)/etc/init.d/

	$(INSTALL_DIR) $(1)/etc/uci-defaults
	$(INSTALL_BIN) ./files/etc/uci-defaults/99_nxdngateway-init $(1)/etc/uci-defaults/

	$(INSTALL_DIR) $(1)/usr/sbin
	$(INSTALL_BIN) ./files/usr/sbin/NXDNHostsUpdate.sh $(1)/usr/sbin/

	$(INSTALL_DIR) $(1)/etc
	$(INSTALL_CONF) ./files/etc/NXDNGateway.ini $(1)/etc/

	$(INSTALL_DIR) $(1)/etc/mmdvm
	$(CP) -r ./files/etc/mmdvm/. $(1)/etc/mmdvm/
	$(FIND) $(1)/etc/mmdvm -type d -exec chmod 0755 {} +
	$(FIND) $(1)/etc/mmdvm -type f -exec chmod 0644 {} +

	# 兜底：源码树来路（Windows / zip）会丢可执行位，这里强制修正
	chmod 0755 $(1)/etc/init.d/nxdngateway $(1)/etc/init.d/nxdnparrot \
		$(1)/etc/uci-defaults/99_nxdngateway-init $(1)/usr/sbin/NXDNHostsUpdate.sh
endef

define Package/${PKG_NAME}/conffiles
/etc/NXDNGateway.ini
endef

define Package/${PKG_NAME}/postinst
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] && exit 0
chmod 0755 /etc/init.d/nxdngateway /etc/init.d/nxdnparrot 2>/dev/null
if [ "$$(uci -q get mmdvm.NXDN.Enable)" = "1" ]; then
	/etc/init.d/nxdnparrot enable 2>/dev/null
	/etc/init.d/nxdngateway enable 2>/dev/null
	/etc/init.d/nxdnparrot restart >/dev/null 2>&1
	/etc/init.d/nxdngateway restart >/dev/null 2>&1
fi
exit 0
endef

$(eval $(call BuildPackage,${PKG_NAME}))
