/* NSS 硬件加速开关 */
'use strict';
'require view';
'require form';
'require fs';
'require uci';
'require rpc';
'require ui';
'require poll';

var ECM_INIT = 'qca-nss-ecm';

var callInitAction = rpc.declare({
	object: 'luci',
	method: 'setInitAction',
	params: [ 'name', 'action' ],
	expect: { result: false }
});

function rdfile(path) {
	return L.resolveDefault(fs.read(path), null);
}

function readState() {
	return Promise.all([
		rdfile('/sys/module/ecm/refcnt'),
		rdfile('/sys/kernel/debug/ecm/ecm_db/connection_count')
	]).then(function(r) {
		return {
			loaded: (r[0] != null),
			conn: (r[1] != null) ? String(r[1]).trim() : null
		};
	});
}

function statusHtml(st) {
	if (st.loaded)
		return '<em><span style="color:green"><strong>\u8fd0\u884c\u4e2d</strong></span></em>' +
			((st.conn != null && st.conn !== '') ? ' \u00b7 \u52a0\u901f\u8fde\u63a5 <strong>' + st.conn + '</strong> \u6761' : '') +
			' \u00b7 ecm \u6a21\u5757\u5df2\u52a0\u8f7d';
	return '<em><span style="color:#999"><strong>\u5df2\u505c\u6b62</strong></span></em>' +
		' \u00b7 \u5168\u90e8\u6d41\u91cf\u8d70 Linux \u534f\u8bae\u6808\u8f6f\u4ef6\u8f6c\u53d1';
}

