/*
 * The page of the guild logo converter (Azeroth Accord, GPL-3.0). The algorithm is in logo-core.js; this file reads the
 * image, keeps the choices, draws the previews as the addon draws them and shows the code. Nothing is sent anywhere.
 */
(function () {
	"use strict";
	var L = window.AccordLogo;
	var MAX_SIDE = 4096;
	var $ = function (id) { return document.getElementById(id); };
	var state = { pixels: null, w: 0, h: 0, result: null, code: "", run: 0 };
	var art = {};

	function loadArt(name) {
		return new Promise(function (resolve) {
			var img = new Image();
			img.onload = function () { resolve(img); };
			img.onerror = function () { resolve(null); };
			img.src = name + ".png";
		});
	}

	function option(name) {
		var el = document.querySelector("input[name=" + name + "]:checked");
		return el ? el.value : null;
	}

	function say(el, text, tone) {
		el.textContent = text;
		el.className = "small" + (tone ? " " + tone : "");
	}

	// The field image in one colour (the addon tints its field texture with the logo's edge colour).
	function tinted(img, rgb, size) {
		var c = document.createElement("canvas");
		c.width = c.height = size;
		var g = c.getContext("2d");
		g.drawImage(img, 0, 0, size, size);
		g.globalCompositeOperation = "source-in";
		g.fillStyle = "rgb(" + rgb.join(",") + ")";
		g.fillRect(0, 0, size, size);
		return c;
	}

	function draw(canvas, size, framed) {
		var g = canvas.getContext("2d");
		g.clearRect(0, 0, canvas.width, canvas.height);
		var r = state.result;
		if (art.field) {
			var edge = r ? L.edge(r.idx) : 0;
			var rgb = edge > 0 ? r.palette[edge - 1] : [40, 34, 54];
			g.drawImage(tinted(art.field, rgb, size), 0, 0);
		}
		if (r) {
			L.placed(r.idx, size).forEach(function (p) {
				var c = r.palette[p[4] - 1];
				g.fillStyle = "rgb(" + c[0] + "," + c[1] + "," + c[2] + ")";
				g.fillRect(p[0], p[1], p[2], p[3]);
			});
		}
		if (framed) {
			if (art.gloss) g.drawImage(art.gloss, 0, 0, size, size);
			if (art.frame) g.drawImage(art.frame, 0, 0, size, size);
		}
	}

	function redrawPreviews() {
		draw($("big"), 300, true);
		draw($("small"), 48, false);
	}

	function convert() {
		if (!state.pixels) { redrawPreviews(); return; }
		var run = ++state.run;
		var colors = +$("colors").value;
		var result;
		try {
			result = L.convert(L.sample(state.pixels, state.w, state.h, option("fit"), option("bg")), colors);
		} catch (e) {
			state.result = null;
			$("code").value = "";
			$("copy").disabled = true;
			say($("stats"), "This image is too detailed for the logo. Try fewer colours or a simpler image.", "err");
			redrawPreviews();
			return;
		}
		state.result = result;
		redrawPreviews();
		L.encode(result.idx, result.palette).then(function (code) {
			if (run !== state.run) return;
			state.code = code;
			$("code").value = code;
			$("copy").disabled = false;
			say($("copied"), "");
			var textures = L.rects(result.idx).length;
			var line = result.colors + " colours · " + textures + " textures · " + code.length + " characters.";
			if (result.simplified) line += " Simplified to stay within " + L.MAX_RECTS + " textures.";
			say($("stats"), line, "ok");
		}).catch(function () {
			if (run !== state.run) return;
			$("code").value = "";
			$("copy").disabled = true;
			say($("stats"), "The code would be too long. Try fewer colours.", "err");
		});
	}

	function readImage(file) {
		if (!file || !/^image\/(png|jpeg|webp)$/.test(file.type)) {
			say($("fileName"), "Choose a PNG, JPG or WebP image.", "err");
			return;
		}
		var url = URL.createObjectURL(file);
		var img = new Image();
		img.onload = function () {
			var w = img.naturalWidth, h = img.naturalHeight;
			URL.revokeObjectURL(url);
			if (!w || !h) { say($("fileName"), "This image could not be read.", "err"); return; }
			if (w > MAX_SIDE || h > MAX_SIDE) {
				say($("fileName"), "This image is larger than " + MAX_SIDE + " pixels on a side: make it smaller first.", "err");
				return;
			}
			var c = document.createElement("canvas");
			c.width = w; c.height = h;
			var g = c.getContext("2d");
			g.drawImage(img, 0, 0);
			state.pixels = g.getImageData(0, 0, w, h).data;
			state.w = w; state.h = h;
			say($("fileName"), (file.name || "Pasted image") + " · " + w + " × " + h + " px");
			convert();
		};
		img.onerror = function () {
			URL.revokeObjectURL(url);
			say($("fileName"), "This image could not be read.", "err");
		};
		img.src = url;
	}

	function copy() {
		if (!state.code) return;
		var done = function () { say($("copied"), "Copied. Paste it in Accord.", "ok"); };
		if (navigator.clipboard && navigator.clipboard.writeText) {
			navigator.clipboard.writeText(state.code).then(done, function () { fallback(); });
		} else fallback();
		function fallback() {
			var t = $("code");
			t.focus();
			t.select();
			try { if (document.execCommand("copy")) done(); else say($("copied"), "Press Ctrl+C to copy.", ""); }
			catch (e) { say($("copied"), "Press Ctrl+C to copy.", ""); }
		}
	}

	function wire() {
		var drop = $("drop"), file = $("file");
		drop.addEventListener("click", function () { file.click(); });
		drop.addEventListener("keydown", function (e) {
			if (e.key === "Enter" || e.key === " ") { e.preventDefault(); file.click(); }
		});
		file.addEventListener("change", function () { readImage(file.files[0]); file.value = ""; });
		["dragenter", "dragover"].forEach(function (n) {
			drop.addEventListener(n, function (e) { e.preventDefault(); drop.classList.add("over"); });
		});
		["dragleave", "drop"].forEach(function (n) {
			drop.addEventListener(n, function (e) { e.preventDefault(); drop.classList.remove("over"); });
		});
		drop.addEventListener("drop", function (e) {
			var f = e.dataTransfer && e.dataTransfer.files && e.dataTransfer.files[0];
			if (f) readImage(f);
		});
		document.addEventListener("paste", function (e) {
			var items = (e.clipboardData && e.clipboardData.items) || [];
			for (var i = 0; i < items.length; i++) {
				if (items[i].kind === "file" && /^image\//.test(items[i].type)) { readImage(items[i].getAsFile()); break; }
			}
		});
		Array.prototype.forEach.call(document.querySelectorAll("input[name=fit], input[name=bg]"), function (el) {
			el.addEventListener("change", convert);
		});
		$("colors").addEventListener("input", function () { $("colorsOut").value = $("colors").value; convert(); });
		$("copy").addEventListener("click", copy);
	}

	Promise.all([loadArt("emblem_field"), loadArt("emblem_gloss"), loadArt("emblem_frame")]).then(function (imgs) {
		art.field = imgs[0]; art.gloss = imgs[1]; art.frame = imgs[2];
		redrawPreviews();
	});
	wire();
})();
