#!/bin/sh

# =======================================================
# 皎月连 KoolCenter 软件中心插件安装脚本
# 适用平台: Asuswrt 3.0.0.6 (3006) 官改固件 - ROG 魔盒 (GS7) / MTK / HND (ARM64)
# 官方客户端: https://www.natpierce.cn/pc/downloads/index_new.html
# =======================================================

MODULE="natpierce"
PLUGIN_VERSION="1.1.0"
CORE_VERSION="1.06"
VERSION="$PLUGIN_VERSION"
KS_DIR="/koolshare"

source $KS_DIR/scripts/base.sh
alias echo_date='echo 【$(date +"%Y年%m月%d日 %H:%M:%S")】'

BIN_DIR="$KS_DIR/bin"
SCRIPT_DIR="$KS_DIR/scripts"
WEB_DIR="$KS_DIR/webs"
RES_DIR="$KS_DIR/res"
INIT_DIR="$KS_DIR/init.d"
CONFIG_DIR="$KS_DIR/configs"
WORK_DIR="$KS_DIR/configs/natpierce"

# 自动检测安装源目录 (支持离线安装包解压到 /tmp 的任意路径)
detect_source_dir() {
    local script_dir="$(cd "$(dirname "$0")" 2>/dev/null && pwd)"
    if [ -f "$script_dir/install.sh" ] && [ -f "$script_dir/config.json.js" ]; then
        echo "$script_dir"
    elif [ -d "/tmp/natpierce" ] && [ -f "/tmp/natpierce/install.sh" ]; then
        echo "/tmp/natpierce"
    elif [ -d "/tmp/$MODULE" ] && [ -f "/tmp/$MODULE/install.sh" ]; then
        echo "/tmp/$MODULE"
    else
        echo "$script_dir"
    fi
}
SOURCE_DIR="$(detect_source_dir)"

check_arch() {
    ARCH=$(uname -m)
    case "$ARCH" in
        aarch64|arm64)
            echo_date "✅ 检测到支持的硬件架构: $ARCH (ARM64)"
            ;;
        *)
            echo_date "⚠️ 当前系统架构: $ARCH；本插件内置 ARM64 客户端，其他架构可能无法启动"
            ;;
    esac
}

check_space() {
    local available=$(df $KS_DIR | tail -1 | awk '{print $4}')
    local required=12000
    if [ -n "$available" ] && [ "$available" -lt "$required" ] 2>/dev/null; then
        echo_date "⚠️ 警告: JFFS 分区剩余可用空间较小 (${available}KB)，请留意磁盘占用！"
    else
        echo_date "✅ JFFS 分区空间充足 (${available}KB 可用)"
    fi
}

check_tun() {
    mkdir -p /dev/net
    if [ ! -c /dev/net/tun ]; then
        mknod /dev/net/tun c 10 200 >/dev/null 2>&1
        chmod 666 /dev/net/tun >/dev/null 2>&1
    fi
    modprobe tun >/dev/null 2>&1
    if [ -c /dev/net/tun ]; then
        echo_date "✅ TUN 虚拟网卡设备已就绪"
    else
        echo_date "⚠️ 未检测到 /dev/net/tun；皎月连的组网功能可能无法创建虚拟网卡"
    fi
}

install_files() {
    echo_date "正在复制皎月连核心文件..."

    mkdir -p $BIN_DIR
    mkdir -p $SCRIPT_DIR
    mkdir -p $WEB_DIR
    mkdir -p $RES_DIR
    mkdir -p $INIT_DIR
    mkdir -p $CONFIG_DIR
    mkdir -p "$WORK_DIR"

    # 1. 核心二进制（工作目录独立于程序目录，保证账号配置持久化）
    if [ -f "$SOURCE_DIR/bin/natpierce" ]; then
        cp -f "$SOURCE_DIR/bin/natpierce" $BIN_DIR/natpierce
        chmod 755 $BIN_DIR/natpierce
        echo_date "✓ natpierce 主程序安装成功"
    else
        echo_date "❌ 错误: 未找到核心二进制文件 $SOURCE_DIR/bin/natpierce"
        exit 1
    fi

    # 2. 服务控制脚本
    if [ -f "$SOURCE_DIR/scripts/natpierce_config.sh" ]; then
        cp -f "$SOURCE_DIR/scripts/natpierce_config.sh" $SCRIPT_DIR/natpierce_config.sh
        chmod 755 $SCRIPT_DIR/natpierce_config.sh
        echo_date "✓ 后台服务主控脚本安装成功"
    fi

    # 3. Web 管理页面
    if [ -f "$SOURCE_DIR/webs/Module_natpierce.asp" ]; then
        cp -f "$SOURCE_DIR/webs/Module_natpierce.asp" $WEB_DIR/Module_natpierce.asp
        echo_date "✓ Web 管理界面配置成功"
    fi

    # 4. 图标
    if [ -f "$SOURCE_DIR/res/icon-natpierce.png" ]; then
        cp -f "$SOURCE_DIR/res/icon-natpierce.png" $RES_DIR/icon-natpierce.png
    fi

    # 5. 校验清单
    if [ -f "$SOURCE_DIR/bin/SHA256SUMS" ]; then
        cp -f "$SOURCE_DIR/bin/SHA256SUMS" "$WORK_DIR/SHA256SUMS"
    fi

    # 6. 卸载脚本
    if [ -f "$SOURCE_DIR/uninstall.sh" ]; then
        cp -f "$SOURCE_DIR/uninstall.sh" $SCRIPT_DIR/uninstall_natpierce.sh
        chmod 755 $SCRIPT_DIR/uninstall_natpierce.sh
    fi
}

