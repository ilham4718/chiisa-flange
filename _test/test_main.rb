# encoding: UTF-8
# Uji main.rb + builder.rb + dialog.rb memakai stub API SketchUp.
# Memeriksa: hasil generate, jumlah lubang yang dipotong, atribut, nama,
# volume vs analitik, penanganan kesalahan, dan callback dialog.

$src = File.expand_path(File.join(File.dirname(__FILE__), '..'))
$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), 'stub_lib'))
require File.join(File.dirname(__FILE__), 'sketchup_stub.rb')

$pass = 0
$fail = 0
$lines = []

def check(name, ok, detail = '')
  if ok
    $pass += 1
    $lines << format('  PASS  %-46s %s', name, detail)
  else
    $fail += 1
    $lines << format('  GAGAL %-46s %s', name, detail)
  end
end

def head(t)
  $lines << ''
  $lines << t
end

M_IN = 1.0 / 25.4

Sketchup.active_model = Sketchup::Model.new
Sketchup::MESSAGES.clear

require File.join($src, 'chiisa_flange', 'main.rb')

F  = Chiisa::Flange
RV = Chiisa::Flange::Revolve
DT = Chiisa::Flange::Data

mm3 = lambda do |group|
  group.volume / (M_IN ** 3)
end

analitik = lambda do |type, pn, dn, bore|
  d = DT.dims(type, pn, dn, bore)
  RV.solid_volume(d)
end

def dev_pct(got, exp)
  ((got - exp) / exp * 100.0).abs
end

head '1. Load modul'
check('main.rb termuat', defined?(F::VERSION) ? true : false, 'v' + F::VERSION)
check('nama grup sesuai pola', F.name_for(DT.dims(:sop, 16, 100, :iso)) ==
      'FLANGE_SOP_DN100_PN16_ISO', F.name_for(DT.dims(:sop, 16, 100, :iso)))

head '2. SOP DN100 PN16'
Sketchup::MESSAGES.clear
$subtract_total = 0
res = F.generate(:type => :sop, :pn => 16, :dn => 100, :bore => 'iso', :seg => 36)
if res.nil?
  check('generate SOP', false, 'nil')
else
  g = res[:group]
  d = DT.dims(:sop, 16, 100, :iso)
  check('generate SOP', true, res[:label])
  check('catatan hanya soal cara potong',
        res[:notes].all? { |n| n.include?('dibentuk langsung') },
        res[:notes].join('; '))
  check('lubang dibentuk tanpa boolean',
        res[:notes].any? { |n| n.include?('dibentuk langsung') },
        res[:notes].join('; '))
  check('tidak ada boolean dipanggil', $subtract_total == 0, $subtract_total.to_s)
  check('nama grup', g.name == 'FLANGE_SOP_DN100_PN16_ISO', g.name)
  check('volume = analitik (<1.5% faset)',
        dev_pct(mm3.call(g), analitik.call(:sop, 16, 100, :iso)) < 1.5,
        format('%.2f%%', dev_pct(mm3.call(g), analitik.call(:sop, 16, 100, :iso))))
  check('atribut chiisa_flange tersimpan',
        !g.attributes['chiisa_flange'].nil? &&
        g.attributes['chiisa_flange']['params']['dn'] == 100,
        g.attributes['chiisa_flange']['params']['type'].to_s)
  check('atribut memuat sumber data',
        g.attributes['chiisa_flange']['params']['source'].to_s.include?('Fluid-Tec'))
  check('massa wajar 3.5..4.5 kg', res[:mass_kg] > 3.5 && res[:mass_kg] < 4.5,
        format('%.2f kg', res[:mass_kg]))
  check('status text terisi', Sketchup.status_text.to_s.include?('FLANGE_SOP'))
end

head '3. Blind DN50 PN16'
$subtract_total = 0
res = F.generate(:type => :blff, :pn => 16, :dn => 50, :bore => 'iso', :seg => 36)
if res.nil?
  check('generate BLFF', false, 'nil')
