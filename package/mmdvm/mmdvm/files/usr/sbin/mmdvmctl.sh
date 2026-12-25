#!/bin/sh /etc/rc.common
#
# 2019-2020 Michael BD7MQB <bd7mqb@qq.com>
# 25.12 fixes: opkg -> apk（25.12 已换包管理器），状态判断修正
#

SERVICE_WRITE_PID=0
SERVICE_DAEMONIZE=0
EXTRA_COMMANDS="status update"
EXTRA_HELP="	status	Display status of mmdvm services
	update	Upgrade the mmdvm suite to latest version"

SERVICES="mmdvmhost p25gateway p25parrot ysfgateway ysfparrot nxdngateway nxdnparrot ircddbgateway timeserver dmrid"

help() {
	cat <<EOF
Syntax: $initscript [command]

* This is the control script of mmdvm services (mmdvmhost, p25gateway, p25parrot, ysfgateway, ysfparrot, nxdngateway, nxdnparrot, ircddbgateway, timeserver, dmrid, dapnetgateway).
* For pkg update, run 'mmdvmctl update'

Available commands:
	start	Start the mmdvm services
	stop	Stop the mmdvm services
	restart	Restart the mmdvm services
	enable	Enable mmdvm services autostart
	disable	Disable mmdvm services autostart
$EXTRA_HELP
EOF
}

_command() {
	for s in $SERVICES; do
		[ -x "/etc/init.d/$s" ] && "/etc/init.d/$s" "$1"
	done
	[ -x /etc/init.d/dapnetgateway ] && /etc/init.d/dapnetgateway "$1"
}

start() { _command start; }
stop() { _command stop; }
enable() { _command enable; }
disable() { _command disable; }
status() { _command status; }

update() {
	if command -v apk >/dev/null 2>&1; then
		apk update
		apk upgrade mmdvm libmmdvm mmdvm-luci mmdvm-host p25-clients ysf-clients nxdn-clients ircddb-gateway
		apk list --installed 2>/dev/null | grep -q luci-i18n-base-zh-cn && \
			apk upgrade luci-i18n-base-zh-cn mmdvm-luci-i18n-zh-cn
		apk list --installed 2>/dev/null | grep -q dapnet-gateway && \
			apk upgrade dapnet-gateway
	elif command -v opkg >/dev/null 2>&1; then
		# 兼容 24.10 及更早的镜像
		opkg update
		opkg upgrade mmdvm libmmdvm mmdvm-luci mmdvm-host p25-clients ysf-clients nxdn-clients ircddb-gateway
		opkg list-installed | grep -q luci-i18n-base-zh-cn && \
			opkg upgrade luci-i18n-base-zh-cn mmdvm-luci-i18n-zh-cn
		opkg list-installed | grep -q dapnet-gateway && \
			opkg upgrade dapnet-gateway
	else
		echo "no apk/opkg found"
		return 1
	fi
}
