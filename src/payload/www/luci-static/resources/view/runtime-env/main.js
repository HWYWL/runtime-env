'use strict';
'require view';
'require fs';

var COMPS = [
	{ name: 'python', title: 'Python',        ver: '3.13.18',   size: '160 MB', desc: 'CPython 独立构建 + pip，已配阿里源' },
	{ name: 'nodejs', title: 'Node.js',       ver: '26.13.1',   size: '232 MB', desc: 'musl 原生构建 + npm，已配 npmmirror' },
	{ name: 'go',     title: 'Go',            ver: '1.27.4',    size: '277 MB', desc: 'GOPATH 与编译缓存落盘，已配 goproxy.cn' },
	{ name: 'rust',   title: 'Rust',          ver: 'stable',    size: '810 MB', desc: 'rustup + musl 工具链，自包含链接器' },
	{ name: 'zig',    title: 'Zig',           ver: '0.17.1',    size: '475 MB', desc: '自带 C 编译器，可替代 gcc' },
	{ name: 'java',   title: 'Java',          ver: '25 LTS',    size: '298 MB', desc: 'Temurin musl 构建（JDK 25 LTS）' }
];

return view.extend({

	state: {
		disks: [],
		status: null,
		path: '',
		poll: null
	},

	execJSON: function(cmd, args) {
		return fs.exec(cmd, args || []).then(function(res) {
			var out = (res && res.stdout) ? res.stdout.trim() : '';
			try {
				return JSON.parse(out);
			} catch (e) {
				return { ok: false, raw: out, error: '返回内容不是有效 JSON' };
			}
		}).catch(function(e) {
			return { ok: false, error: String(e && e.message ? e.message : e) };
		});
	},

	load: function() {
		return Promise.all([
			this.execJSON('/usr/libexec/runtime-env/detect.sh'),
			this.execJSON('/usr/libexec/runtime-env/status.sh'),
			this.execJSON('/usr/libexec/runtime-env/log.sh')
		]);
	},

	fmtGB: function(mb) {
		if (!mb) return '0';
		if (mb >= 1024) return (mb / 1024).toFixed(1) + ' GB';
		return mb + ' MB';
	},

	render: function(data) {
		var detect = data[0] || {}, status = data[1] || {}, log = data[2] || {};
		var self = this;
		this.state.disks = detect.disks || [];
		this.state.status = status;

		var disks = this.state.disks;
		var def = detect.current || detect.default || (disks.length ? disks[0].path : '');
		this.state.path = (def ? (def + '/dev-env') : '');

		var opts = disks.map(function(d) {
			var name = d.rootfs ? (_('系统分区') + ' ' + d.path) : d.path;
			var label = name + '  ·  可用 ' + self.fmtGB(d.avail_mb) + ' / ' + self.fmtGB(d.total_mb)
				+ ' (' + d.fstype + ')';
			if (d.recommended) label += '  ← 剩余最多';
			return E('option', { value: d.path, selected: (d.path === def) ? 'selected' : null }, label);
		});

		var rows = COMPS.map(function(c) {
			var st = (status.comps || []).find(function(x) { return x.name === c.name; }) || {};
			var tag = st.installed
				? E('span', { 'class': 're-badge re-ok' }, _('已安装') + ' ' + (st.version || ''))
				: E('span', { 'class': 're-badge' }, _('未安装'));
			return E('label', { 'class': 're-row', 'data-comp': c.name }, [
				E('input', { type: 'checkbox', checked: true, 'data-comp': c.name }),
				E('div', { 'class': 're-row-main' }, [
					E('div', { 'class': 're-row-title' }, [
						E('b', {}, c.title),
						E('span', { 'class': 're-ver' }, c.ver),
						tag
					]),
					E('div', { 'class': 're-desc' }, c.desc),
					E('div', { 'class': 're-size' }, _('占用约') + ' ' + c.size
						+ ((st.installed && st.size && st.size !== '0') ? '　·　' + _('当前') + ' ' + st.size : ''))
				]),
				E('button', {
					'class': 'btn cbi-button cbi-button-remove re-uninst',
					'data-comp': c.name,
					disabled: st.installed ? null : 'disabled'
				}, _('卸载'))
			]);
		});

		var root = E('div', { 'class': 're-page' }, [
			E('style', {}, this.css()),
			E('h2', {}, _('运行时环境增强')),
			E('p', { 'class': 're-intro' },
				_('把常用开发运行时安装到指定磁盘，自动完成镜像配置、缓存目录与 PATH 设置，安装过程无需人工干预。')),

			E('div', { 'class': 're-card' }, [
				E('div', { 'class': 're-card-title' }, _('安装位置')),
				E('select', { 'class': 'cbi-input-select', id: 're-disk' }, opts),
				E('div', { 'class': 're-hint', id: 're-target' },
					this.state.path ? (_('将安装到') + ' ' + this.state.path) : _('未检测到可用磁盘')),
				E('div', { 'class': 're-hint' },
					_('默认选择剩余空间最多的磁盘。每个运行时独占子目录，卸载应用时可保留。')),

				E('div', { 'class': 're-card-title', style: 'margin-top:16px' }, _('下载源（可选）')),
				E('input', {
					'class': 'cbi-input-text',
					id: 're-mirror',
					value: status.mirror || '',
					placeholder: 'https://gitee.com/用户名/仓库/releases/download/v1'
				}),
				E('div', { 'class': 're-hint' },
					_('留空则使用内置源并自动择优重试。填入镜像根地址（如自建 Gitee / NAS 仓库）后优先从该地址下载，SHA256 仍按内置值校验，校验不过会自动退回官方源。'))
			]),

			E('div', { 'class': 're-card' }, [
				E('div', { 'class': 're-card-title' }, _('选择运行时')),
				E('div', { 'class': 're-rows' }, rows)
			]),

			E('div', { 'class': 're-card' }, [
				E('div', { 'class': 're-card-title' }, _('已安装组件处理')),
				E('div', { 'class': 're-mode' }, [
					E('label', { 'class': 're-radio' }, [
						E('input', {
							type: 'radio', name: 're-mode', value: 'skip',
							checked: (status.mode === 'overwrite') ? null : 'checked'
						}),
						E('span', {}, _('跳过已安装（保留现有数据，推荐）'))
					]),
					E('label', { 'class': 're-radio' }, [
						E('input', {
							type: 'radio', name: 're-mode', value: 'overwrite',
							checked: (status.mode === 'overwrite') ? 'checked' : null
						}),
						E('span', {}, _('覆盖重装（删除旧目录后重新安装）'))
					])
				]),
				E('div', { 'class': 're-hint' },
					_('覆盖重装会先删除对应组件目录（Python 的 pip 包、Go 模块缓存、cargo 与 zig 缓存一并清空）再重新下载，仅对该组件生效。'))
			]),

			E('div', { 'class': 're-actions' }, [
				E('button', { 'class': 'btn cbi-button cbi-button-apply', id: 're-install' }, _('开始安装')),
				E('button', { 'class': 'btn cbi-button', id: 're-refresh' }, _('刷新状态')),
				E('span', { 'class': 're-hint', id: 're-msg' }, '')
			]),

			E('div', { 'class': 're-card', id: 're-logbox', style: log.text ? '' : 'display:none' }, [
				E('div', { 'class': 're-card-title' }, _('安装进度')),
				E('pre', { 'class': 're-log', id: 're-log' }, log.text || '')
			]),

			E('div', { 'class': 're-foot' }, [
				E('button', { 'class': 'btn cbi-button cbi-button-reset', id: 're-remove-app' }, _('移除本应用')),
				E('span', { 'class': 're-author' }, [
					E('a', {
						href: 'https://github.com/HWYWL/runtime-env',
						target: '_blank',
						rel: 'noreferrer'
					}, 'GitHub'),
					'　·　',
					_('作者') + ' 一叶秋枫　·　v1.0.7'
				])
			])
		]);

		window.setTimeout(function() {
			self.bind();
			if (log.running) {
				self.showLog(true);
				self.startPoll();
			}
		}, 0);

		return root;
	},

	css: function() {
		return [
			'.re-page{max-width:960px}',
			'.re-intro{opacity:.75;margin:-.4em 0 1em;line-height:1.6}',
			'.re-card{border:1px solid rgba(127,127,127,.28);border-radius:8px;padding:14px 16px;margin-bottom:14px}',
			'.re-card-title{font-weight:600;margin-bottom:10px}',
			'#re-disk{width:100%;max-width:100%}',
			'#re-mirror{width:100%;box-sizing:border-box}',
			'.re-page .re-card select,.re-page .re-card .cbi-input-select{width:100%!important;max-width:100%;box-sizing:border-box;display:block}',
			'.re-hint{opacity:.7;font-size:.92em;margin-top:6px;line-height:1.55}',
			'.re-row{display:flex;align-items:flex-start;gap:12px;padding:10px 4px;border-top:1px solid rgba(127,127,127,.15)}',
			'.re-row:first-child{border-top:0}',
			'.re-row-main{flex:1;min-width:0}',
			'.re-row-title{display:flex;align-items:center;gap:8px;flex-wrap:wrap}',
			'.re-ver{font-size:.86em;opacity:.7}',
			'.re-desc{font-size:.9em;opacity:.75;margin-top:3px}',
			'.re-size{font-size:.85em;opacity:.6;margin-top:2px}',
			'.re-badge{font-size:.76em;padding:1px 7px;border-radius:10px;background:rgba(127,127,127,.18)}',
			'.re-badge.re-ok{background:rgba(46,160,67,.18);color:#2ea043}',
			'.re-uninst{flex-shrink:0}',
			'.re-actions{display:flex;align-items:center;gap:10px;margin:4px 0 16px;flex-wrap:wrap}',
			'.re-mode{display:flex;gap:22px;flex-wrap:wrap;margin:2px 0 4px}',
			'.re-radio{display:flex;align-items:center;gap:7px;cursor:pointer}',
			'.re-radio input{margin:0}',
			'.re-log{max-height:340px;overflow:auto;font-size:.82em;line-height:1.5;white-space:pre-wrap;word-break:break-all;margin:0;padding:10px;border-radius:6px;background:rgba(127,127,127,.10)}',
			'.re-foot{display:flex;align-items:center;gap:12px;flex-wrap:wrap;margin-top:18px;padding-top:12px;border-top:1px dashed rgba(127,127,127,.25)}',
			'.re-author{margin-left:auto;font-size:.86em;opacity:.65}',
			'.re-author a{text-decoration:none}'
		].join('');
	},

	diskValue: function() {
		var el = document.getElementById('re-disk');
		return el ? el.value : '';
	},

	setMsg: function(txt, bad) {
		var el = document.getElementById('re-msg');
		if (!el) return;
		el.textContent = txt || '';
		el.style.color = bad ? '#d9534f' : '';
	},

	showLog: function(show) {
		var box = document.getElementById('re-logbox');
		if (box) box.style.display = show ? '' : 'none';
	},

	bind: function() {
		var self = this;

		var sel = document.getElementById('re-disk');
		if (sel) {
			sel.addEventListener('change', function() {
				var p = self.diskValue();
				self.state.path = p ? p + '/dev-env' : '';
				var t = document.getElementById('re-target');
				if (t) t.textContent = p ? (_('将安装到') + ' ' + self.state.path) : _('未检测到可用磁盘');
			});
		}

		var btn = document.getElementById('re-install');
		if (btn) btn.addEventListener('click', function() { self.doInstall(); });

		var rf = document.getElementById('re-refresh');
		if (rf) rf.addEventListener('click', function() { self.refresh(); });

		document.querySelectorAll('.re-uninst').forEach(function(b) {
			b.addEventListener('click', function(ev) {
				ev.preventDefault();
				ev.stopPropagation();
				self.doUninstall(b.getAttribute('data-comp'));
			});
		});

		var mi = document.getElementById('re-mirror');
		if (mi) {
			mi.addEventListener('change', function() { self.saveMirror(); });
			mi.addEventListener('blur', function() { self.saveMirror(); });
		}

		var rm = document.getElementById('re-remove-app');
		if (rm) rm.addEventListener('click', function() { self.doRemoveApp(); });
	},

	selected: function() {
		var out = [];
		document.querySelectorAll('input[type=checkbox][data-comp]').forEach(function(c) {
			if (c.checked) out.push(c.getAttribute('data-comp'));
		});
		return out;
	},

	mode: function() {
		var el = document.querySelector('input[name=re-mode]:checked');
		return el ? el.value : 'skip';
	},

	saveMirror: function() {
		var self = this;
		var el = document.getElementById('re-mirror');
		if (!el) return;
		var v = (el.value || '').trim();
		if (el.getAttribute('data-saved') === v) return;
		fs.exec('/usr/libexec/runtime-env/setmirror.sh', [v || 'clear']).then(function(res) {
			var r = {};
			try { r = JSON.parse((res.stdout || '').trim()); } catch (e) {}
			if (r.ok === false) {
				self.setMsg(r.msg || _('下载源保存失败'), true);
				return;
			}
			el.setAttribute('data-saved', v);
			self.setMsg(v ? (_('下载源已设为') + ' ' + r.mirror) : _('已恢复默认下载源（自动择优）'));
		}).catch(function(e) {
			self.setMsg(_('下载源保存失败：') + e, true);
		});
	},

	doInstall: function() {
		var self = this;
		var disk = this.diskValue();
		var comps = this.selected();

		if (!disk) return this.setMsg(_('请先选择安装磁盘'), true);
		if (!comps.length) return this.setMsg(_('请至少选择一个运行时'), true);

		var target = disk + '/dev-env';
		var mode = this.mode();
		var st = (this.state.status && this.state.status.comps) || [];
		if (mode === 'overwrite' && st.some(function(x) { return x.installed; })
			&& !window.confirm(_('覆盖重装会先删除所选已安装组件的目录（含缓存与 pip 包），然后重新下载安装。确定继续？')))
			return;
		var btn = document.getElementById('re-install');
		if (btn) btn.disabled = true;
		this.setMsg(_('正在启动安装任务…'));
		this.showLog(true);

		fs.exec('/usr/libexec/runtime-env/start.sh', [target, comps.join(','), mode]).then(function(res) {
			var r = {};
			try { r = JSON.parse((res.stdout || '').trim()); } catch (e) {}
			if (r.ok === false) {
				self.setMsg(r.msg || _('启动失败'), true);
				if (btn) btn.disabled = false;
				return;
			}
			self.setMsg(_('安装中，请勿关闭页面…'));
			self.startPoll();
		}).catch(function(e) {
			self.setMsg(_('启动失败：') + e, true);
			if (btn) btn.disabled = false;
		});
	},

	startPoll: function() {
		var self = this;
		if (this.state.poll) return;
		this.state.poll = window.setInterval(function() { self.pollOnce(); }, 2000);
	},

	stopPoll: function() {
		if (this.state.poll) {
			window.clearInterval(this.state.poll);
			this.state.poll = null;
		}
	},

	pollOnce: function() {
		var self = this;
		fs.exec('/usr/libexec/runtime-env/log.sh', []).then(function(res) {
			var out = (res.stdout || '').trim(), r;
			try { r = JSON.parse(out); } catch (e) { return; }
			var log = document.getElementById('re-log');
			if (log) {
				log.textContent = r.text || '';
				log.scrollTop = log.scrollHeight;
			}
			if (r.done) {
				self.stopPoll();
				var btn = document.getElementById('re-install');
				if (btn) btn.disabled = false;
				var m = /__RTENV_DONE__ rc=(\d+)/.exec(r.text || '');
				if (m && m[1] !== '0')
					self.setMsg(_('安装结束，但存在错误，请查看日志'), true);
				else
					self.setMsg(_('安装完成，重新登录 SSH 或执行 . /etc/profile.d/runtime-env.sh 生效'));
				self.refresh();
			} else if (!r.running) {
				self.stopPoll();
				var b2 = document.getElementById('re-install');
				if (b2) b2.disabled = false;
			}
		}).catch(function() { /* 忽略瞬时错误 */ });
	},

	refresh: function() {
		var self = this;
		return Promise.all([
			this.execJSON('/usr/libexec/runtime-env/detect.sh'),
			this.execJSON('/usr/libexec/runtime-env/status.sh')
		]).then(function(d) {
			var st = d[1] || {};
			COMPS.forEach(function(c) {
				var s = (st.comps || []).find(function(x) { return x.name === c.name; }) || {};
				var row = document.querySelector('.re-row[data-comp="' + c.name + '"]');
				if (!row) return;
				var badge = row.querySelector('.re-badge');
				if (badge) {
					badge.className = 're-badge' + (s.installed ? ' re-ok' : '');
					badge.textContent = s.installed ? (_('已安装') + ' ' + (s.version || '')) : _('未安装');
				}
				var btn = row.querySelector('.re-uninst');
				if (btn) btn.disabled = !s.installed;
			});
		}).catch(function() {});
	},

	doUninstall: function(comp) {
		var self = this;
		if (!window.confirm(_('确定卸载') + ' ' + comp + _(' 吗？该目录下的文件会被删除。'))) return;
		this.setMsg(_('正在卸载…'));
		fs.exec('/usr/libexec/runtime-env/uninstall.sh', [comp]).then(function() {
			self.setMsg(_('已卸载') + ' ' + comp);
			self.refresh();
		}).catch(function(e) { self.setMsg(_('卸载失败：') + e, true); });
	},

	doRemoveApp: function() {
		if (!window.confirm(_('这会移除应用界面与商店条目，已安装的运行时及其命令保持可用。如需彻底清除，请先逐个卸载运行时。继续？'))) return;
		fs.exec('/usr/libexec/runtime-env/remove-app.sh', []).then(function() {
			document.body.innerHTML = '<div style="padding:40px;font-size:16px">'
				+ _('应用已移除，请刷新页面。') + '</div>';
		});
	},

	handleSaveApply: null,
	handleSave: null,
	handleReset: null
});