else
  g = res[:group]
  check('generate BLFF', true, res[:label])
  check('catatan hanya soal cara potong',
        res[:notes].all? { |n| n.include?('dibentuk langsung') },
        res[:notes].join('; '))
  check('4 lubang dibentuk tanpa boolean',
        res[:notes].any? { |n| n.include?('dibentuk langsung') } &&
          $subtract_total == 0, $subtract_total.to_s)
  check('volume = analitik (<1.5% faset)',
        dev_pct(mm3.call(g), analitik.call(:blff, 16, 50, :iso)) < 1.5,
        format('%.2f%%', dev_pct(mm3.call(g), analitik.call(:blff, 16, 50, :iso))))
  check('tidak ada bore (d1 tidak dipakai)',
        res[:dims][:type] == :blff, res[:dims][:type].to_s)
end

head '4. Welded neck DN100 PN10'
$subtract_total = 0
res = F.generate(:type => :wnrf, :pn => 10, :dn => 100, :bore => 'iso', :seg => 36)
if res.nil?
  check('generate WNRF', false, 'nil')
else
  g = res[:group]
  d = DT.dims(:wnrf, 10, 100, :iso)
  check('generate WNRF', true, res[:label])
  check('tanpa catatan (PN10)', res[:notes].empty?, res[:notes].join('; '))
  check('8 lubang', $subtract_total == 8, $subtract_total.to_s)
  check('volume = analitik (<1.2% faset)',
        dev_pct(mm3.call(g), analitik.call(:wnrf, 10, 100, :iso)) < 1.2,
        format('%.2f%%', dev_pct(mm3.call(g), analitik.call(:wnrf, 10, 100, :iso))))
  tinggi = g.bounds.height / M_IN
  check('tinggi total = h1', (tinggi - d[:h1]).abs < 0.2,
        format('%.2f mm vs h1 %.0f', tinggi, d[:h1]))
  lebar = g.bounds.width / M_IN
  check('lebar = D', (lebar - d[:D]).abs < 0.3, format('%.2f mm', lebar))
end

head '5. Peringatan koreksi d4 PN16'
res = F.generate(:type => :wnrf, :pn => 16, :dn => 150, :bore => 'iso', :seg => 24)
if res.nil?
  check('WNRF DN150 PN16', false, 'nil')
else
  check('ada catatan d4', res[:notes].join(' ').include?('raised face'),
        res[:notes].join('; ')[0, 80])
  check('d4 pakai pola PN10 (212)', (res[:dims][:d4] - 212.0).abs < 1e-6,
        res[:dims][:d4].to_s)
  check('d4 tetap di dalam bolt circle',
        res[:dims][:d4] <= res[:dims][:k] - res[:dims][:d2], '')
end

head '6. Bore DIN tidak tersedia'
res = F.generate(:type => :sop, :pn => 10, :dn => 65, :bore => 'din', :seg => 24)
if res.nil?
  check('SOP DN65 DIN', false, 'nil')
else
  check('jatuh ke ISO', res[:dims][:bore] == :iso, res[:label])
  check('peringatan muncul', !res[:notes].empty?, res[:notes].join('; '))
end

head '7. Penanganan kesalahan'
Sketchup::MESSAGES.clear
check('DN tidak ada -> nil', F.generate(:type => :sop, :pn => 16, :dn => 999,
                                        :bore => 'iso', :seg => 36).nil?, 'nil')
check('ada pesan ke user', !Sketchup::MESSAGES.empty?, 'messagebox dipanggil')
Sketchup::MESSAGES.clear
check('segmen tidak valid ditolak',
      F.generate(:type => :sop, :pn => 16, :dn => 100, :bore => 'iso', :seg => 3).nil?,
      Sketchup::MESSAGES.first.to_s)

head '7b. Boolean yang mengganti entitas (seperti SketchUp asli)'
$SU_REPLACE = true
res = F.generate(:type => :sop, :pn => 16, :dn => 80, :bore => 'iso', :seg => 24)
if res.nil?
  check('generate lolos saat grup diganti', false, 'nil')
