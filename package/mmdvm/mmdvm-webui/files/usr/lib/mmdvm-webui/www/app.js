/*
 * mmdvm-webui :: 独立端口前端（无 LuCI / XHR.js 依赖）
 */
(function () {
	"use strict";

	var API = "cgi-bin/api";

	/* ---------------- 工具 ---------------- */
	function $(id) { return document.getElementById(id); }

	function esc(s) {
		return String(s == null ? "" : s)
			.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
			.replace(/"/g, "&quot;");
	}

	function apiGet(qs, cb) {
		var xhr = new XMLHttpRequest();
		xhr.open("GET", API + "?" + qs + "&_=" + Date.now(), true);
		xhr.onreadystatechange = function () {
			if (xhr.readyState !== 4) return;
			cb(xhr.status === 200 ? xhr.responseText : null);
		};
		xhr.send(null);
	}

	function getJson(qs, cb) {
		apiGet(qs, function (t) {
			if (!t) { cb(null); return; }
			try { cb(JSON.parse(t)); } catch (e) { cb(null); }
		});
	}

	function berColor(v) {
		v = Number(v) || 0;
		if (v === 0) return "";
		if (v <= 1.9) return "#1d1";
		if (v <= 4.9) return "#fa0";
		return "#f33";
	}

	function lossColor(v) {
		v = Number(v) || 0;
		if (v < 1) return "";
		if (v === 1) return "#1d1";
		if (v <= 3) return "#fa0";
		return "#f33";
	}

	/* ---------------- 表格 ---------------- */
	function renderTable(items, opts) {
		opts = opts || {};
		if (!items || items.length === 0) {
			return '<p class="empty">暂无通联</p>';
		}
		var max = opts.limit || items.length;
		var h = '<table><tr>'
			+ '<th class="auto-display">时间</th>'
			+ '<th class="auto-display2">模式</th>'
			+ '<th class="auto-display3">M</th>'
			+ '<th>呼号</th>'
			+ '<th>目标</th>'
			+ '<th class="auto-display2">来源</th>'
			+ '<th>时长</th><th>丢包</th><th>BER</th>'
			+ '</tr>';

		for (var i = 0; i < items.length && i < max; i++) {
			var it = items[i];
			if (opts.onlyRf && it.src !== "RF") continue;

			h += '<tr>'
				+ '<td class="auto-display">' + esc(it.time) + '</td>'
				+ '<td class="auto-display2">' + esc(it.mode) + '</td>'
				+ '<td class="auto-display3">' + esc((it.mode || "").charAt(0)) + '</td>'
				+ '<td><a href="https://www.qrz.com/db/' + encodeURIComponent(it.call) + '" target="_blank">' + esc(it.call) + '</a></td>'
				+ '<td>' + esc(it.target) + '</td>'
				+ (it.src === "RF"
					? '<td class="auto-display2" style="background:#1d1;">RF</td>'
					: '<td class="auto-display2">' + esc(it.src) + '</td>');

			if (it.tx) {
				h += '<td style="background:#f33;">TX</td><td></td><td></td>';
			} else if (it.dur === "SMS") {
				h += '<td style="background:#1d1;">SMS</td><td></td><td></td>';
			} else {
				var lc = lossColor(it.loss), bc = berColor(it.ber);
				var dur = (it.dur === "-1" || it.dur === null || it.dur === "") ? "-" : (it.dur + "s");
				h += '<td>' + esc(dur) + '</td>'
					+ '<td' + (lc ? ' style="background:' + lc + '"' : '') + '>' + Number(it.loss).toFixed(0) + '%</td>'
					+ '<td' + (bc ? ' style="background:' + bc + '"' : '') + '>' + Number(it.ber).toFixed(1) + '%</td>';
			}
			h += '</tr>';
		}
		return h + '</table>';
	}

	/* ---------------- 最新通话卡片（支持 DMR 双时隙） ---------------- */
	function statHtml(lh) {
		var h = "";
		if (lh.tx) {
			h += '<span class="k">时长</span><b>' + esc(lh.elapsed == null ? "?" : lh.elapsed) + 's</b>'
				+ '<em class="tx">发射中</em>';
			return h;
		}
		var d = (lh.dur === "-1" || !lh.dur) ? "-" : (lh.dur + "s");
		var bc = berColor(lh.ber);
		h += '<span class="k">时长</span><b>' + esc(d) + '</b>'
			+ '<span class="k">丢包</span><b>' + Number(lh.loss).toFixed(1) + '%</b>'
			+ '<span class="k">BER</span><b' + (bc ? ' style="color:' + bc + '"' : '') + '>'
			+ Number(lh.ber).toFixed(1) + '%</b>';
		return h;
	}

	function boardPanel(lh, tag, big) {
		var cls = "board-panel" + (big ? " single" : "") + (lh && lh.tx ? " is-tx" : "");
		if (!lh) {
			return '<div class="' + cls + ' is-empty">'
				+ (tag ? '<div class="bp-top"><span class="bp-tag">' + tag + '</span></div>' : '')
				+ '<div class="bp-call dim">—</div>'
				+ '<div class="bp-foot"><span class="k">空闲</span></div>'
				+ '</div>';
		}
		var mode = String(lh.mode || "").replace(/^DMR\s*/, "DMR ");
		return '<div class="' + cls + '">'
			+ '<div class="bp-top">'
			+ (tag ? '<span class="bp-tag">' + tag + '</span>' : '')
			+ '<span class="bp-mode">' + esc(mode) + '</span>'
			+ '<span class="bp-src">' + esc(lh.src) + '</span>'
			+ '</div>'
			+ '<div class="bp-call">' + esc(lh.call) + '</div>'
			+ '<div class="bp-name">' + esc(lh.name || "_")
			+ (lh.country ? ' <span>' + esc(lh.country) + '</span>' : '') + '</div>'
			+ '<div class="bp-foot">'
			+ '<span class="q"><span class="k">目标</span><b>' + esc(lh.target) + '</b></span>'
			+ '<span class="q">' + statHtml(lh) + '</span>'
			+ '</div>'
			+ '</div>';
	}

	function renderLatest(d) {
		var lh = d && d.latest;
		var s1 = d && d.slot1, s2 = d && d.slot2;

		var hose = "";
		var isDmr = (lh && lh.mode && lh.mode.indexOf("DMR") === 0) || s1 || s2;
		if (isDmr) {
			var t = s1 || s2 || lh || {};
			var tg = parseInt(String(t.target).replace(/^TG\s*/, ""), 10);
			if (tg && tg > 90) {
				hose = '<a href="https://hose.brandmeister.network" target="_blank" class="ext">Hoseline</a>';
			}
		}

		var head = '<div class="board-head">'
			+ '<a href="livecall.html" target="_blank" class="ext">&lsaquo; 大屏实时</a>'
			+ (isDmr ? '<span class="board-title">DMR 双时隙</span>' : '')
			+ '<span class="spacer"></span>'
			+ hose
			+ '</div>';

		var body;
		if (isDmr) {
			body = '<div class="board-body dual">'
				+ boardPanel(s1, "时隙 1", false)
				+ boardPanel(s2, "时隙 2", false)
				+ '</div>';
		} else {
			if (!lh) return '<div class="board-head"><a href="livecall.html" target="_blank" class="ext">&lsaquo; 大屏实时</a></div>'
				+ '<div class="board-body"><p class="empty">等待通联…</p></div>';
			body = '<div class="board-body">' + boardPanel(lh, "", true) + '</div>';
		}

		return head + body;
	}

	/* ---------------- 仪表盘 ---------------- */
	function pollDashboard() {
		getJson("action=dashboard", function (d) {
			if (!d || !d.status) {
				$("lh").innerHTML = '<p class="empty">后端无响应（检查 lua 是否已安装）</p>';
				return;
			}
			var st = d.status;
			$("brand").textContent = st.hostname || "MMDVM";
			document.title = (st.hostname || "MMDVM") + " - 面板";
			$("stat-host").textContent = st.hostname || "";
			$("stat-uptime").textContent = st.uptime ? "运行 " + st.uptime : "";
			$("stat-version").textContent = st.version || "";

			var chips = "";
			(st.modes || []).forEach(function (m) {
				chips += '<span class="chip ' + (m.on ? "on" : "off") + '">' + esc(m.name) + '</span>';
			});
			$("chips").innerHTML = chips;

			$("latest").innerHTML = renderLatest(d);
			$("lh").innerHTML = renderTable(d.lastheard, { limit: 20 });
			$("rf").innerHTML = renderTable(d.lastheard, { onlyRf: true, limit: 20 });
			$("lh-full").innerHTML = renderTable(d.lastheard);
			$("lh-updated").textContent = "更新于 " + new Date().toLocaleTimeString();

			if (d.pocsag && d.pocsag.length) {
				$("pocsag-wrap").style.display = "";
				var h = '<table><tr><th class="auto-display">时间</th><th>时隙</th><th>目标</th><th>内容</th></tr>';
				d.pocsag.forEach(function (p) {
					h += '<tr><td class="auto-display">' + esc(p.time) + '</td><td>' + esc(p.slot) + '</td>'
						+ '<td>' + esc(p.target) + '</td><td style="text-align:left">' + esc(p.message) + '</td></tr>';
				});
				$("lp").innerHTML = h + '</table>';
			} else {
				$("pocsag-wrap").style.display = "none";
			}

			if (st.services && st.services.length) {
				$("svc-wrap").style.display = "";
				var s = '<table><tr><th>服务</th><th>状态</th></tr>';
				st.services.forEach(function (v) {
					s += '<tr><td>' + esc(v.name) + '</td><td style="background:'
						+ (v.state === "running" ? "#1d1" : "#f33") + '">'
						+ (v.state === "running" ? "运行中" : "已停止") + '</td></tr>';
				});
				$("svc").innerHTML = s + '</table>';
			} else {
				$("svc-wrap").style.display = "none";
			}
		});
	}

	/* ---------------- 日志 ---------------- */
	var logState = { pos: 1, type: "host", timer: null };

	function logReset() {
		logState.pos = 1;
		$("livelog").value = "";
	}

	function logPoll() {
		if ($("log-pause").checked) return;
		var type = logState.type;

		apiGet("action=log&type=" + encodeURIComponent(type) + "&pos=" + logState.pos, function (t) {
			if (t === null || t === "") return;
			var view = $("livelog");
			view.value += t;
			var add = t.split("\n").length - (t.charAt(t.length - 1) === "\n" ? 1 : 0);
			logState.pos += add;
			$("log-info").textContent = "已读取 " + (logState.pos - 1) + " 行";

			// 限制缓存长度，防止长时间运行占用内存
			if (view.value.length > 400000) {
				view.value = view.value.slice(-200000);
			}
			if ($("log-scroll").checked) view.scrollTop = view.scrollHeight;
		});
	}

	/* ---------------- Tab 切换 ---------------- */
	function showTab(name) {
		["dashboard", "lastheard", "log"].forEach(function (t) {
			var sec = $("page-" + t);
			if (sec) sec.style.display = (t === name ? "" : "none");
		});
		var lis = document.querySelectorAll("#topmenu li[data-tab]");
		for (var i = 0; i < lis.length; i++) {
			lis[i].className = (lis[i].getAttribute("data-tab") === name) ? "active" : "";
		}
		if (name === "log" && !logState.timer) {
			logReset();
			logPoll();
			logState.timer = setInterval(logPoll, 3000);
		}
	}

	function route() {
		var h = (location.hash || "#dashboard").replace("#", "");
		if (["dashboard", "lastheard", "log"].indexOf(h) < 0) h = "dashboard";
		showTab(h);
	}

	/* ---------------- 启动 ---------------- */
	function boot() {
		route();
		window.addEventListener("hashchange", route);

		$("log-type").addEventListener("change", function () {
			logState.type = this.value;
			logReset();
			if (logState.timer) logPoll();
		});
		$("log-clear").addEventListener("click", function () {
			$("livelog").value = "";
		});

		pollDashboard();
		setInterval(pollDashboard, 1500);
	}

	if (document.readyState === "loading") {
		document.addEventListener("DOMContentLoaded", boot);
	} else {
		boot();
	}
})();
