#!/bin/sh

# =======================================================
# 皎月连服务控制脚本 (ASUS / KoolCenter 专用)
# 适配 Asuswrt 3.0.0.6 (3006) 官改固件 - ARM64
#
# 皎月连二进制自带 Web 管理服务，所有账号/映射/组网配置
# 均在其原生页面中完成，本脚本只负责进程、端口与防火墙。
# =======================================================

export KSROOT=/koolshare
source $KSROOT/scripts/base.sh
alias echo_date='echo 【$(date +"%Y年%m月%d日 %H:%M:%S")】'

eval $(dbus export natpierce_) 2>/dev/null || true

BIN="$KSROOT/bin/natpierce"
WORK_DIR="$KSROOT/configs/natpierce"
PID_FILE="/var/run/natpierce.pid"
LOCK_FILE="/var/lock/natpierce.lock"
LOG_FILE="/tmp/upload/natpierce_log.txt"
RUNTIME_LOG="/tmp/upload/natpierce_runtime.log"
CRON_ID="natpierce_watchdog"

mkdir -p /tmp/upload
mkdir -p "$WORK_DIR"

OPERATION=""
WEB_SUBMIT=""
for arg in "$@"; do
    case "$arg" in
        start|stop|restart|status|save_config|clear_runtime_log|watchdog|check_port|boot|quiet_stop)
            OPERATION="$arg"
            ;;
        web_submit)
            WEB_SUBMIT="web_submit"
            ;;
    esac
done

[ -z "$OPERATION" ] && OPERATION="$1"

get_port() {
    local p="${natpierce_port:-33272}"
    case "$p" in
        ''|*[!0-9]*) p=33272 ;;
    esac
    if [ "$p" -lt 10000 ] || [ "$p" -gt 65535 ]; then
        p=33272
    fi
    echo "$p"
}

# 1. 快速状态检测（前端高频轮询，不做耗时操作）
check_status() {
    if [ -f "$PID_FILE" ] && kill -0 $(cat "$PID_FILE" 2>/dev/null) 2>/dev/null; then
        http_response "运行中 (PID: $(cat $PID_FILE))"
    else
        http_response "停止"
    fi
}

# 2. TUN 设备准备（皎月连组网模式需要）
check_tun() {
    mkdir -p /dev/net
    if [ ! -c /dev/net/tun ]; then
        mknod /dev/net/tun c 10 200 >/dev/null 2>&1
        chmod 666 /dev/net/tun >/dev/null 2>&1
    fi
    modprobe tun >/dev/null 2>&1
    if [ -c /dev/net/tun ]; then
        echo_date "✅ TUN 虚拟网卡设备已就绪" >> $LOG_FILE
    else
        echo_date "⚠️ 未找到 /dev/net/tun，组网功能可能不可用" >> $LOG_FILE
    fi
    echo 1 > /proc/sys/net/ipv4/ip_forward 2>/dev/null
    sysctl -w net.ipv4.ip_forward=1 >/dev/null 2>&1
}

# 3. 防火墙规则（仅开放管理端口与虚拟网卡转发）
setup_firewall() {
    local PORT=$(get_port)
    echo_date "🛡️ 正在配置防火墙规则..." >> $LOG_FILE

    iptables -C INPUT -p tcp --dport "$PORT" -j ACCEPT 2>/dev/null || \
        iptables -I INPUT -p tcp --dport "$PORT" -j ACCEPT 2>/dev/null

    iptables -C INPUT -i tun+ -j ACCEPT 2>/dev/null || \
        iptables -I INPUT -i tun+ -j ACCEPT 2>/dev/null
    iptables -C FORWARD -i br0 -o tun+ -j ACCEPT 2>/dev/null || \
        iptables -I FORWARD -i br0 -o tun+ -j ACCEPT 2>/dev/null
    iptables -C FORWARD -i tun+ -o br0 -j ACCEPT 2>/dev/null || \
        iptables -I FORWARD -i tun+ -o br0 -j ACCEPT 2>/dev/null
    iptables -C FORWARD -i tun+ -j ACCEPT 2>/dev/null || \
        iptables -I FORWARD -i tun+ -j ACCEPT 2>/dev/null
    iptables -C FORWARD -o tun+ -j ACCEPT 2>/dev/null || \
        iptables -I FORWARD -o tun+ -j ACCEPT 2>/dev/null
    iptables -t nat -C POSTROUTING -o tun+ -j MASQUERADE 2>/dev/null || \
        iptables -t nat -I POSTROUTING -o tun+ -j MASQUERADE 2>/dev/null

    echo_date "✅ 防火墙规则配置完成（管理端口 $PORT）" >> $LOG_FILE
}

clean_firewall() {
    local PORT=$(get_port)
    echo_date "🧹 正在清理防火墙规则..." >> $LOG_FILE

    iptables -D INPUT -p tcp --dport "$PORT" -j ACCEPT 2>/dev/null
    iptables -D INPUT -i tun+ -j ACCEPT 2>/dev/null
    iptables -D FORWARD -i br0 -o tun+ -j ACCEPT 2>/dev/null
    iptables -D FORWARD -i tun+ -o br0 -j ACCEPT 2>/dev/null
    iptables -D FORWARD -i tun+ -j ACCEPT 2>/dev/null
    iptables -D FORWARD -o tun+ -j ACCEPT 2>/dev/null
    iptables -t nat -D POSTROUTING -o tun+ -j MASQUERADE 2>/dev/null
}