return view.extend({
	load: function() {
		return Promise.all([
			uci.load('ecm'),
			readState()
		]);
	},

	render: function(data) {
		var st = data[1] || { loaded: false, conn: null };

		var m = new form.Map('ecm', '\u786c\u4ef6\u52a0\u901f',
			'NSS \u786c\u4ef6\u52a0\u901f\u7531 ECM\uff08Enhanced Connection Manager\uff09\u63d0\u4f9b\uff1a' +
			'\u5df2\u5efa\u7acb\u7684\u8fde\u63a5\u88ab\u5378\u8f7d\u5230 NSS \u534f\u5904\u7406\u5668\uff0cCPU \u53ea\u5904\u7406\u9996\u5305\u3002' +
			'\u5173\u95ed\u540e\u5168\u90e8\u6d41\u91cf\u56de\u5230 Linux \u534f\u8bae\u6808\u8f6f\u4ef6\u8f6c\u53d1\u3002');

		var sb = m.section(form.TypedSection);
		sb.anonymous = true;
		sb.render = function() {
			poll.add(function() {
				return readState().then(function(s) {
					var node = document.getElementById('nss_accel_status');
					if (node != null)
						node.innerHTML = statusHtml(s);
				});
			});
			return E('div', { 'class': 'cbi-section', 'id': 'status_bar' }, [
				E('p', { 'id': 'nss_accel_status' }, statusHtml(st))
			]);
		};

		var s = m.section(form.NamedSection, 'general', 'ecm', '\u52a0\u901f\u5f00\u5173');

		var o = s.option(form.Flag, 'enable', '\u542f\u7528 NSS \u786c\u4ef6\u52a0\u901f');
		o.default = '1';
		o.rmempty = false;
		o.description = '\u53d6\u6d88\u52fe\u9009\u5e76\u70b9\u300c\u4fdd\u5b58\u5e76\u5e94\u7528\u300d\u4f1a\u505c\u6b62\u5e76\u7981\u7528 qca-nss-ecm\uff08\u5378\u8f7d ecm \u6a21\u5757\uff09\uff1b' +
			'\u91cd\u65b0\u52fe\u9009\u5219\u91cd\u542f\u5e76\u6062\u590d\u5f00\u673a\u81ea\u542f\u3002';

		var s2 = m.section(form.NamedSection, 'general', 'ecm', '\u9ad8\u7ea7\u9009\u9879');
		s2.description = '\u4fdd\u5b58\u540e\u4f1a\u91cd\u542f ECM \u751f\u6548\u3002\u9664\u975e\u6392\u67e5\u95ee\u9898\uff0c\u4e0d\u5efa\u8bae\u6539\u52a8\u3002';

		o = s2.option(form.Flag, 'disable_offloads', '\u7981\u7528\u6240\u6709\u5378\u8f7d');
		o.default = '0'; o.rmempty = false;
		o.description = '\u52fe\u9009\u540e ECM \u4e0d\u518d\u5378\u8f7d\u4efb\u4f55\u8fde\u63a5\uff0c\u6392\u67e5\u65f6\u7528\u3002';

		o = s2.option(form.Flag, 'disable_flow_control', '\u7981\u7528\u6d41\u63a7');
		o.default = '0'; o.rmempty = false;
		o.description = '\u5173\u6389 NSS \u7684\u6d41\u91cf\u63a7\u5236\u3002';

		o = s2.option(form.Flag, 'disable_interrupt_moderation', '\u7981\u7528\u4e2d\u65ad\u5408\u5e76');
		o.default = '0'; o.rmempty = false;
		o.description = '\u5173\u6389\u540e\u5ef6\u8fdf\u66f4\u4f4e\u4f46 CPU \u4e2d\u65ad\u66f4\u591a\u3002';

		o = s2.option(form.Flag, 'disable_gro', '\u7981\u7528 GRO');
		o.default = '0'; o.rmempty = false;
		o.description = '\u786c\u4ef6 GRO \u5f00\u5173\uff0c\u5173\u95ed\u4f1a\u964d\u4f4e\u541e\u5410\u3002';

		o = s2.option(form.Flag, 'disable_gro_list', 'GRO \u767d\u540d\u5355\u6a21\u5f0f');
		o.default = '1'; o.rmempty = false;
		o.description = '\u9ed8\u8ba4\u5f00\u542f\uff0c\u53ea\u5bf9\u767d\u540d\u5355\u91cc\u7684\u63a5\u53e3\u505a GRO\u3002';

		var s3 = m.section(form.NamedSection, 'general', 'ecm', '\u6ce8\u610f');
		var nt = s3.option(form.DummyValue, '_notes', '\u4e8b\u9879');
		nt.rawhtml = true;
		nt.cfgvalue = function() {
			return '<span style="color:#777;line-height:1.8">' +
				'\u4e0d\u8981\u5f00\u542f\u9632\u706b\u5899\u91cc\u7684\u8f6f\u4ef6/\u786c\u4ef6\u6d41\u91cf\u5206\u8f7d\uff08flow offloading\uff09\uff0c\u4e0e NSS \u51b2\u7a81\u3002<br />' +
				'\u4e0d\u8981\u4f7f\u7528 config bridge-vlan\uff0cNSS \u65e0\u7ebf\u5378\u8f7d\u4e0d\u652f\u6301\u3002<br />' +
				'\u72b6\u6001\u6bcf 5 \u79d2\u81ea\u52a8\u5237\u65b0\u3002' +
				'</span>';
		};

		return m.render();
	},

	handleSaveApply: function(ev, mode) {
		return Promise.resolve(this.handleSave(ev)).then(function() {
			return ui.changes.apply(mode == '0');
		}).then(function() {
			var want = (uci.get('ecm', 'general', 'enable') != '0');
			return callInitAction(ECM_INIT, want ? 'restart' : 'stop').then(function(r) {
				if (r != true)
					throw new Error('\u91cd\u542f qca-nss-ecm \u5931\u8d25');
				return callInitAction(ECM_INIT, want ? 'enable' : 'disable');
			}).then(function(r) {
				if (r != true)
					throw new Error('\u8bbe\u7f6e\u5f00\u673a\u81ea\u542f\u5931\u8d25');
				return want;
			});
		}).then(function(want) {
			ui.addNotification(null, E('p', {},
				want ? '\u5df2\u542f\u7528 NSS \u786c\u4ef6\u52a0\u901f' : '\u5df2\u5173\u95ed NSS \u786c\u4ef6\u52a0\u901f\uff0c\u6d41\u91cf\u6539\u8d70\u8f6f\u4ef6\u8f6c\u53d1'
			), 'info');
			return readState().then(function(s) {
				var node = document.getElementById('nss_accel_status');
				if (node != null)
					node.innerHTML = statusHtml(s);
			});
		}).catch(function(err) {
			ui.addNotification(null, E('p', {}, '\u64cd\u4f5c\u5931\u8d25\uff1a' + (err && err.message ? err.message : err)), 'error');
		});
	}
});
