#!/bin/sh

# =======================================================
# 皎月连插件卸载清理脚本
# 注意：默认保留 /koolshare/configs/natpierce 内的账号配置，
#       方便日后重新安装时无需重新登录。
# =======================================================

KS_DIR="/koolshare"
source ${KS_DIR}/scripts/base.sh
alias echo_date='echo 【$(date +"%Y年%m月%d日 %H:%M:%S")】'

echo_date "======================================================="
echo_date "开始卸载皎月连插件..."

# 1. 停止服务与清理计划任务
cru d natpierce_watchdog >/dev/null 2>&1
if [ -f "${KS_DIR}/scripts/natpierce_config.sh" ]; then
    echo_date "⏹️ 正在停止皎月连服务..."
    sh ${KS_DIR}/scripts/natpierce_config.sh stop >/dev/null 2>&1
fi
killall natpierce >/dev/null 2>&1

# 2. 删除程序文件（保留配置目录）
echo_date "🗑️ 正在删除插件文件..."
rm -f ${KS_DIR}/bin/natpierce
rm -f ${KS_DIR}/webs/Module_natpierce.asp
rm -f ${KS_DIR}/res/icon-natpierce.png
rm -f ${KS_DIR}/init.d/S98natpierce.sh
rm -f ${KS_DIR}/init.d/S99natpierce.sh
rm -f ${KS_DIR}/init.d/N99natpierce.sh
rm -f ${KS_DIR}/scripts/natpierce_config.sh

rm -f /var/run/natpierce.pid
rm -f /tmp/upload/natpierce_*.txt
rm -f /tmp/upload/natpierce_*.log

# 3. 清理 dbus
echo_date "🧹 正在清理系统数据库配置 (dbus)..."
dbus remove softcenter_module_natpierce_name
dbus remove softcenter_module_natpierce_title
dbus remove softcenter_module_natpierce_version
dbus remove softcenter_module_natpierce_install
dbus remove softcenter_module_natpierce_description
dbus remove softcenter_module_natpierce_homeurl

dbus remove natpierce_plugin_version
dbus remove natpierce_core_version
dbus remove natpierce_version
dbus remove natpierce_enable
dbus remove natpierce_autostart
dbus remove natpierce_watchdog
dbus remove natpierce_watchdog_val
dbus remove natpierce_watchdog_unit
dbus remove natpierce_watchdog_interval
dbus remove natpierce_port

rm -f ${KS_DIR}/scripts/uninstall_natpierce.sh

echo_date "✅ 皎月连插件已卸载完成。"
echo_date "ℹ️ 账号配置保留在 ${KS_DIR}/configs/natpierce，如需彻底删除请手动移除该目录。"
echo_date "======================================================="
exit 0
