'use strict';
'require baseclass';
'require rpc';

var callThermal = rpc.declare({
	object: 'luci.vantage',
	method: 'thermal',
	expect: { zones: [] }
});

function vals(zones, re) {
	var out = [];
	for (var i = 0; i < zones.length; i++) {
		var z = zones[i];
		if (!z || typeof z.temp !== 'number' || !re.test(z.type || ''))
			continue;
		var c = z.temp / 1000;
		if (c >= -40 && c <= 150)
			out.push(c);
	}
	return out;
}

function chip(label, list) {
	if (!list.length)
		return null;
	var max = Math.max.apply(null, list);
	var color = max >= 75 ? '#d9534f' : (max >= 60 ? '#e8a33d' : '#3f9b3f');
	return E('span', { style: 'margin-right:1.6em;white-space:nowrap' }, [
		E('strong', {}, label + ': '),
		E('span', { style: 'color:' + color + ';font-variant-numeric:tabular-nums' },
			list.sort(function(a, b) { return a - b; })
			    .map(function(v) { return v.toFixed(1) + '\u00b0C'; }).join(' '))
	]);
}

return baseclass.extend({
	title: '\u6e29\u5ea6',

	load: function() {
		return L.resolveDefault(callThermal(), { zones: [] }).then(function(r) {
			return (r && Array.isArray(r.zones)) ? r.zones : [];
		});
	},

	render: function(zones) {
		if (!Array.isArray(zones) || !zones.length)
			return E('em', {}, '\u672a\u627e\u5230\u6e29\u5ea6\u4f20\u611f\u5668\u3002');

		var cpu = vals(zones, /^cpu\d+-thermal$/).concat(vals(zones, /^cluster-thermal$/));
		var w5  = vals(zones, /^wcss-phya\d+-thermal$/);
		var w24 = vals(zones, /^wcss-phyb\d+-thermal$/);
		var nss = vals(zones, /^nss.*-thermal$/);

		var line = E('div', { style: 'display:flex;flex-wrap:wrap;align-items:center;row-gap:.4em' });
		var parts = [
			chip('CPU',  cpu.length ? [Math.max.apply(null, cpu)] : []),
			chip('5G',   w5),
			chip('2.4G', w24),
			chip('NSS',  nss.length ? [Math.max.apply(null, nss)] : [])
		];
		for (var i = 0; i < parts.length; i++)
			if (parts[i]) line.appendChild(parts[i]);

		return line;
	}
});
