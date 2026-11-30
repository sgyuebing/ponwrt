# Copyright 2019-2020 Michael BD7MQB <bd7mqb@qq.com>
# This is free software, licensed under the GNU GENERAL PUBLIC LICENSE, Version 2.0
#

include $(TOPDIR)/rules.mk

PKG_NAME:=ysf-clients
PKG_REV:=4eadb0a
PKG_VERSION:=1.2.0
PKG_RELEASE:=4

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
endef

define Package/${PKG_NAME}/description
System Fusion network servers, including gateway and parrot.
endef

TARGET_CFLAGS += -std=c++0x -DOPENWRT=1

TARGET_LDFLAGS += \
        -Wl,-rpath-link=$(STAGING_DIR)/usr/lib \

MAKE_FLAGS +=\
        CFLAGS="$(TARGET_CFLAGS) $(TARGET_CPPFLAGS)" \
        LDFLAGS="$(TARGET_LDFLAGS)" \

define Package/${PKG_NAME}/install
	$(INSTALL_DIR) $(1)/usr/sbin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/YSFGateway/YSFGateway $(1)/usr/sbin/
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/YSFParrot/YSFParrot $(1)/usr/sbin/
	$(CP) -a files/* $(1)/
	$(INSTALL_DIR) $(1)/etc/init.d
	# 强制补齐权限
	[ -d $(1)/etc/init.d ] && find $(1)/etc/init.d -type f -exec chmod 755 {} \;
	[ -d $(1)/etc/uci-defaults ] && find $(1)/etc/uci-defaults -type f -exec chmod 755 {} \;
endef

define Package/${PKG_NAME}/conffiles
/etc/YSFGateway.ini
endef

# ========== 修复 apk 下 postinst 换行丢失问题，每一行单独，不要用反折行 ==========
define Package/${PKG_NAME}/postinst
#!/bin/sh
for s in ysfgateway ysfparrot; do
	if [ -x "/etc/init.d/$$s" ]; then
		/etc/init.d/$$s enable
	fi
done
exit 0
endef

define Package/${PKG_NAME}/prerm
#!/bin/sh
for s in ysfgateway ysfparrot; do
	if [ -x "/etc/init.d/$$s" ]; then
		/etc/init.d/$$s stop
		/etc/init.d/$$s disable
	fi
done
exit 0
endef

$(eval $(call BuildPackage,${PKG_NAME}))
