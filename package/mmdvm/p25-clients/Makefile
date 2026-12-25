#
# Copyright 2019-2020 Michael BD7MQB <bd7mqb@qq.com>
# This is free software, licensed under the GNU GENERAL PUBLIC LICENSE, Version 2.0
#

include $(TOPDIR)/rules.mk

PKG_NAME:=p25-clients
PKG_REV:=c869f53
PKG_VERSION:=1.3.0
PKG_RELEASE:=3

PKG_SOURCE:=$(PKG_NAME)-$(PKG_VERSION).tar.bz2
PKG_SOURCE_URL:=https://github.com/lazywalker/P25Clients.git
PKG_MIRROR_HASH:=75fc394c3323dedf5ac572a2051e94c05b4db8360f9c93700d5e9795d58b2e94
PKG_SOURCE_SUBDIR:=$(PKG_NAME)-$(PKG_VERSION)
PKG_SOURCE_VERSION:=$(PKG_REV)
PKG_SOURCE_PROTO:=git
PKG_LICENSE:=GPL-2.0
PKG_MAINTAINER:=Michael BD7MQB <bd7mqb@qq.com>


include $(INCLUDE_DIR)/package.mk

define Package/${PKG_NAME}
	SECTION:=net
	CATEGORY:=MMDVM
	TITLE:=MMDVM P25Clients
	URL:=$(PKG_SOURCE_URL)
	DEPENDS:=+libpthread +libstdcpp
endef

define Package/${PKG_NAME}/description
Simple clients for P25. A gateway, parrot
endef

TARGET_CFLAGS += -std=c++0x -DOPENWRT=1

TARGET_LDFLAGS += \
        -Wl,-rpath-link=$(STAGING_DIR)/usr/lib \

MAKE_FLAGS +=\
        CFLAGS="$(TARGET_CFLAGS) $(TARGET_CPPFLAGS)" \
        LDFLAGS="$(TARGET_LDFLAGS)" \

define Package/${PKG_NAME}/install
	$(INSTALL_DIR) $(1)/usr/sbin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/P25Gateway/P25Gateway $(1)/usr/sbin/
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/P25Parrot/P25Parrot $(1)/usr/sbin/

	$(INSTALL_DIR) $(1)/etc/init.d
	$(INSTALL_BIN) ./files/etc/init.d/p25gateway $(1)/etc/init.d/
	$(INSTALL_BIN) ./files/etc/init.d/p25parrot $(1)/etc/init.d/

	$(INSTALL_DIR) $(1)/etc/uci-defaults
	$(INSTALL_BIN) ./files/etc/uci-defaults/99_p25gateway-init $(1)/etc/uci-defaults/

	$(INSTALL_DIR) $(1)/usr/sbin
	$(INSTALL_BIN) ./files/usr/sbin/P25HostsUpdate.sh $(1)/usr/sbin/

	$(INSTALL_DIR) $(1)/etc
	$(INSTALL_CONF) ./files/etc/P25Gateway.ini $(1)/etc/

	$(INSTALL_DIR) $(1)/etc/mmdvm
	$(CP) -r ./files/etc/mmdvm/. $(1)/etc/mmdvm/
	$(FIND) $(1)/etc/mmdvm -type d -exec chmod 0755 {} +
	$(FIND) $(1)/etc/mmdvm -type f -exec chmod 0644 {} +

	# 兜底：源码树来路（Windows / zip）会丢可执行位，这里强制修正
	chmod 0755 $(1)/etc/init.d/p25gateway $(1)/etc/init.d/p25parrot \
		$(1)/etc/uci-defaults/99_p25gateway-init $(1)/usr/sbin/P25HostsUpdate.sh
endef

define Package/${PKG_NAME}/conffiles
/etc/P25Gateway.ini
endef

define Package/${PKG_NAME}/postinst
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] && exit 0
chmod 0755 /etc/init.d/p25gateway /etc/init.d/p25parrot 2>/dev/null
if [ "$$(uci -q get mmdvm.P25.Enable)" = "1" ]; then
	/etc/init.d/p25parrot enable 2>/dev/null
	/etc/init.d/p25gateway enable 2>/dev/null
	/etc/init.d/p25parrot restart >/dev/null 2>&1
	/etc/init.d/p25gateway restart >/dev/null 2>&1
fi
exit 0
endef

$(eval $(call BuildPackage,${PKG_NAME}))
