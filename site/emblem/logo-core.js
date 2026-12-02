/*
 * The custom guild logo code of Azeroth Accord (issue #401, SPEC-25 section 3.8). GPL-3.0.
 * The same algorithm as tools/logo_code.py, step by step and with the same numbers (the repository's reference); the
 * addon only decodes (AzerothAccord/Data/GuildLogo.lua). Nothing here sends anything anywhere: the image stays in the
 * browser. Works in a browser (window.AccordLogo) and in Node (module.exports), for the cross-check of the encoder.
 */
(function (root) {
	"use strict";

	var VERSION = 1, W = 48, H = 56, MAX_COLORS = 32, MAX_RECTS = 640, MAX_CODE = 4000;
	var PREFIX = "ACL1:", SAMPLES = 6;
	var BOX_W = 86, BOX_H = 116;                 // the shield box in the 128 px field texture
	var BOX = [21, 8, 86, 116];
	var CELL_W = BOX_W / W, CELL_H = BOX_H / H;
	var BACKGROUNDS = { black: [0, 0, 0], white: [255, 255, 255] };
	var INSET = [24, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 2, 2, 2, 2, 2, 2, 2,
		3, 3, 3, 4, 4, 4, 5, 6, 7, 8, 8, 9, 11, 11, 13, 14, 16, 17, 19, 21, 23, 24];

	function inside(x, y) { return INSET[y] <= x && x <= W - 1 - INSET[y]; }

	// pixels: RGBA bytes (ImageData.data), iw x ih. Returns grid[y][x] = [r, g, b] inside the shield, null outside.
	function sample(pixels, iw, ih, fit, bg) {
		var back = BACKGROUNDS[bg] || BACKGROUNDS.black;
		var br = back[0], bgc = back[1], bb = back[2];
		var k = fit === "contain" ? Math.min(BOX_W / iw, BOX_H / ih) : Math.max(BOX_W / iw, BOX_H / ih);
		var ox = (BOX_W - iw * k) / 2, oy = (BOX_H - ih * k) / 2;
		var n = SAMPLES * SAMPLES, grid = [];
		for (var cy = 0; cy < H; cy++) {
			var row = [];
			for (var cx = 0; cx < W; cx++) {
				if (!inside(cx, cy)) { row.push(null); continue; }
				var sr = 0, sg = 0, sb = 0;
				for (var j = 0; j < SAMPLES; j++) {
					var py = (cy + (j + 0.5) / SAMPLES) * CELL_H;
					var sy = Math.floor((py - oy) / k);
					for (var i = 0; i < SAMPLES; i++) {
						var px = (cx + (i + 0.5) / SAMPLES) * CELL_W;
						var sx = Math.floor((px - ox) / k);
						if (sx >= 0 && sx < iw && sy >= 0 && sy < ih) {
							var o = (sy * iw + sx) * 4, a = pixels[o + 3];
							sr += (pixels[o] * a + br * (255 - a)) / 255;
							sg += (pixels[o + 1] * a + bgc * (255 - a)) / 255;
							sb += (pixels[o + 2] * a + bb * (255 - a)) / 255;
						} else {
							sr += br; sg += bgc; sb += bb;
						}
					}
				}
				row.push([Math.floor(sr / n + 0.5), Math.floor(sg / n + 0.5), Math.floor(sb / n + 0.5)]);
			}
			grid.push(row);
		}
		return grid;
	}

	function lex(a, b) { return (a[0] - b[0]) || (a[1] - b[1]) || (a[2] - b[2]); }

	function spans(box) {
		var lo = [255, 255, 255], hi = [0, 0, 0];
		for (var i = 0; i < box.length; i++) {
			for (var c = 0; c < 3; c++) {
				if (box[i][c] < lo[c]) lo[c] = box[i][c];
				if (box[i][c] > hi[c]) hi[c] = box[i][c];
			}
		}
		return [hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]];
	}

	function medianCut(colors, k) {
		var boxes = [colors.slice().sort(lex)];
		while (boxes.length < k) {
			var best = -1, bestSpan = 0;
			for (var i = 0; i < boxes.length; i++) {
				var s = spans(boxes[i]), span = Math.max(s[0], s[1], s[2]);
				if (span > bestSpan) { best = i; bestSpan = span; }
			}
			if (best < 0) break;
			var sp = spans(boxes[best]), m = Math.max(sp[0], sp[1], sp[2]), ch = sp.indexOf(m);
			var box = boxes[best].slice().sort(function (a, b) { return (a[ch] - b[ch]) || lex(a, b); });
			var mid = Math.floor(box.length / 2);
			boxes.splice(best, 1, box.slice(0, mid), box.slice(mid));
		}
		return boxes.map(function (box) {
			var t = [0, 0, 0];
			for (var i = 0; i < box.length; i++) { t[0] += box[i][0]; t[1] += box[i][1]; t[2] += box[i][2]; }
			return [Math.floor(t[0] / box.length + 0.5), Math.floor(t[1] / box.length + 0.5), Math.floor(t[2] / box.length + 0.5)];
		});
	}

	function quantize(grid, k) {
		var colors = [];
		grid.forEach(function (row) { row.forEach(function (c) { if (c) colors.push(c); }); });
		var pal = medianCut(colors, k), order = {}, palette = [], idx = [];
		grid.forEach(function (row) {
			var out = [];
			row.forEach(function (c) {
				if (!c) { out.push(0); return; }
				var best = 0, bd = -1;
				for (var i = 0; i < pal.length; i++) {
					var p = pal[i], d = (c[0] - p[0]) * (c[0] - p[0]) + (c[1] - p[1]) * (c[1] - p[1]) + (c[2] - p[2]) * (c[2] - p[2]);
					if (bd < 0 || d < bd) { best = i; bd = d; }
				}
				if (!(best in order)) { palette.push(pal[best]); order[best] = palette.length; }
				out.push(order[best]);
			});
			idx.push(out);
		});
		return { idx: idx, palette: palette };
	}

	function despeckle(idx) {
		var out = idx.map(function (r) { return r.slice(); });
		for (var y = 0; y < H; y++) {
			var row = idx[y];
			for (var x = 1; x < W - 1; x++) {
				if (row[x] !== 0 && row[x - 1] !== 0 && row[x - 1] === row[x + 1] && row[x] !== row[x - 1]) out[y][x] = row[x - 1];
			}
		}
		return out;
	}

	function compact(idx, palette) {
		var order = {}, pal = [], out = idx.map(function (row) {
			return row.map(function (v) {
				if (v === 0) return 0;
				if (!(v in order)) { pal.push(palette[v - 1]); order[v] = pal.length; }
				return order[v];
			});
		});
		return { idx: out, palette: pal };
	}

	// The rectangles the addon draws: [x, y, w, h, index] (runs of a row joined with the same run below).
	function rects(idx) {
		var out = [], open = {};
		for (var y = 0; y < H; y++) {
			var row = idx[y], now = {}, x = 0;
			while (x < W) {
				var v = row[x];
				if (v === 0) { x++; continue; }
				var x1 = x;
				while (x1 + 1 < W && row[x1 + 1] === v) x1++;
				var key = x + ":" + x1 + ":" + v, r = open[key];
				if (r) r[3]++;
				else { r = [x, y, x1 - x + 1, 1, v]; out.push(r); }
				now[key] = r;
				x = x1 + 1;
			}
			open = now;
		}
		return out;
	}

	// The colour the field takes under a logo (Data/GuildLogo.lua): the index most used by the first and last cell of
	// each row (the lowest index on a tie).
	function edge(idx) {
		var count = {}, best = 0, most = 0;
		for (var y = 0; y < H; y++) {
			if (INSET[y] > W - 1 - INSET[y]) continue;
			[idx[y][INSET[y]], idx[y][W - 1 - INSET[y]]].forEach(function (v) { if (v) count[v] = (count[v] || 0) + 1; });
		}
		Object.keys(count).forEach(function (k) {
			var v = +k;
			if (count[k] > most || (count[k] === most && v < best)) { best = v; most = count[k]; }
		});
		return best;
	}

	// The 24 x 28 grid of the small sizes (Data/GuildLogo.lua halfCells): each 2 x 2 block takes the index most of its
	// cells have (the lowest on a tie), empty when fewer than two of its cells are inside the shield.
	function halfCells(idx) {
		var out = [];
		for (var by = 0; by < H / 2; by++) {
			var row = [];
			for (var bx = 0; bx < W / 2; bx++) {
				var count = {}, inside = 0;
				for (var dy = 0; dy < 2; dy++) for (var dx = 0; dx < 2; dx++) {
					var v = idx[2 * by + dy][2 * bx + dx];
					if (v !== 0) { inside++; count[v] = (count[v] || 0) + 1; }
				}
				var best = 0, most = 0;
				if (inside >= 2) Object.keys(count).forEach(function (k) {
					var v = +k;
					if (count[k] > most || (count[k] === most && v < best)) { best = v; most = count[k]; }
				});
				row.push(best);
			}
			out.push(row);
		}
		return out;
	}

	// The rectangles of a grid of any size (rects() for 48 x 56, the same walk for 24 x 28).
	function rectsOf(idx) {
		var out = [], open = {}, w = idx[0].length;
		for (var y = 0; y < idx.length; y++) {
			var row = idx[y], now = {}, x = 0;
			while (x < w) {
				var v = row[x];
				if (v === 0) { x++; continue; }
				var x1 = x;
				while (x1 + 1 < w && row[x1 + 1] === v) x1++;
				var key = x + ":" + x1 + ":" + v, r = open[key];
				if (r) r[3]++;
				else { r = [x, y, x1 - x + 1, 1, v]; out.push(r); }
				now[key] = r;
				x = x1 + 1;
			}
			open = now;
		}
		return out;
	}

	// The pixels the addon draws for an emblem `size` px square (Data/GuildLogo.lua Placed): [x, y, w, h, index].
	function placed(idx, size) {
		var small = size < 64, grid = small ? halfCells(idx) : idx;
		var cols = small ? W / 2 : W, rows = small ? H / 2 : H;
		var bx = size * 21 / 128, by = size * 8 / 128, cw = size * 86 / 128 / cols, ch = size * 116 / 128 / rows;
		var round = function (v) { return Math.floor(v + 0.5); };
		return rectsOf(grid).map(function (r) {
			var l = round(bx + r[0] * cw), rt = round(bx + (r[0] + r[2]) * cw);
			var t = round(by + r[1] * ch), b = round(by + (r[1] + r[3]) * ch);
			return [l, t, rt - l, b - t, r[4]];
		}).filter(function (r) { return r[2] > 0 && r[3] > 0; });
	}

	function convert(grid, colors) {
		colors = Math.max(2, Math.min(MAX_COLORS, Math.floor(colors || MAX_COLORS)));
		for (var k = colors; k >= 2; k--) {
			var q = quantize(grid, k);
			if (rects(q.idx).length <= MAX_RECTS) return { idx: q.idx, palette: q.palette, colors: q.palette.length, simplified: k < colors };
			var c = compact(despeckle(q.idx), q.palette);
			if (rects(c.idx).length <= MAX_RECTS) return { idx: c.idx, palette: c.palette, colors: c.palette.length, simplified: true };
		}
		throw new Error("too detailed");
	}

	function adler32(bytes, n) {
		var a = 1, b = 0;
		for (var i = 0; i < n; i++) { a = (a + bytes[i]) % 65521; b = (b + a) % 65521; }
		return b * 65536 + a;
	}

	function payload(idx, palette) {
		var out = [VERSION, W, H, palette.length];
		palette.forEach(function (c) { out.push(c[0], c[1], c[2]); });
		var flat = [];
		idx.forEach(function (row) { row.forEach(function (v) { flat.push(v); }); });
		var i = 0;
		while (i < flat.length) {
			var v = flat[i], n = 1;
			while (i + n < flat.length && flat[i + n] === v && n < 255) n++;
			out.push(v, n);
			i += n;
		}
		var s = adler32(out, out.length);
		out.push(Math.floor(s / 16777216) & 255, Math.floor(s / 65536) & 255, Math.floor(s / 256) & 255, s & 255);
		return new Uint8Array(out);
	}

	function toBase64(bytes) {
		if (typeof Buffer !== "undefined" && typeof window === "undefined") return Buffer.from(bytes).toString("base64");
		var s = "";
		for (var i = 0; i < bytes.length; i++) s += String.fromCharCode(bytes[i]);
		return btoa(s);
	}

	// zlib (RFC 1950): CompressionStream("deflate") in a browser, the zlib module in Node.
	function zlibCompress(bytes) {
		if (typeof CompressionStream === "undefined" && typeof require === "function") {
			return Promise.resolve(new Uint8Array(require("zlib").deflateSync(Buffer.from(bytes), { level: 9 })));
		}
		var stream = new Blob([bytes]).stream().pipeThrough(new CompressionStream("deflate"));
		return new Response(stream).arrayBuffer().then(function (buf) { return new Uint8Array(buf); });
	}

	function encode(idx, palette) {
		return zlibCompress(payload(idx, palette)).then(function (z) {
			var code = PREFIX + toBase64(z);
			if (code.length > MAX_CODE) throw new Error("too long");
			return code;
		});
	}

	var api = {
		VERSION: VERSION, W: W, H: H, MAX_COLORS: MAX_COLORS, MAX_RECTS: MAX_RECTS, MAX_CODE: MAX_CODE, PREFIX: PREFIX,
		BOX: BOX, INSET: INSET, inside: inside, sample: sample, medianCut: medianCut, quantize: quantize,
		despeckle: despeckle, compact: compact, rects: rects, edge: edge, convert: convert, adler32: adler32,
		halfCells: halfCells, placed: placed,
		payload: payload, encode: encode
	};
	if (typeof module !== "undefined" && module.exports) module.exports = api;
	else root.AccordLogo = api;
})(this);
