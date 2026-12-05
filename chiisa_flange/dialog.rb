# encoding: UTF-8
# Dialog satu layar Chiisa Flange (UI::HtmlDialog).
#
# Semua angka tabel dikirim sebagai JSON supaya panel bisa menampilkan
# dimensi dan perkiraan massa sebelum tombol Generate ditekan.

require 'json'

module Chiisa
  module Flange
    class Dialog
      SPEC = {
        :dialog_title    => 'Chiisa Flange',
        :preferences_key => 'ChiisaFlangeDialog',
        :scrollable      => true,
        :resizable       => true,
        :width           => 430,
        :height          => 700
      }

      def initialize(values)
        @values = values || {}
        @dialog = nil
      end

      def html
        v = @values
        type = v['type'].to_s
        type = 'sop' unless %w[sop blff wnrf].include?(type)
        pn   = v['pn'].to_i == 16 ? 16 : 10
        bore = v['bore'].to_s == 'din' ? 'din' : 'iso'
        seg  = (v['seg'] || DEFAULT_SEG).to_i
        seg  = DEFAULT_SEG unless seg >= 12 && seg <= 96

        t = HTML.dup
        t = t.gsub('__DB__')    { JSON.generate(Data.js_data) }
        t = t.gsub('__TYPE__')  { type }
        t = t.gsub('__PN__')    { pn.to_s }
        t = t.gsub('__BORE__')  { bore }
        t = t.gsub('__SEG__')   { seg.to_s }
        t = t.gsub('__DN__')    { v['dn'].to_i.to_s }
        t = t.gsub('__DENS__')  { DENSITY.to_s }
        t = t.gsub('__SRC__')   { Data::SOURCE }
        t
      end

      def show
        if @dialog && @dialog.visible?
          @dialog.bring_to_front
          return @dialog
        end

        @dialog = UI::HtmlDialog.new(SPEC)
        @dialog.set_html(html)

        @dialog.add_action_callback('generate') { |_ctx, payload| handle_generate(payload) }

        begin
          @dialog.center
        rescue StandardError
          nil
        end

        @dialog.show
        @dialog
      end

      def handle_generate(payload)
        req = begin
                JSON.parse(payload.to_s)
              rescue StandardError
                nil
              end

        if req.nil?
          say('gagal membaca setelan')
          return
        end

        res = Flange.generate(
          :type => req['type'].to_s, :pn => req['pn'].to_i,
          :dn => req['dn'].to_i, :bore => req['bore'].to_s,
          :seg => req['seg'].to_i,
          :holes => (req.key?('holes') ? (req['holes'].to_i != 0) : true),
          :bore_hole => (req.key?('borehole') ? (req['borehole'].to_i != 0) : false)
        )

        if res.nil?
          say('gagal - lihat pesan error')
          return
        end

        msg = format('jadi: %s | %s kg', res[:label], Flange.fmt(res[:mass_kg], 2))
        msg += ' | ' + res[:notes].join(' | ') unless res[:notes].empty?
        say(msg)
      end

      def say(text)
        d = @dialog
        return if d.nil?
        begin
          d.execute_script('window.onStatus(' + JSON.generate(text.to_s) + ')')
        rescue StandardError
          nil
        end
      end

      HTML = <<-HTML
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<style>
  * { box-sizing: border-box; }
  body { font-family: "Segoe UI", Arial, sans-serif; background:#1e1f24;
         color:#e8e8ea; margin:0; padding:12px 14px 16px; font-size:13px; }
  h1 { font-size:15px; margin:0 0 8px; color:#ff8fb1; letter-spacing:.3px; }
  .tabs { display:flex; gap:6px; margin-bottom:10px; }
  .tab { flex:1; padding:7px 0; border:1px solid #3d404a; border-radius:6px;
         background:#25272e; color:#9fa2ac; font-size:12px; cursor:pointer;
         font-weight:600; letter-spacing:.3px; }
  .tab.on { background:#ff8fb1; border-color:#ff8fb1; color:#20141a; }
  .seg2 { display:flex; gap:6px; margin-bottom:4px; }
  .seg2 button { flex:1; padding:6px 0; border:1px solid #3d404a; border-radius:6px;
                 background:#25272e; color:#9fa2ac; font-size:12px; cursor:pointer; }
  .seg2 button.on { background:#87b7ff; border-color:#87b7ff; color:#12181f;
                    font-weight:700; }
  label { display:block; margin:8px 0 3px; color:#b9bbc4; font-size:11px;
          text-transform:uppercase; letter-spacing:.4px; }
  input[type=number], select {
    width:100%; background:#2a2c33; color:#e8e8ea; border:1px solid #3d404a;
    border-radius:5px; padding:6px 8px; font-size:13px; }
  select:focus { outline:none; border-color:#ff8fb1; }
  select:disabled { color:#6b6e77; background:#24262c; border-color:#33363e; }
  .opt { display:flex; align-items:center; justify-content:space-between;
         gap:10px; margin-top:9px; }
  .otxt b { display:block; font-size:12px; color:#e8e8ea; font-weight:600; }
  .otxt span { display:block; font-size:10.5px; color:#8d909a; margin-top:1px; }
  .sw { min-width:54px; padding:5px 0; border-radius:12px; border:none;
        font-size:11px; font-weight:700; cursor:pointer; letter-spacing:.5px; }
  .sw.on { background:#7ee2a8; color:#10281a; }
  .sw.off { background:#3a3d46; color:#9fa2ac; }
  .hint { font-size:10.5px; color:#6f727b; line-height:1.45; margin-top:5px; }
  .row { display:flex; gap:10px; }
  .row > div { flex:1; }
  .box { border:1px solid #33363e; border-radius:6px; padding:2px 10px 10px;
         margin-top:10px; }
  .box .cap { font-size:10px; color:#7f828c; text-transform:uppercase;
              letter-spacing:.5px; margin:7px 0 -2px; }
  #readout { margin-top:12px; padding:9px 10px; background:#191a1f;
             border:1px solid #2f323a; border-radius:6px; font-size:11.5px;
             line-height:1.55; color:#b9bbc4; min-height:110px; }
  #readout b { color:#e8e8ea; font-weight:600; }
  .warn { color:#ffb46b; }
  .err { color:#ff7b7b; }
  .src { margin-top:8px; font-size:10px; color:#6f727b; line-height:1.4; }
  button.go { width:100%; margin-top:12px; padding:9px; border:none;
              border-radius:6px; background:#ff8fb1; color:#20141a;
              font-weight:700; font-size:13px; cursor:pointer;
              letter-spacing:.3px; }
  button.go:hover { background:#ffa6c1; }
  #status { margin-top:8px; font-size:11px; color:#7f828c; min-height:14px; }
</style>
</head>
<body>
  <h1>Chiisa Flange &mdash; DIN</h1>

  <div class="tabs">
    <button class="tab" id="t-sop">SOP</button>
    <button class="tab" id="t-blff">BLFF</button>
    <button class="tab" id="t-wnrf">WNRF</button>
  </div>

  <label>Tekanan nominal</label>
  <div class="seg2">
    <button id="p10">PN 10</button>
    <button id="p16">PN 16</button>
  </div>

  <div class="row">
    <div>
      <label>Nominal size (DN)</label>
      <select id="dn"></select>
    </div>
    <div>
      <label>Bore</label>
      <select id="bore">
        <option value="iso">ISO</option>
        <option value="din">DIN</option>
      </select>
    </div>
  </div>

  <div class="box">
    <div class="cap">Kerapatan</div>
    <label>Segmen keliling</label>
    <select id="seg">
      <option value="24">24 (ringan)</option>
      <option value="36">36 (normal)</option>
      <option value="48">48 (halus)</option>
      <option value="64">64 (sangat halus)</option>
    </select>
    <div class="opt">
      <div class="otxt"><b>Lubang baut</b><span id="holes-state"></span></div>
      <button class="sw on" id="sw-holes">ON</button>
    </div>
    <div class="opt" id="row-bore">
      <div class="otxt"><b>Bore tembus</b><span id="bore-state"></span></div>
      <button class="sw off" id="sw-bore">OFF</button>
    </div>
    <div class="hint" id="hint-bore">Bore tembus hanya untuk blind: pelat
      dilubangi sesuai DN, bukan pelat pejal.</div>
    <div class="hint">Lubang baut dipotong dengan boolean. Kalau SketchUp
      menolak, matikan tombolnya: flange tetap jadi, lubangnya bisa dibor
      manual.</div>
  </div>

  <div id="readout"></div>
  <div class="src">Sumber: __SRC__<br>Data katalog, bukan teks standar resmi.</div>

  <button class="go" id="go">Generate</button>
  <div id="status"></div>

<script>
  var DB = __DB__;
  var DENS = __DENS__;
  var type = '__TYPE__';
  var pn = __PN__;
  var bore = '__BORE__';
  var seg = __SEG__;
  var dnWant = '__DN__';
  var holes = true;      // potong lubang baut
  var boreHole = false;  // blind dilubangi tembus (opsional)

  function $(id) { return document.getElementById(id); }

  function fix(v, dec) {
    var m = Math.pow(10, dec);
    return (Math.round(v * m) / m).toString();
  }

  function rows() {
    var p = DB[String(pn)];
    return (p && p[type]) ? p[type] : [];
  }

  function findRow(dn) {
    var list = rows();
    for (var i = 0; i < list.length; i++) {
      if (list[i].dn === dn) return list[i];
    }
    return null;
  }

  // volume benda putar: Pappus, V = 2*pi*A*rc
  function profileVol(p) {
    var a = 0, cx = 0, n = p.length;
    for (var i = 0; i < n; i++) {
      var j = (i + 1) % n;
      var cr = p[i][0] * p[j][1] - p[j][0] * p[i][1];
      a += cr;
      cx += (p[i][0] + p[j][0]) * cr;
    }
    a = a / 2;
    if (Math.abs(a) < 1e-9) return 0;
    var r = cx / (6 * a);
    return Math.abs(2 * Math.PI * a * r);
  }

  function solidVol(r) {
    var b = r.b;
    if (type === 'blff') {
      var di = (bore === 'din' && r.d1_din) ? r.d1_din : r.d1_iso;
      var ro = Math.pow(r.D / 2, 2);
      var ri = boreHole ? Math.pow(di / 2, 2) : 0;
      return Math.PI * (ro - ri) * b;
    }
    var d1 = (bore === 'din' && r.d1_din) ? r.d1_din : r.d1_iso;
    var p;
    if (type === 'sop') {
      p = [[d1 / 2, 0], [r.D / 2, 0], [r.D / 2, b], [d1 / 2, b]];
    } else {
      var d3 = (bore === 'din' && r.d3_din) ? r.d3_din : r.d3_iso;
      p = [[d1 / 2, 0], [d1 / 2, r.h1], [d1 / 2 + r.s, r.h1],
           [d1 / 2 + r.s, r.h1 - r.h2], [d3 / 2, r.f + b],
           [r.D / 2, r.f + b], [r.D / 2, r.f], [r.d4 / 2, r.f],
           [r.d4 / 2, 0]];
    }
    return profileVol(p);
  }

  function holeVol(r) {
    return r.n * Math.PI * Math.pow(r.d2 / 2, 2) * r.b;
  }

  // Tombol ON/OFF dibuat manual: checkbox bawaan IE11 nyaris tidak kelihatan
  // bedanya antara tercentang dan tidak (ini yang bikin user bingung).
  function paintOpts(r) {
    var sh = $('sw-holes');
    sh.className = 'sw ' + (holes ? 'on' : 'off');
    sh.textContent = holes ? 'ON' : 'OFF';
    $('holes-state').textContent = holes
      ? (r ? (r.n + ' lubang dipotong') : 'dipotong')
      : 'TIDAK dipotong - flange tanpa lubang baut';

    var showBore = (type === 'blff');
    $('row-bore').style.display = showBore ? 'flex' : 'none';
    $('hint-bore').style.display = showBore ? 'block' : 'none';
    var sb = $('sw-bore');
    sb.className = 'sw ' + (boreHole ? 'on' : 'off');
    sb.textContent = boreHole ? 'ON' : 'OFF';
    $('bore-state').textContent = boreHole
      ? 'dilubangi sesuai DN'
      : 'pelat pejal (standar blind)';
  }

  function paint() {
    // tab & tombol
    ['sop', 'blff', 'wnrf'].forEach(function (k) {
      $('t-' + k).className = (k === type) ? 'tab on' : 'tab';
    });
    $('p10').className = (pn === 10) ? 'on' : '';
    $('p16').className = (pn === 16) ? 'on' : '';

    // daftar DN: pertahankan pilihan kalau masih ada
    var list = rows();
    var sel = $('dn');
    var keep = parseInt(dnWant, 10);
    sel.innerHTML = '';
    var found = false;
    list.forEach(function (r) {
      var o = document.createElement('option');
      o.value = r.dn;
      o.text = 'DN ' + r.dn;
      if (r.dn === keep) { o.selected = true; found = true; }
      sel.appendChild(o);
    });
    if (!found && list.length) { keep = list[0].dn; sel.value = keep; }
    dnWant = keep;

    $('bore').value = bore;
    $('bore').disabled = (type === 'blff');
    $('seg').value = String(seg);
    paintOpts(findRow(keep));

    var r = findRow(keep);
    var html = '';
    if (!r) {
      html = '<span class="err">data tidak ada</span>';
      $('readout').innerHTML = html;
      $('go').disabled = true;
      return;
    }

    var warn = (bore === 'din') ? (r.w_din || '') : (r.w_iso || '');
    var d1 = (bore === 'din' && r.d1_din) ? r.d1_din : r.d1_iso;

    html += '<b>D</b> ' + fix(r.D, 1) + ' mm &nbsp; ' +
            '<b>k</b> ' + fix(r.k, 1) + ' mm &nbsp; ' +
            '<b>b</b> ' + fix(r.b, 1) + ' mm<br>';
    if (type === 'blff') {
      html += boreHole
        ? '<b>bore d1</b> ' + fix(d1, 1) + ' mm (blind dilubangi)<br>'
        : '<b>tutup penuh</b> tanpa bore<br>';
    } else {
      html += '<b>bore d1</b> ' + fix(d1, 1) + ' mm (' + bore.toUpperCase() + ')<br>';
    }
    html += '<b>Baut</b> ' + r.n + ' &times; &oslash;' + fix(r.d2, 1) +
            ' mm, PCD ' + fix(r.k, 1) + ' mm<br>';

    if (type === 'wnrf') {
      var d3 = (bore === 'din' && r.d3_din) ? r.d3_din : r.d3_iso;
      html += '<b>Leher</b> &oslash;' + fix(d3, 1) + ' &rarr; &oslash;' +
              fix(d1 + 2 * r.s, 1) + ' mm, s ' + fix(r.s, 1) + ' mm<br>';
      html += '<b>h1</b> ' + fix(r.h1, 1) + ' mm &nbsp; <b>h2</b> ' +
              fix(r.h2, 1) + ' mm &nbsp; <b>r</b> ' + fix(r.r, 1) + ' mm<br>';
      html += '<b>Raised face</b> &oslash;' + fix(r.d4, 1) + ' &times; ' +
              fix(r.f, 1) + ' mm<br>';
    }

    var v = solidVol(r) - (holes ? holeVol(r) : 0);
    var massa = v / 1000 * DENS / 1000;
    html += '<b>Volume</b> ' + fix(v / 1000, 1) + ' cm3 &nbsp; ' +
            '<b>berat</b> ' + fix(massa, 2) + ' kg<br>';
    html += '<span style="color:#7f828c">berat = volume &times; ' + DENS +
            ' g/cm3, belum dipotong fillet</span>';

    if (!holes) html += '<div class="warn">Lubang baut dimatikan: hasilnya ' +
      'flange tanpa lubang baut.</div>';
    if (type === 'blff' && boreHole) html += '<div class="warn">Blind ini ' +
      'dilubangi tengah (bore tembus). Blind standar tidak berlubang.</div>';
    if (warn) html += '<div class="warn">' + warn + '</div>';
    $('readout').innerHTML = html;
    $('go').disabled = false;
  }

  ['sop', 'blff', 'wnrf'].forEach(function (k) {
    $('t-' + k).addEventListener('click', function () {
      type = k; dnWant = 0; paint();
    });
  });
  $('p10').addEventListener('click', function () { pn = 10; dnWant = 0; paint(); });
  $('p16').addEventListener('click', function () { pn = 16; dnWant = 0; paint(); });
  $('dn').addEventListener('change', function () {
    dnWant = parseInt($('dn').value, 10); paint();
  });
  $('bore').addEventListener('change', function () {
    bore = $('bore').value; paint();
  });
  $('seg').addEventListener('change', function () {
    seg = parseInt($('seg').value, 10);
  });
  $('sw-holes').addEventListener('click', function () {
    holes = !holes; paint();
  });
  $('sw-bore').addEventListener('click', function () {
    boreHole = !boreHole; paint();
  });

  $('go').addEventListener('click', function () {
    var payload = { type: type, pn: pn, dn: dnWant, bore: bore, seg: seg,
                    holes: holes ? 1 : 0, borehole: boreHole ? 1 : 0 };
    $('status').textContent = 'membuat...';
    sketchup.generate(JSON.stringify(payload));
  });

  window.onStatus = function (t) { $('status').textContent = t; };

  paint();
</script>
</body>
</html>
      HTML

      def self.show_dialog
        Flange.show_dialog
      end
    end
  end
end
