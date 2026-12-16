#
# Copyright (C) 2008-2011 OpenWrt.org
#
# This is free software, licensed under the GNU General Public License v2.
# See /LICENSE for more information.
#
# OpenWrt 25.12 (musl + GCC 14 + apk) 适配版：
#   - PKG_VERSION 改为纯数字：apk 要求版本号以数字开头，
#     原来的 "BI4PCS-20240829" 会在打包阶段报
#     "package version is invalid"；
#   - 补全 PKG_SOURCE_VERSION / PKG_MIRROR_HASH，满足 25.12 源码校验；
#   - install 改为显式 INSTALL_BIN / INSTALL_CONF，修复 Windows 来源
#     源码树丢失可执行位导致 init.d 脚本无执行权限的问题；
#   - -std=gnu++11（GCC 14 下 c++0x 仍可用但已弃用）；
#   - postinst 修正权限并启用服务；prerm 停止并禁用服务。
#

include $(TOPDIR)/rules.mk

PKG_NAME:=mmdvm-crossmode
PKG_VERSION:=20240829
PKG_RELEASE:=1

PKG_SOURCE_PROTO:=git
PKG_SOURCE_URL:=https://github.com/juribeparada/MMDVM_CM.git
PKG_SOURCE_VERSION:=f2cc04bbb2039cbcf62a014b4f0fbb77d47fcdde
PKG_SOURCE:=$(PKG_NAME)-$(PKG_VERSION).tar.bz2
PKG_SOURCE_SUBDIR:=$(PKG_NAME)-$(PKG_VERSION)
PKG_MIRROR_HASH:=bdcadf3e2950b268e16f48b446f201d4895387c903de39dc77709742e2b52bda
PKG_LICENSE:=GPL-2.0
PKG_MAINTAINER:=BG5HHP, BI4PCS

include $(INCLUDE_DIR)/package.mk

define Package/mmdvm-crossmode
	SECTION:=net
	CATEGORY:=Network
	TITLE:=MMDVM CrossMode (DMR2YSF / YSF2DMR / YSF2P25)
	URL:=https://github.com/juribeparada/MMDVM_CM/
	DEPENDS:=+libpthread +libstdcpp
endef

define Package/mmdvm-crossmode/description
	MMDVM cross-mode gateways: DMR2YSF, YSF2DMR and YSF2P25.
	Build for OpenWrt 25.12, by BG5HHP.
endef

TARGET_CFLAGS += -std=gnu++11 -DOPENWRT=1

TARGET_LDFLAGS += \
	-Wl,-rpath-link=$(STAGING_DIR)/usr/lib

MAKE_FLAGS += \
	CXX="$(TARGET_CXX)" \
	CC="$(TARGET_CC)" \
	CFLAGS="$(TARGET_CFLAGS) $(TARGET_CPPFLAGS)" \
	LDFLAGS="$(TARGET_LDFLAGS)"

define Package/mmdvm-crossmode/install
	$(INSTALL_DIR) $(1)/usr/sbin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/DMR2YSF/DMR2YSF $(1)/usr/sbin/
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/YSF2DMR/YSF2DMR $(1)/usr/sbin/
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/YSF2P25/YSF2P25 $(1)/usr/sbin/

	$(INSTALL_DIR) $(1)/etc/init.d
	$(INSTALL_BIN) ./files/etc/init.d/dmr2ysf ./files/etc/init.d/ysf2dmr ./files/etc/init.d/ysf2p25 $(1)/etc/init.d/

	$(INSTALL_DIR) $(1)/etc
	$(INSTALL_CONF) ./files/etc/DMR2YSF.ini ./files/etc/YSF2DMR.ini ./files/etc/YSF2P25.ini $(1)/etc/

	$(INSTALL_DIR) $(1)/etc/mmdvm
	$(INSTALL_CONF) ./files/etc/mmdvm/TGList-P25.txt ./files/etc/mmdvm/Y2D_TGList.txt $(1)/etc/mmdvm/
	$(FIND) $(1)/etc/mmdvm -type d -exec chmod 0755 {} +
	$(FIND) $(1)/etc/mmdvm -type f -exec chmod 0644 {} +

	# 兜底：Windows / zip 来源的源码树会丢可执行位
	chmod 0755 $(1)/etc/init.d/dmr2ysf $(1)/etc/init.d/ysf2dmr $(1)/etc/init.d/ysf2p25
endef

define Package/mmdvm-crossmode/conffiles
/etc/DMR2YSF.ini
/etc/YSF2DMR.ini
/etc/YSF2P25.ini
endef

# ========== apk 下 postinst 每一行单独写，不要用反折行 ==========
define Package/mmdvm-crossmode/postinst
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] && exit 0
for s in dmr2ysf ysf2dmr ysf2p25; do
	if [ -x "/etc/init.d/$$s" ]; then
		chmod 0755 "/etc/init.d/$$s"
		/etc/init.d/$$s enable
	fi
done
exit 0
endef

define Package/mmdvm-crossmode/prerm
#!/bin/sh
for s in dmr2ysf ysf2dmr ysf2p25; do
	if [ -x "/etc/init.d/$$s" ]; then
		/etc/init.d/$$s stop
		/etc/init.d/$$s disable
	fi
done
exit 0
endef

$(eval $(call BuildPackage,mmdvm-crossmode))
