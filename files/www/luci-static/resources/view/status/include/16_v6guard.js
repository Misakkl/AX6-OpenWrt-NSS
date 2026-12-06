'use strict';
'require baseclass';
'require fs';
'require ui';

var NOTICE = '/var/run/v6guard.notice';
var STATE  = '/var/run/v6guard.state';

return baseclass.extend({
	title: '代理与 IPv6',

	load: function() {
		return Promise.all([
			L.resolveDefault(fs.read(NOTICE), ''),
			L.resolveDefault(fs.stat(NOTICE), null),
			L.resolveDefault(fs.read(STATE), '')
		]);
	},

	render: function(res) {
		var notice = (res[0] || '').trim(),
		    st     = res[1],
		    state  = (res[2] || '').trim(),
		    now    = Date.now() / 1000;

		/* 只在提醒是新的（3 分钟内）时弹一次，同一标签页不重复弹 */
		if (notice && st && st.mtime && (now - st.mtime) < 180) {
			var seen = null;
			try { seen = sessionStorage.getItem('v6guard.seen'); } catch (e) {}
			if (seen !== String(st.mtime)) {
				try { sessionStorage.setItem('v6guard.seen', String(st.mtime)); } catch (e) {}
				ui.addNotification(null, E('p', { style: 'margin:0' }, notice), 'warning');
			}
		}

		if (state === 'off')
			return E('div', {}, [
				E('p', { style: 'margin:0' }, [
					E('strong', {}, 'IPv6 下放：'),
					E('span', { style: 'color:#d9534f' }, '已关闭'),
					E('span', { style: 'color:#888' },
						' — 代理运行中，避免客户端绕过代理直连')
				])
			]);

		if (state === 'on')
			return E('div', {}, [
				E('p', { style: 'margin:0' }, [
					E('strong', {}, 'IPv6 下放：'),
					E('span', { style: 'color:#3f9b3f' }, '已开启'),
					E('span', { style: 'color:#888' }, ' — RA / DHCPv6 / NDP 中继')
				])
			]);

		return E('div', {}, [
			E('p', { style: 'margin:0;color:#888' },
				'IPv6 下放状态未知（v6guard 未运行？）')
		]);
	}
});