# 4. 端口占用检查（供 Web 页面提前提示）
check_port() {
    local PORT=$(get_port)
    if netstat -lnt 2>/dev/null | grep -q ":$PORT "; then
        http_response "端口 $PORT 已被占用"
    else
        http_response "端口 $PORT 可用"
    fi
}

# 5. 启动皎月连
start_natpierce() {
    echo_date "🚀 正在启动皎月连服务..." >> $LOG_FILE

    if [ -f "$PID_FILE" ] && kill -0 $(cat "$PID_FILE" 2>/dev/null) 2>/dev/null; then
        echo_date "⚠️ 皎月连已在运行 (PID: $(cat $PID_FILE))，跳过重复启动" >> $LOG_FILE
        return 0
    fi

    if [ ! -x "$BIN" ]; then
        echo_date "❌ 启动失败：未找到主程序 $BIN" >> $LOG_FILE
        return 1
    fi
    chmod 755 "$BIN" 2>/dev/null

    local PORT=$(get_port)
    check_tun

    # 切换至持久化工作目录：皎月连会在当前目录创建 data/config 保存账号配置
    ( cd "$WORK_DIR" && exec nohup "$BIN" -p "$PORT" >> "$RUNTIME_LOG" 2>&1 </dev/null ) &
    local NEW_PID=$!
    echo $NEW_PID > "$PID_FILE"

    sleep 2

    if kill -0 $NEW_PID 2>/dev/null; then
        setup_firewall
        echo_date "✅ 皎月连启动成功！PID: $NEW_PID，管理端口: $PORT" >> $LOG_FILE
        echo_date "✅ 打开 http://$(nvram get lan_ipaddr 2>/dev/null):$PORT 登录皎月连" >> $LOG_FILE
        dbus set natpierce_enable="1"
        setup_watchdog
        return 0
    else
        echo_date "❌ 皎月连启动失败，进程意外退出，请查看运行日志" >> $LOG_FILE
        rm -f "$PID_FILE"
        return 1
    fi
}

# 6. 停止皎月连
stop_natpierce() {
    echo_date "⏹️ 正在停止皎月连服务..." >> $LOG_FILE

    remove_watchdog
    clean_firewall

    if [ -f "$PID_FILE" ]; then
        local PID=$(cat "$PID_FILE" 2>/dev/null)
        if [ -n "$PID" ]; then
            kill "$PID" 2>/dev/null
            sleep 1
            kill -9 "$PID" 2>/dev/null
        fi
        rm -f "$PID_FILE"
    fi

    killall natpierce >/dev/null 2>&1
    sleep 1

    echo_date "✅ 皎月连服务已停止（账号配置已保留）" >> $LOG_FILE
    dbus set natpierce_enable="0"
    return 0
}

# 7. 看门狗守护
setup_watchdog() {
    local WD_ENABLE="${natpierce_watchdog:-1}"
    local WD_VAL="${natpierce_watchdog_val:-5}"
    local WD_UNIT="${natpierce_watchdog_unit:-min}"

    if [ -z "$natpierce_watchdog_val" ] && [ -n "$natpierce_watchdog_interval" ]; then
        WD_VAL="$natpierce_watchdog_interval"
        WD_UNIT="min"
    fi

    case "$WD_VAL" in
        ''|*[!0-9]*) WD_VAL=5 ;;
    esac
    [ "$WD_VAL" -le 0 ] && WD_VAL=5

    local CRON_EXPR=""
    if [ "$WD_UNIT" = "hour" ]; then
        [ "$WD_VAL" -gt 23 ] && WD_VAL=23
        CRON_EXPR="0 */$WD_VAL * * *"
    else
        [ "$WD_VAL" -gt 59 ] && WD_VAL=59
        CRON_EXPR="*/$WD_VAL * * * *"
    fi

    cru d "$CRON_ID" >/dev/null 2>&1
    if [ "$WD_ENABLE" = "1" ]; then
        cru a "$CRON_ID" "$CRON_EXPR $KSROOT/scripts/natpierce_config.sh watchdog"
        echo_date "🛡️ [Watchdog] 已激活 (每 $WD_VAL ${WD_UNIT})" >> $LOG_FILE
    fi
}

remove_watchdog() {
    cru d "$CRON_ID" >/dev/null 2>&1
}

check_watchdog() {
    eval $(dbus export natpierce_) 2>/dev/null || true
    [ "$natpierce_enable" != "1" ] && exit 0
    [ "${natpierce_watchdog:-1}" = "0" ] && exit 0

    local IS_RUNNING=0
    if [ -f "$PID_FILE" ] && kill -0 $(cat "$PID_FILE" 2>/dev/null) 2>/dev/null; then
        IS_RUNNING=1
    elif pidof natpierce >/dev/null 2>&1; then
        IS_RUNNING=1
    fi

    if [ "$IS_RUNNING" = "0" ]; then
        echo_date "⚠️ [Watchdog] 检测到皎月连异常退出，正在自动拉起..." >> $LOG_FILE
        echo_date "⚠️ [Watchdog] 检测到皎月连异常退出，正在自动拉起..." >> $RUNTIME_LOG
        start_natpierce
    fi
}