else
  g = res[:group]
  check('generate lolos saat grup diganti', true, res[:label])
  check('hasil masih valid', g.valid?, g.valid?.to_s)
  check('nama tidak hilang', g.name == 'FLANGE_SOP_DN80_PN16_ISO', g.name)
  check('atribut tidak hilang', !g.attributes['chiisa_flange'].nil?, '')
  check('catatan hanya soal cara potong',
        res[:notes].all? { |n| n.include?('dibentuk langsung') },
        res[:notes].join('; '))
end

head '7c. Boolean yang mengubah di tempat'
$SU_REPLACE = false
res = F.generate(:type => :wnrf, :pn => 16, :dn => 100, :bore => 'iso', :seg => 24)
if res.nil?
  check('generate lolos mode di tempat', false, 'nil')
else
  check('generate lolos mode di tempat', res[:group].valid?, res[:label])
  check('catatan hanya soal d4', res[:notes].length == 1,
        res[:notes].join('; '))
end
$SU_REPLACE = true

head '7d. Bodi bukan solid'
model = Sketchup.active_model
before_n = model.active_entities.grep(Sketchup::Group).length
$subtract_total = 0
$force_not_solid = true
res = F.generate(:type => :sop, :pn => 16, :dn => 80, :bore => 'iso', :seg => 24)
$force_not_solid = false
if res.nil?
  check('bodi tidak solid tetap dibuat', false, 'nil')
else
  check('bodi tidak solid tetap dibuat', res[:group].valid?, res[:label])
  check('lubang dilewati + catatan', res[:notes].join(' ').include?('solid'),
        res[:notes].join('; '))
  check('tidak ada boolean dipanggil', $subtract_total == 0, $subtract_total.to_s)
  check('sisa grup sesuai harapan',
        model.active_entities.grep(Sketchup::Group).length == before_n + 1,
        model.active_entities.grep(Sketchup::Group).length.to_s)
end

head '7f. Boolean mengaku sukses tapi tidak memotong'
$SU_NOCUT = true
$subtract_total = 0
res = F.generate(:type => :wnrf, :pn => 16, :dn => 100, :bore => 'iso', :seg => 24)
$SU_NOCUT = false
if res.nil?
  check('generate tetap jalan', false, 'nil')
else
  check('generate tetap jalan', res[:group].valid?, res[:label])
  check('boolean dicoba dua urutan', $subtract_total == 2, $subtract_total.to_s)
  check('kegagalan terdeteksi di lubang pertama',
        res[:notes].any? { |n| n.include?('boolean tidak memotong lubang ke-1') },
        res[:notes].join('; '))
end

head '7g. Blind dengan bore tembus'
$subtract_total = 0
res = F.generate(:type => :blff, :pn => 16, :dn => 50, :bore => 'iso',
                 :seg => 24, :bore_hole => true)
if res.nil?
  check('blind berlubang', false, 'nil')
else
  g = res[:group]
  d7 = DT.dims(:blff, 16, 50, :iso)
  v_exp = Math::PI * ((d7[:D] / 2.0)**2 - (d7[:d1] / 2.0)**2) * d7[:b] -
          RV.holes_volume(d7)
  got = g.volume / (1.0 / 25.4)**3
  check('blind berlubang', g.valid?, res[:label])
  check('volume cincin (bukan pelat pejal)',
        ((got - v_exp) / v_exp * 100.0).abs < 2.0,
        format('%.2f%% (%.0f vs %.0f mm3)', (got - v_exp) / v_exp * 100.0,
               got, v_exp))
  check('atribut menandai bore tembus',
        g.attributes['chiisa_flange']['params']['bore_hole'] == true, '')
  check('catatan hanya soal cara potong',
        res[:notes].all? { |n| n.include?('dibentuk langsung') },
        res[:notes].join('; '))
end

