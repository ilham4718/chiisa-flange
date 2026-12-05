# encoding: UTF-8
# Uji headless Chiisa Flange: tabel dimensi + matematika geometri.
# Tidak memakai API SketchUp sama sekali.
#
# Jalankan: ruby test_flange.rb

SRC = File.expand_path(File.join(File.dirname(__FILE__), '..', 'chiisa_flange'))
require File.join(SRC, 'data.rb')
require File.join(SRC, 'geom.rb')

FData = Chiisa::Flange::Data
FGeom = Chiisa::Flange::Revolve



$pass = 0
$fail = 0
$lines = []

def check(name, ok, detail = '')
  if ok
    $pass += 1
    $lines << format('  PASS  %-44s %s', name, detail)
  else
    $fail += 1
    $lines << format('  GAGAL %-44s %s', name, detail)
  end
end

def head(title)
  $lines << ''
  $lines << title
end

# ----------------------------------------------------------------------
head '1. Tabel: konsistensi tiap baris'
count = 0
[:sop, :blff, :wnrf].each do |type|
  FData::PN_LIST.each do |pn|
    FData.dns(type, pn).each do |dn|
      [:iso, :din].each do |bore|
        d = FData.dims(type, pn, dn, bore)
        next if d.nil?
        count += 1
        bad = FData.bad_rows(d)
        if !bad.empty?
          check(format('%s DN%d PN%d %s', FData::TYPE_SHORT[type], dn, pn, bore),
                false, bad.join(','))
        end
      end
    end
  end
end
check('semua baris tabel lolos aturan', $fail == 0, format('%d kombinasi diuji', count))

head '2. Tabel: D naik terus terhadap DN'
[:sop, :blff, :wnrf].each do |type|
  FData::PN_LIST.each do |pn|
    prev = 0.0
    ok = true
    FData.dns(type, pn).each do |dn|
      d = FData.dims(type, pn, dn, :iso)
      ok = false if d[:D] <= prev
      prev = d[:D]
    end
    check(format('%s PN%d D monoton', FData::TYPE_SHORT[type], pn), ok,
          format('%d DN', FData.dns(type, pn).length))
  end
end

head '3. Tabel: cakupan DN'
check('DIN PN10 SOP 15 DN (DN10..300)',
      FData.dns(:sop, 10).length == 15 && FData.dns(:sop, 10).first == 10 &&
      FData.dns(:sop, 10).last == 300, FData.dns(:sop, 10).join(','))
check('DIN PN16 WNRF 15 DN',
      FData.dns(:wnrf, 16).length == 15 && FData.dns(:wnrf, 16).last == 300, '')

head '4. Koreksi salah ketik katalog'
d = FData.dims(:sop, 10, 80, :iso)
check('DN80 PN10 bore 88.9 (katalog 8.9)', (d[:d1] - 88.9).abs < 1e-9, d[:d1].to_s)
d = FData.dims(:sop, 16, 65, :iso)
check('DN65 PN16 bore 73.1 (katalog 7.1)', (d[:d1] - 73.1).abs < 1e-9, d[:d1].to_s)
d = FData.dims(:sop, 16, 80, :iso)
check('DN80 PN16 bore 88.9 (katalog 90.3)', (d[:d1] - 88.9).abs < 1e-9, d[:d1].to_s)
d = FData.dims(:wnrf, 16, 150, :iso)
check('WNRF PN16 DN150 d4 dikoreksi', d[:d4] <= d[:k] - d[:d2],
      format('d4 %s (k-d2 %s)', FData.fmt(d[:d4]), FData.fmt(d[:k] - d[:d2])))
check('WNRF PN16 DN150 ada peringatan', !d[:warnings].empty?, d[:warnings].join('; '))

head '5. Bore DIN yang tidak ada di katalog'
d = FData.dims(:sop, 10, 65, :din)
check('DN65 PN10 DIN jatuh ke ISO', d[:bore] == :iso && !d[:warnings].empty?,
      d[:warnings].join('; '))

