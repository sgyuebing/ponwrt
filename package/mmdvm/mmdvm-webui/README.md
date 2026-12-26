# mmdvm-webui —— OpenWrt 软件包（可编译）

MMDVM 独立 Web 面板，**不依赖 LuCI**，自带 uhttpd 实例监听独立端口（默认 8888）。
后端为纯 Lua 5.1 CGI 脚本，不使用 ucode / LuCI 的 template、dispatcher。

## 目录结构

```
mmdvm-webui/
├── Makefile                       # OpenWrt 包定义（PKGARCH:=all）
└── files/
    ├── etc/
    │   ├── config/mmdvm-webui     # uci: enabled / port / listen
    │   ├── init.d/mmdvm-webui     # procd 服务，起一个独立 uhttpd
    │   └── uci-defaults/90_mmdvm-webui
    └── usr/lib/mmdvm-webui/
        ├── lib/api.lua            # 日志解析 + JSON 输出（纯 Lua 5.1）
        └── www/                   # 站点根目录（uhttpd -h）
            ├── index.html         # 仪表盘 / 通联记录 / 实时日志
            ├── livecall.html      # 大屏显示（DMR 自动双时隙）
            ├── app.js
            ├── cgi-bin/api        # CGI 入口，必须在站点根目录下
            └── css/{cascade,mmdvm,mobile,portal}.css, fonts/, icons/
```

## 编译方法

放进 buildroot（或 SDK）：

```sh
cp -r mmdvm-webui <buildroot>/package/
cd <buildroot>
make menuconfig                      # Network -> mmdvm-webui（按 M 编成模块）
make package/mmdvm-webui/compile V=s
```

产物：`bin/packages/<arch>/base/mmdvm-webui_1.0.0-2_all.ipk`
（`PKGARCH:=all`，与目标架构无关，换架构也能直接装。）

装到路由：

```sh
opkg install mmdvm-webui_1.0.0-2_all.ipk
# 或
scp mmdvm-webui_1.0.0-2_all.ipk root@192.168.2.1:/tmp/
ssh root@192.168.2.1 'opkg install /tmp/mmdvm-webui_1.0.0-2_all.ipk'
```

装完自动 enable + 启动，访问 `http://<路由器IP>:8888/`。

## 不编译，直接装（拷文件方式）

```sh
tar -xzf mmdvm-webui-openwrt-package.tar.gz -C /tmp
cd /tmp/mmdvm-webui-openwrt-package/mmdvm-webui
sh install.sh 8888
```

`install.sh` 会做 cp + 修正权限 + `enable` + `restart`，**enable 这一步是开机自启的关键**。

## 开机自启说明（重要）

OpenWrt 开机只跑 `/etc/rc.d/S??xxx` 这些软链，`/etc/init.d/xxx` 光有文件不会自启：

```sh
/etc/init.d/mmdvm-webui enable     # 生成 /etc/rc.d/S96mmdvm-webui
ls -l /etc/rc.d/ | grep mmdvm-webui
```

从 Windows 直接拷 `files/` 到路由会丢执行位，导致脚本跑不起来；本包的
init 脚本已内置自愈：只要 `start` 过一次，就会自动补上 `S96`/`K10` 软链，
之后开机就会自启。诊断三连：

```sh
ls -l /etc/rc.d/ | grep mmdvm-webui     # 有没有 S96
logread | grep mmdvm-webui              # 开机时启动成功/失败原因
netstat -ltn | grep 8888                # 端口在不在听
```


## 依赖说明

| 依赖 | 说明 |
|---|---|
| `uhttpd` | 面板自带的 Web 服务器（独立实例，不动系统 80 端口的那个） |
| `lua` | 后端解释器。SNAPSHOT / 25.x 树里包名就是 `lua`；23.05 / 24.10 等老树里叫 `lua5.1`，把 Makefile 里 `DEPENDS:=+uhttpd +lua` 改成 `+lua5.1` 即可 |

CGI 包装器会依次探测 `lua / lua5.1 / lua5.3 / lua5.4 / luajit`，所以上面任一实现存在即可运行。

> 产物格式由你的 buildroot 决定：opkg 树编出 `.ipk`，apk 树（SNAPSHOT / 25.x，本机就是 apk-tools 3）编出 `.apk`，Makefile 不用改。

## 配置

```sh
uci set mmdvm-webui.main.port=8081
uci set mmdvm-webui.main.listen=0.0.0.0
uci set mmdvm-webui.main.enabled=1
uci commit mmdvm-webui
/etc/init.d/mmdvm-webui restart
```

`/etc/config/mmdvm-webui` 已登记为 conffiles，升级不会覆盖你的端口设置。

## HTTP 接口

| 接口 | 返回 |
|---|---|
| `/cgi-bin/api?action=dashboard` | JSON：hostname / uptime / 版本 / 服务状态 / 模式开关 / lastheard / latest / **slot1 / slot2**（DMR 双时隙）/ pocsag |
| `/cgi-bin/api?action=log&type=host&pos=1` | 纯文本：日志增量。type = host / ysf / p25 / nxdn / dapnet / ircddb |
| `/cgi-bin/api?action=dmrid&call=BI4PCS` | JSON：呼号对应姓名/国家（先 ubus 查 dmrid，失败回退 `/etc/mmdvm/DMRIds.dat`） |

## 与 LuCI 的关系

与 `luci-app-mmdvm`、`luci-theme-bootstrap-mmdvm` 完全独立，可同时安装互不影响：
LuCI 那套走 80 端口的 `/cgi-bin/luci`，本包走自己端口，页面/接口/样式都不经过 LuCI 运行时。
不想要面板时 `opkg remove mmdvm-webui` 即可，LuCI 侧不受影响。

## 注意

- 默认 `listen=0.0.0.0` 且无鉴权，同网段任何人都能看通联记录与日志，按需改 `listen` 或用防火墙限制。
- `cgi-bin/api` 必须留在 `www/` 下（uhttpd 的 CGI 前缀是相对站点根解析的），挪到 `www` 外面会返回空响应。
