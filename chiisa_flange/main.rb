# encoding: UTF-8
# Chiisa Flange - generator flange DIN (PN10 / PN16) untuk SketchUp.
# Tipe: SOP (slip-on plate), BLFF (blind plate), WNRF (welded neck).
#
# Menu: Extensions > Chiisa Flange
#
# Satuan input: mm. Sumbu flange = +Z, muka gasket di z = 0.

require 'sketchup.rb'
require 'json'
require File.join(__dir__, 'data.rb')
require File.join(__dir__, 'geom.rb')
require File.join(__dir__, 'builder.rb')
require File.join(__dir__, 'dialog.rb')

module Chiisa
  module Flange
    PLUGIN_NAME = 'Chiisa Flange'
    VERSION     = '0.1.10'
    DEFAULT_SEG = 36
    DENSITY     = 7.85 # g/cm3, baja karbon

    module_function

    # ------------------------------------------------------------------
    # Setelan terakhir (per model)
    # ------------------------------------------------------------------
    def store_settings(hash)
      model = Sketchup.active_model
      return if model.nil?
      begin
        model.set_attribute('chiisa_flange', 'last', hash)
      rescue StandardError
        nil
      end
    end

    def last_settings
      model = Sketchup.active_model
      return {} if model.nil?
      begin
        model.get_attribute('chiisa_flange', 'last', {})
      rescue StandardError
        {}
      end
    end

    # Satu instance dialog dipakai ulang: klik menu dua kali tidak menumpuk
    # jendela baru, jendela yang lama dimunculkan lagi (state tetap).
    def show_dialog
      model = Sketchup.active_model
      if model.nil?
        UI.messagebox('Belum ada model aktif. Buat atau buka model dulu.')
        return nil
      end

      @flange_dialog ||= Dialog.new(last_settings)
      @flange_dialog.show
    end

    def fmt(v, dec = 2)
      s = format('%.' + dec.to_s + 'f', v.to_f)
      s = s.sub(/0+$/, '').sub(/\.$/, '')
      s.empty? ? '0' : s
    end

    def name_for(d)
      format('FLANGE_%s_DN%d_PN%d_%s',
             Data::TYPE_SHORT[d[:type]], d[:dn], d[:pn], d[:bore].to_s.upcase)
    end

    # ------------------------------------------------------------------
    # Pemeriksaan sebelum membangun
    # ------------------------------------------------------------------
    def check(d, seg)
      err = []
      err << 'segmen harus 12 .. 96' unless seg >= 12 && seg <= 96
      err << 'diameter luar tidak valid' unless d[:D].to_f > 0.0
      err << 'tebal tidak valid' unless d[:b].to_f > 0.0
      if d[:type] != :blff || d[:bore_hole]
        err << 'diameter bore tidak valid' unless d[:d1].to_f > 0.0
        err << 'bore tidak muat di dalam baut' if d[:d1].to_f >= d[:k].to_f - d[:d2].to_f
      end
      if d[:type] == :wnrf
        err << 'diameter leher lebih kecil dari bore' if d[:d3].to_f <= d[:d1].to_f
        err << 'tinggi leher tidak valid' if d[:h1].to_f <= 0.0
        err << 'raised face harus lebih kecil dari bolt circle' if d[:d4].to_f >= d[:k].to_f
      end
      err
    end

    # ------------------------------------------------------------------
    # Generate
    # ------------------------------------------------------------------
    def generate(opts)
      model = Sketchup.active_model
      return nil if model.nil?

      type = (opts[:type] || 'sop').to_s.to_sym
      type = :sop unless Data::TYPE_SHORT.key?(type)
      pn   = opts[:pn].to_i
      dn   = opts[:dn].to_i
      bore = opts[:bore].to_s
      seg  = opts[:seg].to_i
      seg  = DEFAULT_SEG if seg <= 0

      d = Data.dims(type, pn, dn, bore)
      if d.nil?
        UI.messagebox(format('DN %d PN %d tipe %s tidak ada di tabel',
                             dn, pn, Data::TYPE_SHORT[type]))
        return nil
      end

      err = check(d, seg)
      unless err.empty?
        UI.messagebox(err.join("\n"))
        return nil
      end

      notes = d[:warnings].dup
      want_holes = opts.fetch(:holes, true) ? true : false
      want_bore_hole = (type == :blff) && (opts[:bore_hole] ? true : false)
      d = d.merge(:bore_hole => want_bore_hole)
      notes << 'lubang baut TIDAK dipotong (opsi dimatikan)' unless want_holes
      group = Builder.build(d, seg, notes, :holes => want_holes)
      return nil if group.nil?

      store_settings('type' => type.to_s, 'pn' => pn, 'dn' => dn,
                     'bore' => d[:bore].to_s, 'seg' => seg)

      vol = Revolve.solid_volume(d)
      vol += Revolve.holes_volume(d) unless want_holes
      mass = Revolve.mass_kg(vol, DENSITY)
      label = name_for(d)

      bore_txt = if type == :blff && !want_bore_hole
                   'tanpa bore'
                 else
                   'bore ' + fmt(d[:d1]) + ' mm'
                 end
      holes_txt = if want_holes
                    format('%d x d%s', d[:n], fmt(d[:d2]))
                  else
                    'tanpa lubang baut'
                  end

      Sketchup.status_text = format(
        '%s  |  %s x %s mm  |  %s  |  %s  |  %s kg',
        label, fmt(d[:D]), fmt(d[:b]), bore_txt, holes_txt, fmt(mass, 2)
      )

      { :group => group, :label => label, :dims => d,
        :volume_mm3 => vol, :mass_kg => mass, :notes => notes }
    end

    # ------------------------------------------------------------------
    # Uji mandiri
    # ------------------------------------------------------------------
    def self_test
      lines = []
      ok_all = true
      add = lambda do |name, ok, detail|
        lines << format('%-36s %-6s %s', name, ok ? 'PASS' : 'GAGAL', detail.to_s)
        ok_all = false unless ok
      end

      lines << '--- tabel ---'
      add.call('sumber data', true, Data::CATALOG_NOTE)

      [:sop, :blff, :wnrf].each do |type|
        Data::PN_LIST.each do |pn|
          bad = []
          Data.dns(type, pn).each do |dn|
            d = Data.dims(type, pn, dn, :iso)
            next if d.nil?
            bad << "DN#{dn}" if Data.bad_rows(d).any?
          end
          add.call(format('%s PN%d: %d DN, semua konsisten',
                          Data::TYPE_SHORT[type], pn, Data.dns(type, pn).length),
                   bad.empty?, bad.empty? ? '' : ('rusak: ' + bad.join(',')))
        end
      end

      lines << '--- geometri ---'
      [[:sop, 16, 100], [:sop, 10, 15], [:blff, 16, 50], [:wnrf, 16, 100],
       [:wnrf, 10, 300]].each do |t, pn, dn|
        d = Data.dims(t, pn, dn, :iso)
        next if d.nil?
        tag = format('%s DN%d PN%d', Data::TYPE_SHORT[t], dn, pn)
        if t == :blff
          exp = Revolve.disc_volume(d) - Revolve.holes_volume(d)
          add.call(tag + ' volume', exp > 0.0, fmt(exp / 1000.0, 1) + ' cm3')
        else
          pts = Revolve.profile(d)
          dup = Revolve.duplicate_points(pts)
          mesh = Revolve.mesh(pts, 36)
          vol_p = Revolve.revolve_volume(pts)
          vol_m = Revolve.mesh_volume(mesh[:verts], mesh[:polys])
          closed = Revolve.closed?(mesh[:polys])
          drift = ((vol_m - vol_p) / vol_p * 100.0).abs
          add.call(tag + ' profil tanpa titik kembar', dup.empty?,
                   dup.empty? ? '' : dup.inspect)
          add.call(tag + ' mesh tertutup', closed, mesh[:polys].length.to_s + ' poligon')
          add.call(tag + ' mesh = Pappus (<1.5%, faset)', drift < 1.5,
                   format('%.3f%% (%s cm3)', drift, fmt(vol_p / 1000.0, 1)))
        end
      end

      lines << '--- kewajaran massa (baja 7.85) ---'
      [[:sop, 16, 100, 2.5, 6.0], [:blff, 16, 100, 4.0, 8.0],
       [:wnrf, 16, 100, 4.5, 9.0]].each do |t, pn, dn, lo, hi|
        d = Data.dims(t, pn, dn, :iso)
        next if d.nil?
        m = Revolve.mass_kg(Revolve.solid_volume(d), DENSITY)
        add.call(format('%s DN%d PN%d ~ %.1f kg', Data::TYPE_SHORT[t], dn, pn, m),
                 m >= lo && m <= hi, format('batas %.1f .. %.1f kg', lo, hi))
      end

      lines << '--- di SketchUp ---'
      model = Sketchup.active_model
      if model.nil?
        add.call('model aktif', false, 'tidak ada model')
      else
        made = []
        begin
          [[:sop, 16, 100], [:blff, 16, 50], [:wnrf, 16, 100]].each do |t, pn, dn|
            res = generate(:type => t, :pn => pn, :dn => dn, :bore => 'iso', :seg => 36)
            if res.nil?
              add.call(Data::TYPE_SHORT[t] + " DN#{dn} terbentuk", false, 'generate gagal')
            else
              made << res[:group]
              g = res[:group]
              bb = g.bounds
              w = bb.width / (1.0 / 25.4)
              add.call(Data::TYPE_SHORT[t] + " DN#{dn} terbentuk", true,
                       format('lebar %s mm, %s kg', fmt(w), fmt(res[:mass_kg])))
              solid = begin
                        g.valid? && g.respond_to?(:manifold?) ? g.manifold? : nil
                      rescue StandardError
                        nil
                      end
              add.call(Data::TYPE_SHORT[t] + " DN#{dn} solid", solid == true,
                       solid.nil? ? 'tidak bisa diperiksa' : solid.to_s)
              next if res[:notes].empty?
              add.call(Data::TYPE_SHORT[t] + " DN#{dn} catatan", true,
                       res[:notes].join('; '))
            end
          end

          res = generate(:type => :sop, :pn => 16, :dn => 100, :bore => 'iso',
                         :seg => 36, :holes => false)
          if res.nil?
            add.call('mode tanpa lubang baut', false, 'generate gagal')
          else
            made << res[:group]
            add.call('mode tanpa lubang baut', res[:group].valid?,
                     res[:label])
          end
        rescue StandardError => e
          add.call('pembangunan di SketchUp', false, 'ERROR ' + e.message)
        ensure
          begin
            model.start_operation('Chiisa Flange self-test: bersihkan', true)
            made.each do |g|
              begin
                model.active_entities.erase_entities(g) if g.valid?
              rescue StandardError
                nil
              end
            end
            model.commit_operation
          rescue StandardError
            nil
          end
        end
      end

      lines << ''
      lines << (ok_all ? 'SEMUA OK' : 'ADA YANG GAGAL')
      lines << ('Chiisa Flange v' + VERSION)
      UI.messagebox(lines.join("\n"))
      ok_all
    end

    # ------------------------------------------------------------------
    # Diagnosa: bangun tiap tipe, laporkan solid/volume, lalu hapus lagi.
    # ------------------------------------------------------------------
    def check_solid
      lines = []
      lines << 'Diagnosa geometri (dibangun lalu langsung dihapus)'
      lines << ''
      [[:sop, 16, 100], [:blff, 16, 100], [:wnrf, 16, 100],
       [:wnrf, 10, 200], [:sop, 10, 25]].each do |t, pn, dn|
        d = Data.dims(t, pn, dn, :iso)
        next if d.nil?
        info = Builder.diagnose(d, 36)
        if info.nil?
          lines << format('%-26s GAGAL dibangun', name_for(d))
          next
        end
        dev = if info[:volume_mm3]
                (info[:volume_mm3] - info[:expect_mm3]) / info[:expect_mm3] * 100.0
              end
        lines << format('%-26s solid=%-5s vol=%s cm3  dev=%s%%',
                        info[:label], info[:solid].inspect,
                        info[:volume_mm3] ? fmt(info[:volume_mm3] / 1000.0, 1) : '-',
                        dev ? fmt(dev, 2) : '-')
        lines << ('    catatan: ' + info[:notes].join('; ')) unless info[:notes].empty?
      end
      lines << ''
      lines << ('Chiisa Flange v' + VERSION)
      UI.messagebox(lines.join("\n"))
    end

    # ------------------------------------------------------------------
    # Diagnosa boolean: dipakai kalau lubang baut tidak muncul.
    # ------------------------------------------------------------------
    def diagnose_boolean
      lines = Builder.diagnose_boolean
      UI.messagebox(lines.join("\n"))
      lines
    end

    # Uji pembentukan lubang tanpa boolean (pelat kecil, langsung dihapus).
    def test_holes
      lines = Builder.test_holes
      UI.messagebox(lines.join("\n"))
      lines
    end

    def show_data_info
      lines = []
      lines << 'Tabel: DIN PN10 & PN16, DN10 .. DN300'
      lines << 'Sumber: ' + Data::SOURCE
      lines << 'Status: ' + Data::CATALOG_NOTE
      lines << ''
      lines << 'Koreksi yang sudah dilakukan:'
      lines << ' - d1 DN80: 8.9 -> 88.9 mm (PN10 & PN16)'
      lines << ' - d1 DN65 PN16: 7.1 -> 73.1 mm'
      lines << ' - d1 DN80 PN16: 90.3 -> 88.9 mm'
      lines << ' - d4 WNRF PN16 DN100..300: dipakai pola PN10 (158/188/212/268/320/370)'
      lines << ''
      lines << 'Kolom raised face d4 di halaman PN16 katalog tergeser satu baris'
      lines << 'sejak DN100, jadi nilainya tidak bisa dipakai apa adanya. Untuk'
      lines << 'PN10 dan PN16 muka gasket biasanya memakai diameter yang sama,'
      lines << 'sehingga dipakai angka PN10. Ini ASUMSI - cocokkan dengan teks'
      lines << 'standar sebelum dipakai untuk produksi.'
      UI.messagebox(lines.join("\n"))
    end

    def show_help
      UI.messagebox(
        "Chiisa Flange v" + VERSION + "\n\n" \
        "1. Extensions > Chiisa Flange > Buat Flange.\n" \
        "2. Pilih tipe: SOP (slip-on pelat), BLFF (blind), WNRF (welded neck).\n" \
        "3. Pilih PN, DN, dan bore ISO atau DIN.\n" \
        "4. Klik Generate.\n\n" \
        "Satuan: mm. Sumbu flange = +Z, muka gasket di z = 0, jadi hasilnya\n" \
        "langsung bisa ditempel di ujung pipa yang menghadap +Z.\n\n" \
        "Batas v0.1.0:\n" \
        "- Lubang baut dipotong dengan boolean; kalau SketchUp menolak,\n" \
        "  flange tetap jadi tanpa lubang dan muncul peringatan.\n" \
        "- Fillet r pada sambungan leher WNRF belum dimodelkan.\n" \
        "- Ujung leher WNRF dipotong rata, belum ada bevel las.\n" \
        "- Data dari katalog, belum diverifikasi ke teks standar."
      )
    end
  end