head '6. Profil & mesh'
[[[:sop, 10, 10], 24], [[:sop, 16, 100], 36], [[:wnrf, 10, 25], 36],
 [[:wnrf, 16, 300], 48]].each do |(t, pn, dn), seg|
  d = FData.dims(t, pn, dn, :iso)
  tag = format('%s DN%d PN%d', FData::TYPE_SHORT[t], dn, pn)
  pts = FGeom.profile(d)
  dup = FGeom.duplicate_points(pts)
  check(tag + ' profil tanpa titik kembar', dup.empty?, dup.inspect)
  mesh = FGeom.mesh(pts, seg)
  check(tag + ' mesh tertutup', FGeom.closed?(mesh[:polys]),
        format('%d poligon, %d titik', mesh[:polys].length, mesh[:verts].length))
  vol_p = FGeom.revolve_volume(pts)
  vol_m = FGeom.mesh_volume(mesh[:verts], mesh[:polys])
  drift = ((vol_m - vol_p) / vol_p * 100.0).abs
  check(tag + ' mesh vs Pappus < 1.5% (faset)', drift < 1.5 && vol_m <= vol_p * 1.0001,
        format('%.3f%%  %s cm3', drift, FData.fmt(vol_p / 1000.0, 1)))
  check(tag + ' volume mesh positif', vol_m > 0.0, FData.fmt(vol_m / 1000.0, 1) + ' cm3')
  zs = mesh[:verts].map { |v| v[2] }
  check(tag + ' mesh dalam rentang z profil', zs.min >= -1e-6 &&
        zs.max <= pts.map { |p| p[1] }.max + 1e-6,
        format('z %s .. %s', FData.fmt(zs.min, 1), FData.fmt(zs.max, 1)))
end

head '7. Sudut tajam profil'
d = FData.dims(:sop, 16, 100, :iso)
flags = FGeom.corner_flags(FGeom.profile(d))
check('SOP DN100: 4 sudut tajam', flags.count(true) == 4, flags.inspect)
d = FData.dims(:wnrf, 16, 100, :iso)
flags = FGeom.corner_flags(FGeom.profile(d))
check('WNRF DN100: 9 sudut tajam', flags.count(true) == 9, flags.inspect)

head '8. Kewajaran massa (baja 7.85 g/cm3)'
[[[:sop, 16, 100], 2.5, 6.0], [[:sop, 10, 50], 1.2, 3.0],
 [[:blff, 16, 100], 4.0, 8.0], [[:wnrf, 16, 100], 4.5, 9.0],
 [[:wnrf, 10, 300], 12.0, 25.0]].each do |(t, pn, dn), lo, hi|
  d = FData.dims(t, pn, dn, :iso)
  v = FGeom.solid_volume(d)
  m = FGeom.mass_kg(v, 7.85)
  check(format('%s DN%d PN%d %.2f kg', FData::TYPE_SHORT[t], dn, pn, m),
        m >= lo && m <= hi, format('batas %s .. %s kg', lo, hi))
end

head '9. Volume geometri vs hitungan manual'
d = FData.dims(:sop, 16, 100, :iso)
v_manual = Math::PI * ((d[:D] / 2.0) ** 2 - (d[:d1] / 2.0) ** 2) * d[:b] -
           d[:n] * Math::PI * (d[:d2] / 2.0) ** 2 * d[:b]
v_code = FGeom.solid_volume(d)
check('SOP DN100 PN16 volume', ((v_code - v_manual) / v_manual).abs < 1e-9,
      FData.fmt(v_code / 1000.0, 2) + ' cm3')

d = FData.dims(:blff, 16, 50, :iso)
v_manual = Math::PI * (d[:D] / 2.0) ** 2 * d[:b] -
           d[:n] * Math::PI * (d[:d2] / 2.0) ** 2 * d[:b]
v_code = FGeom.solid_volume(d)
check('BLFF DN50 PN16 volume', ((v_code - v_manual) / v_manual).abs < 1e-9,
      FData.fmt(v_code / 1000.0, 2) + ' cm3')

head '10. Identitas tipe'
check('SOP dan BLFF pakai tabel pelat yang sama',
      FData.table_for(:sop).equal?(FData.table_for(:blff)), 'PLATE')
check('WNRF pakai tabel sendiri', FData.table_for(:wnrf).equal?(FData::WNECK), 'WNECK')

puts $lines.join("\n")
puts ''
puts format('HASIL: %d lulus, %d gagal', $pass, $fail)
exit($fail == 0 ? 0 : 1)