setup_init() {
    echo_date "配置开机自启脚本..."

    # 清理旧版脚本：旧 N99 会在关机时把 enable 写成 0，导致重启后不再自动启动
    rm -f $INIT_DIR/S99natpierce.sh $INIT_DIR/N99natpierce.sh $INIT_DIR/S98natpierce.sh >/dev/null 2>&1

    cat > $INIT_DIR/S98natpierce.sh <<-EOF
#!/bin/sh
mkdir -p /tmp/upload
( nohup sh ${KS_DIR}/scripts/natpierce_config.sh boot >>/tmp/upload/natpierce_boot.log 2>&1 </dev/null ) &
exit 0
EOF
    chmod 755 $INIT_DIR/S98natpierce.sh
    echo_date "✓ 开机自启已配置（重启后自动等待 dbus 并恢复看门狗）"
}

register_dbus() {
    echo_date "向软件中心注册插件信息..."

    dbus set softcenter_module_natpierce_name="natpierce"
    dbus set softcenter_module_natpierce_title="皎月连"
    dbus set softcenter_module_natpierce_version="$PLUGIN_VERSION"
    dbus set softcenter_module_natpierce_install="1"
    dbus set softcenter_module_natpierce_description="皎月连一键内网穿透 P2P 直连工具"
    dbus set softcenter_module_natpierce_homeurl="Module_natpierce.asp"
    dbus set natpierce_plugin_version="$PLUGIN_VERSION"
    dbus set natpierce_core_version="$CORE_VERSION"
    dbus set natpierce_version="$CORE_VERSION"

    # 初始化默认值（保留用户已有配置）
    [ -z "$(dbus get natpierce_autostart)" ] && dbus set natpierce_autostart="1"
    [ -z "$(dbus get natpierce_watchdog)" ] && dbus set natpierce_watchdog="1"
    [ -z "$(dbus get natpierce_watchdog_val)" ] && dbus set natpierce_watchdog_val="5"
    [ -z "$(dbus get natpierce_watchdog_unit)" ] && dbus set natpierce_watchdog_unit="min"
    [ -z "$(dbus get natpierce_port)" ] && dbus set natpierce_port="33272"
}

main() {
    echo_date "======================================================="
    echo_date "开始安装皎月连插件 (v$VERSION, Core v$CORE_VERSION) ..."
    echo_date "安装源目录: $SOURCE_DIR"

    # 停止旧服务（不删除配置，保证覆盖安装后账号仍可用）
    if [ -f "$SCRIPT_DIR/natpierce_config.sh" ]; then
        echo_date "检测到已安装版本，正在停止旧服务（保留启用状态）..."
        sh $SCRIPT_DIR/natpierce_config.sh quiet_stop >/dev/null 2>&1 || sh $SCRIPT_DIR/natpierce_config.sh stop >/dev/null 2>&1
    fi
    killall natpierce >/dev/null 2>&1

    check_arch
    check_space
    check_tun
    install_files
    setup_init
    register_dbus

    # 覆盖安装后按原有启用状态恢复服务，不必再手动点一次
    ( nohup sh $SCRIPT_DIR/natpierce_config.sh boot >/dev/null 2>&1 </dev/null & ) >/dev/null 2>&1

    echo_date "======================================================="
    echo_date "🎉 皎月连插件安装完成！"
    echo_date "请刷新软件中心页面，或访问: http://$(nvram get lan_ipaddr)/Module_natpierce.asp"
    echo_date "首次使用请在插件页面登录皎月连账号并配置映射/组网。"
    echo_date "======================================================="
    exit 0
}

main "$@"
