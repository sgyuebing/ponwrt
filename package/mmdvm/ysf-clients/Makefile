# Copyright 2019-2020 Michael BD7MQB <bd7mqb@qq.com>
# This is free software, licensed under the GNU GENERAL PUBLIC LICENSE, Version 2.0
#

include $(TOPDIR)/rules.mk

PKG_NAME:=ysf-clients
PKG_REV:=4eadb0a
PKG_VERSION:=1.2.0
PKG_RELEASE:=6

PKG_SOURCE:=$(PKG_NAME)-$(PKG_VERSION).tar.bz2
PKG_SOURCE_URL:=https://github.com/g4klx/YSFClients.git
PKG_MIRROR_HASH:=f0a7d69433b656477050b29debfb8b8a97a4fde4f069c3b37fa8bac7f0c919df
PKG_SOURCE_SUBDIR:=$(PKG_NAME)-$(PKG_VERSION)
PKG_SOURCE_VERSION:=$(PKG_REV)
PKG_SOURCE_PROTO:=git
PKG_LICENSE:=GPL-2.0
PKG_MAINTAINER:=Michael BD7MQB <bd7mqb@qq.com>

include $(INCLUDE_DIR)/package.mk

define Package/${PKG_NAME}
	SECTION:=net
	CATEGORY:=MMDVM
	TITLE:=MMDVM YSFClients
	URL:=$(PKG_SOURCE_URL)
	DEPENDS:=+libpthread +libstdcpp
	USERID:=mmdvm:mmdvm
endef

define Package/${PKG_NAME}/description
System Fusion network servers, including gateway, parrot and reflector.
endef

TARGET_CFLAGS += -std=c++0x -DOPENWRT=1

TARGET_LDFLAGS += \
        -Wl,-rpath-link=$(STAGING_DIR)/usr/lib \

MAKE_FLAGS +=\
        CFLAGS="$(TARGET_CFLAGS) $(TARGET_CPPFLAGS)" \
        LDFLAGS="$(TARGET_LDFLAGS)" \

# YSFReflector/Log.cpp 上游用 gmtime，日志文件名会按 UTC 切日期（东八区 00:00-08:00 错到前一天）
define Build/Prepare
	$(call Build/Prepare/Default)
	$(SED) 's/::gmtime(/::localtime(/g' $(PKG_BUILD_DIR)/YSFReflector/Log.cpp
endef

define Package/${PKG_NAME}/install
	$(INSTALL_DIR) $(1)/usr/sbin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/YSFGateway/YSFGateway $(1)/usr/sbin/
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/YSFParrot/YSFParrot $(1)/usr/sbin/
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/YSFReflector/YSFReflector $(1)/usr/sbin/

	$(INSTALL_DIR) $(1)/etc/init.d
	$(INSTALL_BIN) ./files/etc/init.d/ysfgateway ./files/etc/init.d/ysfparrot ./files/etc/init.d/ysfreflector $(1)/etc/init.d/

	$(INSTALL_DIR) $(1)/etc/uci-defaults
	$(INSTALL_BIN) ./files/etc/uci-defaults/99_ysfgateway-init ./files/etc/uci-defaults/99_ysfreflector-init $(1)/etc/uci-defaults/

	$(INSTALL_DIR) $(1)/etc
	$(INSTALL_CONF) ./files/etc/YSFGateway.ini ./files/etc/YSFReflector.ini $(1)/etc/

	$(INSTALL_DIR) $(1)/usr/sbin
	$(INSTALL_BIN) ./files/usr/sbin/FCSRoomsUpdate.sh ./files/usr/sbin/YSFHostsUpdate.sh $(1)/usr/sbin/

	$(INSTALL_DIR) $(1)/etc/mmdvm
	$(CP) -r ./files/etc/mmdvm/. $(1)/etc/mmdvm/
	$(FIND) $(1)/etc/mmdvm -type d -exec chmod 0755 {} +
	$(FIND) $(1)/etc/mmdvm -type f -exec chmod 0644 {} +

	# 兜底：源码树来路（Windows / zip）会丢可执行位
	chmod 0755 $(1)/etc/init.d/ysfgateway $(1)/etc/init.d/ysfparrot $(1)/etc/init.d/ysfreflector
	chmod 0755 $(1)/etc/uci-defaults/99_ysfgateway-init $(1)/etc/uci-defaults/99_ysfreflector-init
	chmod 0755 $(1)/usr/sbin/FCSRoomsUpdate.sh $(1)/usr/sbin/YSFHostsUpdate.sh
endef

define Package/${PKG_NAME}/conffiles
/etc/YSFGateway.ini
/etc/YSFReflector.ini
endef

# ========== apk 下 postinst 每一行单独写，不要用反折行 ==========
define Package/${PKG_NAME}/postinst
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] && exit 0
for s in ysfgateway ysfparrot ysfreflector; do
	if [ -x "/etc/init.d/$$s" ]; then
		chmod 0755 "/etc/init.d/$$s"
		/etc/init.d/$$s enable
	fi
done
if [ "$$(uci -q get mmdvm.YSFReflector.Enable)" = "1" ]; then
	[ -x /etc/init.d/ysfreflector ] && /etc/init.d/ysfreflector restart >/dev/null 2>&1
fi
exit 0
endef

define Package/${PKG_NAME}/prerm
#!/bin/sh
for s in ysfgateway ysfparrot ysfreflector; do
	if [ -x "/etc/init.d/$$s" ]; then
		/etc/init.d/$$s stop
		/etc/init.d/$$s disable
	fi
done
exit 0
endef

$(eval $(call BuildPackage,${PKG_NAME}))