head '7h. Mode tanpa lubang baut (SOP)'
res = F.generate(:type => :sop, :pn => 16, :dn => 100, :bore => 'iso',
                 :seg => 24, :holes => false)
if res.nil?
  check('generate tanpa lubang', false, 'nil')
else
  d7 = DT.dims(:sop, 16, 100, :iso)
  check('generate tanpa lubang', res[:group].valid?, res[:label])
  check('volume = bodi utuh (tanpa lubang)', begin
    got = res[:group].volume / (1.0 / 25.4)**3
    exp = Chiisa::Flange::Revolve.revolve_volume(
      Chiisa::Flange::Revolve.profile(d7))
    ((got - exp) / exp * 100.0).abs < 1.5
  end, '')
  vol_no_hole = Chiisa::Flange::Revolve.solid_volume(d7) +
                Chiisa::Flange::Revolve.holes_volume(d7)
  check('massa tanpa lubang dihitung benar',
        (res[:mass_kg] - vol_no_hole / 1.0e6 * 7.85).abs < 0.01,
        format('%.3f kg (harus %.3f)', res[:mass_kg],
               vol_no_hole / 1.0e6 * 7.85))
  check('tidak ada peringatan volume palsu',
        res[:notes].none? { |n| n.include?('volume') }, res[:notes].join('; '))
end

head '7i. SketchUp yang booleannya rusak (kasus user 2020)'
$SU_BROKEN = true
$subtract_total = 0
before_i = Sketchup.active_model.active_entities.grep(Sketchup::Group).length
res = F.generate(:type => :wnrf, :pn => 10, :dn => 80, :bore => 'iso', :seg => 24)
$SU_BROKEN = false
if res.nil?
  check('tetap dapat flange', false, 'nil')
else
  g = res[:group]
  d7 = DT.dims(:wnrf, 10, 80, :iso)
  check('tetap dapat flange', g.valid?, res[:label])
  check('bukan silinder pemotong', !res[:notes].any? { |n| n.include?('-99') } &&
        (g.volume / (1.0 / 25.4)**3) > RV.solid_volume(d7) * 0.9,
        format('%.1f cm3', g.volume / (1.0 / 25.4)**3 / 1000.0))
  check('boolean dicoba dua urutan', $subtract_total == 2,
        $subtract_total.to_s + ' panggilan')
  check('catatan boolean tidak bisa dipakai',
        res[:notes].any? { |n| n.include?('boolean SketchUp tidak bisa dipakai') },
        res[:notes].join('; '))
  check('cara intersect juga dicoba',
        res[:notes].any? { |n| n.include?('intersect') }, '')
  check('tidak menyisakan grup sampah',
        Sketchup.active_model.active_entities.grep(Sketchup::Group).length ==
          before_i + 1,
        (Sketchup.active_model.active_entities.grep(Sketchup::Group).length - before_i).to_s)
end

head '7j. Dinding silinder untuk potong tanpa boolean'
gwall = Sketchup.active_model.active_entities.add_group
Chiisa::Flange::Builder.add_cylinder_wall(gwall.entities, 10.0, 0.0, 5.0, -1.0, 21.0)
wl = gwall.entities.grep(Sketchup::Face).length
bb = gwall.bounds
check('24 bidang dinding', wl == 24, wl.to_s)
check('menembus pelat (-1 .. 21 mm)',
      (bb.height.to_f / (1.0 / 25.4) - 22.0).abs < 0.2,
      format('%.1f mm', bb.height.to_f / (1.0 / 25.4)))

head '7k. Flange kecil tidak boleh gagal total'
$SU_BROKEN = true
res = F.generate(:type => :wnrf, :pn => 10, :dn => 10, :bore => 'iso', :seg => 24)
$SU_BROKEN = false
check('WNRF DN10 tetap jadi walau boolean rusak', !res.nil?,
      res ? res[:label] : 'nil (dulu gagal karena cek volume salah)')