# ==================== 开机自启与静默停止 ====================

boot_natpierce() {
    local i=90
    while [ $i -gt 0 ]; do
        pidof skipd >/dev/null 2>&1 && break
        i=$((i - 1))
        sleep 1
    done

    eval $(dbus export natpierce_) 2>/dev/null || true
    echo_date "🔁 [开机自启] autostart=${natpierce_autostart:-1} enable=${natpierce_enable:-0}" >> "$LOG_FILE"

    [ "${natpierce_autostart:-1}" != "1" ] && {
        echo_date "🔁 [开机自启] 自动启动已关闭，跳过" >> "$LOG_FILE"
        return 0
    }
    [ "${natpierce_enable:-0}" != "1" ] && {
        echo_date "🔁 [开机自启] 服务处于关闭状态，跳过" >> "$LOG_FILE"
        return 0
    }

    # 重启后 cru 任务不会保留，先恢复看门狗
    setup_watchdog

    if pidof natpierce >/dev/null 2>&1; then
        echo_date "🔁 [开机自启] 服务已在运行" >> "$LOG_FILE"
        return 0
    fi

    start_natpierce

    if ! pidof natpierce >/dev/null 2>&1; then
        (
            for delay in 10 30 60 120; do
                sleep "$delay"
                eval $(dbus export natpierce_) 2>/dev/null || true
                [ "${natpierce_enable:-0}" != "1" ] && break
                pidof natpierce >/dev/null 2>&1 && break
                echo_date "🔁 [开机自启] ${delay}s 后重试启动..." >> "$LOG_FILE"
                sh "$KSROOT/scripts/natpierce_config.sh" start >> "$LOG_FILE" 2>&1
            done
        ) >/dev/null 2>&1 &
    fi
}

quiet_stop_natpierce() {
    local WAS_ENABLED="$(dbus get natpierce_enable 2>/dev/null)"
    stop_natpierce >/dev/null 2>&1
    [ -n "$WAS_ENABLED" ] && dbus set natpierce_enable="$WAS_ENABLED"
}

# ==================== 请求路由 ====================

if [ "$OPERATION" = "status" ]; then
    check_status
    exit 0
fi

if [ "$OPERATION" = "check_port" ]; then
    check_port
    exit 0
fi

if [ "$OPERATION" = "watchdog" ]; then
    check_watchdog
    exit 0
fi

if [ "$OPERATION" = "boot" ]; then
    boot_natpierce
    exit 0
fi

if [ "$OPERATION" = "quiet_stop" ]; then
    quiet_stop_natpierce
    exit 0
fi

# Web 界面操作：先立即应答，避免 httpd 网关超时；耗时任务放后台执行
if [ "$WEB_SUBMIT" = "web_submit" ]; then
    http_response "success"

    (
        if command -v flock >/dev/null 2>&1; then
            exec 200>"$LOCK_FILE"
            flock -x -w 10 200 || {
                echo_date "⚠️ 另一个配置任务正在执行，本次操作取消" >> $LOG_FILE
                echo "XU6J03M6" >> $LOG_FILE
                exit 1
            }
        fi

        true > "$LOG_FILE" 2>/dev/null
        echo_date "=======================================================" >> $LOG_FILE
        echo_date "收到 Web 操作指令: $OPERATION" >> $LOG_FILE
        echo_date "=======================================================" >> $LOG_FILE

        case "$OPERATION" in
            save_config)
                echo_date "✅ 配置已保存（端口变更将在重启服务后生效）" >> $LOG_FILE
                ;;
            start)
                start_natpierce
                ;;
            stop)
                stop_natpierce
                ;;
            restart)
                stop_natpierce
                start_natpierce
                ;;
            clear_runtime_log)
                true > "$RUNTIME_LOG" 2>/dev/null
                echo_date "✅ 运行日志已清空" >> $LOG_FILE
                ;;
            *)
                echo_date "❌ 未知操作: $OPERATION" >> $LOG_FILE
                ;;
        esac

        echo_date "=======================================================" >> $LOG_FILE
        echo_date "✅ 所有指令执行完毕！" >> $LOG_FILE
        echo "XU6J03M6" >> $LOG_FILE
    ) >/dev/null 2>&1 &

    exit 0
fi

case "$OPERATION" in
    start)
        start_natpierce
        ;;
    stop)
        stop_natpierce
        ;;
    restart)
        stop_natpierce
        start_natpierce
        ;;
    watchdog)
        check_watchdog
        ;;
    boot)
        boot_natpierce
        ;;
    quiet_stop)
        quiet_stop_natpierce
        ;;
    *)
        echo "用法: $0 {start|stop|restart|status|watchdog|boot|quiet_stop|check_port|clear_runtime_log}"
        exit 1
        ;;
esac
