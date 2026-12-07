<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Transitional//EN" "http://www.w3.org/TR/xhtml1/DTD/xhtml1-transitional.dtd">
<html xmlns="http://www.w3.org/1999/xhtml">
<head>
<meta http-equiv="X-UA-Compatible" content="IE=Edge" />
<meta http-equiv="Content-Type" content="text/html; charset=utf-8" />
<meta http-equiv="Pragma" content="no-cache" />
<meta http-equiv="Expires" content="-1" />
<link rel="shortcut icon" href="/res/icon-natpierce.png" />
<link rel="icon" href="/res/icon-natpierce.png" />
<title>软件中心 - 皎月连</title>
<link rel="stylesheet" type="text/css" href="index_style.css">
<link rel="stylesheet" type="text/css" href="form_style.css">
<link rel="stylesheet" type="text/css" href="usp_style.css">
<link rel="stylesheet" type="text/css" href="css/element.css">
<link rel="stylesheet" type="text/css" href="/js/table/table.css">
<link rel="stylesheet" type="text/css" href="/res/softcenter.css">
<script language="JavaScript" type="text/javascript" src="/js/jquery.js"></script>
<script language="JavaScript" type="text/javascript" src="/state.js"></script>
<script language="JavaScript" type="text/javascript" src="/popup.js"></script>
<script language="JavaScript" type="text/javascript" src="/help.js"></script>
<script language="JavaScript" type="text/javascript" src="/js/httpApi.js"></script>
<script language="JavaScript" type="text/javascript" src="/general.js"></script>
<script language="JavaScript" type="text/javascript" src="/res/softcenter.js"></script>
<style>
a:focus { outline: none; }
.np_note { padding: 8px 12px; line-height: 22px; background: rgba(0,0,0,0.3); border-radius: 4px; margin-bottom: 12px; white-space: nowrap; overflow: hidden; }
.np_btn { background:#1f2d33; border:1px solid #3c4d55; color:#d7e4e8; padding:5px 12px; margin:0 5px 5px 0; border-radius:4px; cursor:pointer; font-size:12px; }
.np_btn:hover { border-color:#00c8ff; color:#00e5ff; }
.np_btn_primary { background:#00565e; border-color:#00a5ad; color:#fff; }
.np_btn_danger { background:#5a2020; border-color:#a33; color:#ffd5d5; }
.status_badge { font-weight:bold; font-size:13px; margin-right:10px; }
.status_running { color:#00ff9c; }
.status_stopped { color:#ff8c8c; }
.status_checking { color:#ffcc00; }
.tab_btn_bar { margin:8px 0; border-bottom:1px solid #3c4d55; }
.tab_btn { display:inline-block; padding:7px 16px; cursor:pointer; color:#9fb0b8; font-size:13px; border-bottom:2px solid transparent; }
.tab_btn_active { color:#00ffe4; border-bottom-color:#00ffe4; font-weight:bold; }
.tab_page { padding:6px 0 12px 0; }
.np_frame { width:100%; height:620px; border:1px solid #3c4d55; background:#fff; border-radius:4px; }
.np_terminal { width:99%; height:380px; background:#0c1012; color:#38ef7d; border:1px solid #1f2d33; font-family:Consolas,monospace; font-size:11px; padding:8px; line-height:16px; }
.inline_tip { color:#a0aeb5; margin-left:8px; font-size:12px; }
</style>
<script type="text/javascript">
var dbus = {};
var refresh_flag = 0;
var count_down;
var is_submitting = false;
var current_tab = 1;
var lan_ip = '<% nvram_get("lan_ipaddr"); %>' || '192.168.50.1';

function E(id) { return document.getElementById(id); }

function init() {
    show_menu(menu_hook);
    get_dbus_data();
    check_status();
}

function menu_hook(title, tab) {
    tabtitle[tabtitle.length - 1] = new Array("", "皎月连");
    tablink[tablink.length - 1] = new Array("", "Module_natpierce.asp");
}

function get_dbus_data() {
    $.ajax({
        type: "GET",
        url: "/_api/natpierce_",
        dataType: "json",
        async: false,
        success: function(data) {
            dbus = (data && data.result && data.result[0]) ? data.result[0] : {};
        },
        error: function() { dbus = {}; }
    });
    conf2obj();
}

function conf2obj() {
    var pVer = dbus["natpierce_plugin_version"] || "1.1.0";
    var cVer = dbus["natpierce_core_version"] || dbus["natpierce_version"] || "1.06";
    if (E("natpierce_plugin_ver")) E("natpierce_plugin_ver").innerHTML = "v" + pVer;
    if (E("natpierce_core_ver")) E("natpierce_core_ver").innerHTML = "(Core v" + cVer + ")";

    E("natpierce_enable").checked = (dbus["natpierce_enable"] === "1");
    E("natpierce_autostart").checked = (dbus["natpierce_autostart"] !== "0");
    E("natpierce_watchdog").checked = (dbus["natpierce_watchdog"] !== "0");
    E("natpierce_watchdog_val").value = dbus["natpierce_watchdog_val"] || "5";
    E("natpierce_watchdog_unit").value = dbus["natpierce_watchdog_unit"] || "min";
    E("natpierce_port").value = dbus["natpierce_port"] || "33272";
    update_frame_url();
}

function get_port() {
    var p = parseInt(E("natpierce_port").value, 10);
    if (!p || p < 10000 || p > 65535) p = 33272;
    return p;
}

function update_frame_url() {
    var url = "http://" + lan_ip + ":" + get_port() + "/";
    E("np_frame").src = url;
    E("np_open_btn").href = url;
}

function check_status() {
    var postData = {"id": parseInt(Math.random() * 100000000), "method": "natpierce_config.sh", "params": ['status'], "fields": ""};
    $.ajax({
        type: "POST",
        url: "/_api/",
        data: JSON.stringify(postData),
        dataType: "json",
        timeout: 4000,
        success: function(response) {
            var text = (response && response.result) ? response.result : "停止";
            var badge = E("natpierce_status_badge");
            if (text.indexOf("运行中") !== -1) {
                badge.className = "status_badge status_running";
                badge.innerHTML = "● " + text;
                E("btn_start").style.display = "none";
                E("btn_stop").style.display = "inline-block";
                E("btn_restart").style.display = "inline-block";
            } else {
                badge.className = "status_badge status_stopped";
                badge.innerHTML = "○ 服务已停止";
                E("btn_start").style.display = "inline-block";
                E("btn_stop").style.display = "none";
                E("btn_restart").style.display = "none";
            }
            setTimeout(check_status, 10000);
        },
        error: function() {
            var badge = E("natpierce_status_badge");
            badge.className = "status_badge status_checking";
            badge.innerHTML = "◌ 状态未就绪";
            setTimeout(check_status, 8000);
        }
    });
}

function switch_tab(tabIndex) {
    current_tab = tabIndex;
    $(".tab_btn").removeClass("tab_btn_active");
    $("#tab_btn_" + tabIndex).addClass("tab_btn_active");
    $(".tab_page").hide();
    $("#tab_page_" + tabIndex).show();
    if (tabIndex === 1) update_frame_url();
    if (tabIndex === 3) fetch_runtime_log();
}

function get_form_fields() {
    return {
        "natpierce_enable": E("natpierce_enable").checked ? "1" : "0",
        "natpierce_autostart": E("natpierce_autostart").checked ? "1" : "0",
        "natpierce_watchdog": E("natpierce_watchdog").checked ? "1" : "0",
        "natpierce_watchdog_val": E("natpierce_watchdog_val").value.trim() || "5",
        "natpierce_watchdog_unit": E("natpierce_watchdog_unit").value || "min",
        "natpierce_port": String(get_port())
    };
}

function set_btn_state(disabled) {
    $("#btn_apply, #btn_start, #btn_stop, #btn_restart").prop("disabled", disabled);
}

function service_action(action) {
    if (is_submitting) return;
    is_submitting = true;
    set_btn_state(true);
    var postData = {
        "id": parseInt(Math.random() * 100000000),
        "method": "natpierce_config.sh",
        "params": [action, "web_submit"],
        "fields": get_form_fields()
    };
    $.ajax({
        type: "POST",
        url: "/_api/",
        data: JSON.stringify(postData),
        dataType: "json",
        timeout: 10000,
        success: function() { get_log(0); },
        error: function() {
            is_submitting = false;
            set_btn_state(false);
            alert("请求提交失败或超时！");
        }
    });
}

function save_and_apply() {
    if (is_submitting) return;
    var fields = get_form_fields();
    var action = fields["natpierce_enable"] === "1" ? "restart" : "stop";
    is_submitting = true;
    set_btn_state(true);
    var postData = {
        "id": parseInt(Math.random() * 100000000),
        "method": "natpierce_config.sh",
        "params": [action, "web_submit"],
        "fields": fields
    };
    $.ajax({
        type: "POST",
        url: "/_api/",
        data: JSON.stringify(postData),
        dataType: "json",
        timeout: 10000,
        success: function() { get_log(0); },
        error: function() {
            is_submitting = false;
            set_btn_state(false);
            alert("保存失败或超时！");
        }
    });
}

function fetch_runtime_log() {
    $.ajax({
        url: '/_temp/natpierce_runtime.log',
        type: 'GET',
        cache: false,
        dataType: 'text',
        success: function(response) { E("runtime_log_area").value = response || "暂无运行日志"; },
        error: function() { E("runtime_log_area").value = "暂无运行日志"; }
    });
}

function clear_runtime_log() { service_action('clear_runtime_log'); }

// KoolCenter 弹窗任务日志
function get_log(action) {
    showWBLoadingBar();
    $.ajax({
        url: '/_temp/natpierce_log.txt',
        type: 'GET',
        cache: false,
        dataType: 'text',
        success: function(response) {
            var retArea = E("log_content");
            if (response.indexOf("XU6J03M6") !== -1) {
                retArea.value = response.replace(/XU6J03M6/g, " ");
                E("ok_button").style.visibility = "visible";
                retArea.scrollTop = retArea.scrollHeight;
                if (action == 1) { count_down = -1; refresh_flag = 0; } else { count_down = 4; refresh_flag = 1; }
                count_down_close();
                setTimeout(function(){ check_status(); get_dbus_data(); }, 1000);
                return false;
            }
            retArea.value = response.replace(/XU6J03M6/g, " ");
            retArea.scrollTop = retArea.scrollHeight;
            setTimeout(function(){ get_log(action); }, 300);
        },
        error: function() {
            E("loading_block_title").innerHTML = "暂无日志信息 ...";
            E("log_content").value = "等待执行中...";
        }
    });
}

function showWBLoadingBar() {
    document.scrollingElement.scrollTop = 0;
    E("loading_block_title").innerHTML = "&nbsp;&nbsp;皎月连任务执行日志";
    E("LoadingBar").style.visibility = "visible";
    $('#loadingBarBlock').offset({
        top: ((window.innerHeight || document.documentElement.clientHeight) - E("loadingBarBlock").clientHeight) / 2,
        left: ((window.innerWidth || document.documentElement.clientWidth) - E("loadingBarBlock").clientWidth) / 2 + 90
    });
}

function hideWBLoadingBar() {
    is_submitting = false;
    set_btn_state(false);
    E("LoadingBar").style.visibility = "hidden";
    E("ok_button").style.visibility = "hidden";
    if (refresh_flag == 1) refreshpage();
}

function count_down_close() {
    if (count_down === 0) { hideWBLoadingBar(); return; }
    if (count_down < 0) { E("ok_button1").value = "手动关闭"; return; }
    E("ok_button1").value = "自动关闭 (" + count_down + ")";
    --count_down;
    setTimeout(count_down_close, 1000);
}
</script>
</head>
<body id="app" skin='<% nvram_get("sc_skin"); %>' onload="init();">
    <div id="TopBanner"></div>
    <div id="Loading" class="popup_bg"></div>

    <div id="LoadingBar" class="popup_bar_bg_ks">
        <table cellpadding="5" cellspacing="0" id="loadingBarBlock" class="loadingBarBlock" align="center">
            <tr>
                <td height="100">
                    <div id="loading_block_title" style="margin:10px auto 10px 10px; width:85%; font-size:13pt; font-weight:bold; color:#00ffe4;"></div>
                    <div style="margin:5px 0 10px 10px; font-size:12px; color:#ffcc00;">
                        <span>● 请等待脚本操作完成，期间请勿刷新页面。</span>
                    </div>
                    <div style="margin: 0 15px 10px 15px; border: 1px solid #1f2d33; border-radius: 4px; overflow:hidden">
                        <textarea cols="50" rows="22" wrap="off" readonly="readonly" id="log_content" style="border:none; width:99%; font-family:'Consolas',monospace; font-size:11px; background:#0c1012; color:#38ef7d; outline:none; padding:8px; line-height:16px;"></textarea>
                    </div>
                    <div id="ok_button" class="apply_gen" style="background:#14181c; visibility:hidden; padding-bottom:10px;">
                        <input id="ok_button1" class="button_gen" type="button" onclick="hideWBLoadingBar()" value="确定">
                    </div>
                </td>
            </tr>
        </table>
    </div>

    <table class="content" align="center" cellpadding="0" cellspacing="0">
        <tr>
            <td width="17">&nbsp;</td>
            <td valign="top" width="202">
                <div id="mainMenu"></div>
                <div id="subMenu"></div>
            </td>
            <td valign="top">
                <div id="tabMenu" class="submenuBlock"></div>
                <table width="98%" border="0" align="left" cellpadding="0" cellspacing="0">
                    <tr>
                        <td align="left" valign="top">
                            <table width="760px" border="0" cellpadding="5" cellspacing="0" class="FormTitle" id="FormTitle">
                                <tr>
                                    <td bgcolor="#4D595D" colspan="3" valign="top">
                                        <div>&nbsp;</div>
                                        <div class="formfonttitle">
                                            皎月连
                                            <span id="natpierce_plugin_ver" style="font-size:13px; color:#00ffe4; font-weight:normal; margin-left:8px;">v1.1.0</span>
                                            <span id="natpierce_core_ver" style="font-size:12px; color:#a0aeb5; font-weight:normal; margin-left:6px;">(Core v1.06)</span>
                                            <span style="font-size:12px; color:#62727b; font-weight:normal; margin-left:10px;">P2P 内网穿透 / 异地组网</span>
                                        </div>
                                        <div style="float: right; width: 15px; height: 25px; margin-top: -24px">
                                            <img id="return_btn" alt="" onclick="reload_Soft_Center();" align="right" style="cursor: pointer; position: absolute; margin-left: -30px; margin-top: -25px;" title="返回软件中心" src="/images/backprev.png" onmouseover="this.src='/images/backprevclick.png'" onmouseout="this.src='/images/backprev.png'" />
                                        </div>
                                        <div style="margin: 10px 0 12px 5px;" class="splitLine"></div>

                                        <div class="SimpleNote">
                                            <span style="margin-right:12px;">首次使用：启动服务 → 在下方管理界面中登录皎月连账号，再配置端口映射或组网。</span>
                                            <a id="np_open_btn" href="javascript:void(0);" target="_blank" class="np_btn">新窗口打开管理页 ↗</a>
                                            <a href="javascript:void(0);" onclick="get_log(1)" class="np_btn">插件日志</a>
                                            <a href="https://www.natpierce.cn/" target="_blank" class="np_btn">官网 ↗</a>
                                        </div>

                                        <div style="margin-bottom: 10px;">
                                            <table width="100%" border="1" align="center" cellpadding="4" cellspacing="0" class="FormTable">
                                                <thead><tr><td colspan="2">皎月连 - 服务运行状态</td></tr></thead>
                                                <tr>
                                                    <th>运行状态</th>
                                                    <td>
                                                        <span id="natpierce_status_badge" class="status_badge status_checking">检测中...</span>
                                                        <span style="float:right; margin-right:8px; white-space:nowrap;">
                                                            <button type="button" class="np_btn np_btn_primary" id="btn_start" onClick="service_action('start')" style="display:none;">▶ 启动服务</button>
                                                            <button type="button" class="np_btn np_btn_danger" id="btn_stop" onClick="service_action('stop')" style="display:none;">■ 停止服务</button>
                                                            <button type="button" class="np_btn" id="btn_restart" onClick="service_action('restart')" style="display:none;">↻ 重启服务</button>
                                                        </span>
                                                    </td>
                                                </tr>
                                            </table>
                                        </div>

                                        <div class="tab_btn_bar">
                                            <div id="tab_btn_1" class="tab_btn tab_btn_active" onclick="switch_tab(1)">🌐 管理界面</div>
                                            <div id="tab_btn_2" class="tab_btn" onclick="switch_tab(2)">⚙️ 插件设置</div>
                                            <div id="tab_btn_3" class="tab_btn" onclick="switch_tab(3)">📜 运行日志</div>
                                        </div>

                                        <div class="tab_container">
                                            <div id="tab_page_1" class="tab_page">
                                                <iframe id="np_frame" class="np_frame" src="about:blank" scrolling="auto" frameborder="0"></iframe>
                                                <div style="color:#a0aeb5; font-size:11px; margin-top:6px;">
                                                    此处嵌入皎月连官方自带的 Web 管理页面。如页面无法显示，请确认服务已启动，或点击上方“新窗口打开管理页”。
                                                </div>
                                            </div>

                                            <div id="tab_page_2" class="tab_page" style="display:none;">
                                                <table width="100%" border="1" align="center" cellpadding="4" cellspacing="0" class="FormTable">
                                                    <thead><tr><td colspan="2">服务设置</td></tr></thead>
                                                    <tr>
                                                        <th>启用皎月连</th>
                                                        <td>
                                                            <input type="checkbox" id="natpierce_enable" style="vertical-align:middle;">
                                                            <span style="color:#00ffe4; margin-left:6px; font-weight:bold; vertical-align:middle;">开启服务</span>
                                                        </td>
                                                    </tr>
                                                    <tr>
                                                        <th>开机自启</th>
                                                        <td>
                                                            <input type="checkbox" id="natpierce_autostart" style="vertical-align:middle;">
                                                            <span class="inline_tip">路由器重启后自动拉起皎月连</span>
                                                        </td>
                                                    </tr>
                                                    <tr>
                                                        <th>管理端口</th>
                                                        <td>
                                                            <input type="text" id="natpierce_port" class="input_text" maxlength="5" style="width:90px;" oninput="update_frame_url();">
                                                            <span class="inline_tip">默认 33272，范围 10000-65535；修改后需“保存并应用”才会生效</span>
                                                        </td>
                                                    </tr>
                                                    <tr>
                                                        <th>进程看门狗</th>
                                                        <td>
                                                            <input type="checkbox" id="natpierce_watchdog" style="vertical-align:middle;">
                                                            <input type="text" id="natpierce_watchdog_val" class="input_text" maxlength="2" style="width:45px;">
                                                            <select id="natpierce_watchdog_unit" class="input_text" style="width:70px;">
                                                                <option value="min">分钟</option>
                                                                <option value="hour">小时</option>
                                                            </select>
                                                            <span class="inline_tip">进程意外退出时自动拉起</span>
                                                        </td>
                                                    </tr>
                                                </table>
                                                <div style="margin-top:10px; color:#ffcc00; font-size:12px; line-height:20px;">
                                                    注意：账号、映射规则、组网配置都由皎月连自身管理，保存在路由器 /koolshare/configs/natpierce 目录，覆盖安装插件不会丢失。
                                                </div>
                                            </div>

                                            <div id="tab_page_3" class="tab_page" style="display:none;">
                                                <div style="margin-bottom:6px;">
                                                    <button type="button" class="np_btn" onclick="fetch_runtime_log()">🔄 刷新运行日志</button>
                                                    <button type="button" class="np_btn np_btn_danger" onclick="clear_runtime_log()">🗑️ 清空运行日志</button>
                                                </div>
                                                <textarea id="runtime_log_area" class="np_terminal" readonly="readonly"></textarea>
                                            </div>
                                        </div>

                                        <div class="apply_gen" style="margin-top:16px;">
                                            <input class="button_gen" id="btn_apply" onClick="save_and_apply()" type="button" value="保存并应用" style="font-size:14px; height:33px; width:130px;" />
                                        </div>
                                    </td>
                                </tr>
                            </table>
                        </td>
                    </tr>
                </table>
            </td>
        </tr>
    </table>
    <div id="footer"></div>
</body>
</html>