end

unless file_loaded?(__FILE__)
  cmd = UI::Command.new('Buat Flange') { Chiisa::Flange.show_dialog }
  cmd.tooltip = 'Chiisa Flange: generator flange DIN PN10/PN16'
  cmd.status_bar_text = 'Generator flange DIN SOP / blind / welded neck (satuan mm).'
  cmd.menu_text = 'Buat Flange'

  test = UI::Command.new('Self Test') { Chiisa::Flange.self_test }
  test.status_bar_text = 'Uji tabel dan geometri tanpa menyisakan geometri di model.'

  info = UI::Command.new('Info Data') { Chiisa::Flange.show_data_info }
  info.status_bar_text = 'Sumber dan koreksi tabel dimensi.'

  diag = UI::Command.new('Cek Solid') { Chiisa::Flange.check_solid }
  diag.status_bar_text = 'Bangun tiap tipe lalu laporkan solid dan volume (dihapus lagi).'

  bool = UI::Command.new('Diagnosa Boolean') { Chiisa::Flange.diagnose_boolean }
  bool.status_bar_text = 'Uji cara SketchUp memotong lubang (boolean vs pushpull), tanpa mengubah model.'

  holes = UI::Command.new('Uji Lubang') { Chiisa::Flange.test_holes }
  holes.status_bar_text = 'Uji pembentukan lubang tanpa boolean (pelat contoh, dihapus lagi).'

  help = UI::Command.new('Bantuan') { Chiisa::Flange.show_help }
  help.status_bar_text = 'Cara pakai Chiisa Flange.'

  icon_small = File.join(__dir__, 'icons', 'flange24.png')
  icon_large = File.join(__dir__, 'icons', 'flange32.png')
  cmd.small_icon = icon_small if File.exist?(icon_small)
  cmd.large_icon = icon_large if File.exist?(icon_large)

  # Toolbar dibuat lebih dulu daripada menu: kalau menu bermasalah, tombolnya
  # tetap ada. Satu tombol saja supaya toolbar tidak penuh.
  begin
    toolbar = UI::Toolbar.new(Chiisa::Flange::PLUGIN_NAME)
    toolbar.add_item(cmd)
    toolbar.restore
    toolbar.show
  rescue StandardError => e
    puts '[Chiisa Flange] toolbar gagal: ' + e.message
  end

  sub = UI.menu('Extensions').add_submenu(Chiisa::Flange::PLUGIN_NAME)
  sub.add_item(cmd)
  sub.add_separator
  sub.add_item(test)
  sub.add_item(diag)
  sub.add_item(bool)
  sub.add_item(holes)
  sub.add_item(info)
  sub.add_item(help)

  file_loaded(__FILE__)
end