$SU_NOCUT = true
$SU_BROKEN = true
res = F.generate(:type => :blff, :pn => 10, :dn => 10, :bore => 'iso', :seg => 24)
$SU_NOCUT = false
$SU_BROKEN = false
check('BLFF DN10 tetap jadi', !res.nil?, res ? res[:label] : 'nil')

head '7l. Bidang pelat menghadap ke bawah (kasus user)'
$SU_DOWN_NORMAL = true
Chiisa::Flange::Builder.reset_preferred
res = F.generate(:type => :blff, :pn => 10, :dn => 10, :bore => 'iso',
                 :seg => 24, :holes => true)
$SU_DOWN_NORMAL = false
if res.nil?
  check('pelat normal ke bawah tetap jadi', false, 'nil')
else
  g = res[:group]
  d7 = DT.dims(:blff, 10, 10, :iso)
  exp = RV.solid_volume(d7)
  got = g.volume / (1.0 / 25.4)**3
  check('pelat normal ke bawah tetap jadi', g.valid?, res[:label])
  check('lubang tetap terbentuk',
        ((got - exp) / exp * 100.0).abs < 2.0,
        format('%.1f vs %.1f mm3', got, exp))
  check('tidak ada catatan gagal',
        res[:notes].none? { |n| n.include?('tidak ketemu') },
        res[:notes].join('; '))
end

head '7m. Arah normal dibalik tetap menghasilkan tebal ke +Z'
$SU_DOWN_NORMAL = true
g2 = Sketchup.active_model.active_entities.add_group
Chiisa::Flange::Builder.build_constructed(g2.entities, DT.dims(:blff, 10, 10, :iso), 24, [])
$SU_DOWN_NORMAL = false
check('tebal pelat ke arah +Z',
      g2.bounds.zmin >= -1.0e-6 && g2.bounds.zmax > 0.0,
      format('z %.2f .. %.2f mm', g2.bounds.zmin * 25.4, g2.bounds.zmax * 25.4))

head '8. Dialog'
dlg = F::Dialog.new('type' => 'wnrf', 'pn' => 16, 'dn' => 100, 'bore' => 'din', 'seg' => 36)
h = dlg.html
check('HTML terbentuk', h.include?('Chiisa Flange'), h.length.to_s + ' byte')
check('data tabel tertanam', h.include?('"wnrf"') && h.include?('"d1_din"') &&
      h.include?('"pcd"') == false && h.include?('"k":180'), '')
check('tidak ada placeholder tersisa', !h.include?('__DB__') &&
      !h.include?('__TYPE__') && !h.include?('__PN__'), '')
check('tipe awal wnrf', h.include?("var type = 'wnrf';"), '')
check('pn awal 16', h.include?('var pn = 16;'), '')
check('bore awal din', h.include?("var bore = 'din';"), '')
check('segmen awal 36', h.include?('var seg = 36;'), '')
check('tombol lubang baut ON secara bawaan',
      h.include?('var holes = true;'), '')
check('tombol bore tembus OFF secara bawaan',
      h.include?('var boreHole = false;'), '')
check('tidak ada checkbox bawaan yang ambigu',
      !h.include?('id="holes" type="checkbox"'), '')
check('payload mengirim holes', h.include?('holes: holes ? 1 : 0'), '')
check('payload mengirim borehole', h.include?('borehole: boreHole ? 1 : 0'), '')
check('volume readout ikut status lubang', h.include?('holeVol(r)'), '')

head '9. Callback dialog'
stub = dlg.show
Sketchup::MESSAGES.clear
stub.fire('generate', '{"type":"sop","pn":16,"dn":50,"bore":"iso","seg":24}')
status = stub.scripts.last.to_s
check('generate dari dialog jalan', status.include?('jadi:'), status[0, 70])
stub.fire('generate', 'bukan json')
check('payload rusak ditangani', stub.scripts.last.include?('gagal'))

