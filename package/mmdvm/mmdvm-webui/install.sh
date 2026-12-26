#!/bin/sh
# mmdvm-webui 一键安装（不依赖 opkg/apk，直接把 files/ 铺到 / 上）
#
#   tar -xzf mmdvm-webui-openwrt-package.tar.gz -C /tmp
#   cd /tmp/mmdvm-webui-openwrt-package/mmdvm-webui && sh install.sh [端口]
#
# 端口默认 8888；重复执行是幂等的，会保留已有 /etc/config/mmdvm-webui。

set -e
HERE=$(cd "$(dirname "$0")" && pwd)
PORT="${1:-8888}"

[ -d "$HERE/files" ] || { echo "找不到 files 目录，请在包根目录执行"; exit 1; }

echo "==> 复制文件到 /"
cp -a "$HERE/files/." /

echo "==> 修正权限"
chmod 0755 /etc/init.d/mmdvm-webui
chmod 0755 /etc/uci-defaults/90_mmdvm-webui
chmod 0755 /usr/lib/mmdvm-webui/www/cgi-bin/api
chmod -R a+rX /usr/lib/mmdvm-webui/www

echo "==> 写入配置（已存在则保留）"
if [ ! -f /etc/config/mmdvm-webui ]; then
	mkdir -p /etc/config
	cat > /etc/config/mmdvm-webui <<EOF
config mmdvm-webui 'main'
	option enabled '1'
	option port '$PORT'
	option listen '0.0.0.0'
EOF
fi

echo "==> 设置开机自启"
/etc/init.d/mmdvm-webui enable

echo "==> 启动"
/etc/init.d/mmdvm-webui restart

sleep 1
/etc/init.d/mmdvm-webui status || true
echo "==> 完成，访问 http://<路由IP>:$PORT/"