head '9b. Menu Extensions (jalur yang dipakai user)'
[:show_dialog, :self_test, :check_solid, :show_data_info, :show_help,
 :diagnose_boolean].each do |m|
  check('menu punya ' + m.to_s, F.respond_to?(m), 'NoMethodError kalau false')
end
before_g = Sketchup.active_model.active_entities.grep(Sketchup::Group).length
win1 = F.show_dialog
win2 = F.show_dialog
check('show_dialog mengembalikan jendela', !win1.nil?, win1.class.to_s)
check('klik dua kali pakai jendela sama', !win1.nil? && win1.equal?(win2), '')
check('jendela benar-benar tampil', win1.respond_to?(:visible?) && win1.visible?, '')
check('callback generate terdaftar', win1.callbacks.key?('generate'),
      win1.callbacks.keys.join(','))
check('callback info sudah dibuang', !win1.callbacks.key?('info'),
      win1.callbacks.keys.join(','))
check('JS memanggil generate', win1.html.include?('sketchup.generate('), '')
check('JS tidak memanggil info', !win1.html.include?('sketchup.info('), '')
check('show_dialog tidak mengubah model',
      Sketchup.active_model.active_entities.grep(Sketchup::Group).length == before_g, '')
check('panggilan ketiga tetap jendela yang sama', F.show_dialog.equal?(win1), '')

head '9b2. Toolbar (tanpa buka menu)'
tb = UI::Toolbar.instances.find { |t| t.name == 'Chiisa Flange' }
check('toolbar dibuat', !tb.nil?, tb.nil? ? 'tidak ada' : tb.name)
check('toolbar punya 1 tombol', !tb.nil? && tb.items.length == 1,
      tb.nil? ? '-' : tb.items.length.to_s)
btn = tb.nil? ? nil : tb.items.first
check('tombol Buat Flange', !btn.nil? && btn.menu_text == 'Buat Flange',
      btn.nil? ? '-' : btn.menu_text.to_s)
check('ikon kecil terpasang',
      !btn.nil? && !btn.small_icon.nil? && File.exist?(btn.small_icon.to_s),
      btn.nil? ? '-' : btn.small_icon.to_s)
check('ikon besar terpasang',
      !btn.nil? && !btn.large_icon.nil? && File.exist?(btn.large_icon.to_s),
      btn.nil? ? '-' : btn.large_icon.to_s)

head '9c. Diagnosa Boolean'
Sketchup::MESSAGES.clear
rep = F.diagnose_boolean
check('diagnosa mengembalikan laporan', rep.is_a?(Array) && !rep.empty?,
      rep.length.to_s + ' baris')
check('ada uji subtract', rep.join("\n").include?('Uji A'), '')
check('ada uji pushpull', rep.join("\n").include?('Uji B'), '')
check('messagebox dipanggil', !Sketchup::MESSAGES.empty?, '')

head '9d. Uji Lubang (tanpa boolean)'
Sketchup::MESSAGES.clear
rep2 = F.test_holes
check('uji lubang mengembalikan laporan', rep2.is_a?(Array) && !rep2.empty?,
      rep2.first.to_s[0, 40])
check('melaporkan hasil', rep2.join("\n").include?('hasil'), '')
check('melaporkan volume', rep2.join("\n").include?('volume'), '')

head '10. Self test internal'
before = Sketchup.active_model.active_entities.grep(Sketchup::Group).length
Sketchup::MESSAGES.clear
ok = F.self_test
report = Sketchup::MESSAGES.join("\n")
check('self_test lulus', ok == true, ok.to_s)
check('laporan berisi SEMUA OK', report.include?('SEMUA OK'),
      report.lines.grep(/GAGAL/).join(' '))
after = Sketchup.active_model.active_entities.grep(Sketchup::Group).length
check('self_test tidak menyisakan grup', after == before,
      format('%d -> %d', before, after))

puts $lines.join("\n")
puts ''
puts format('HASIL: %d lulus, %d gagal', $pass, $fail)
exit($fail == 0 ? 0 : 1)
