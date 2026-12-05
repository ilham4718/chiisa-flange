# encoding: UTF-8
# Tabel dimensi flange DIN PN10 / PN16.
#
# Sumber: Fluid-Tec "Flanges Master Catalog", halaman 33-36
#         (DIN 2501-1 / DIN EN 1092-1).
# Data ini data KATALOG, bukan salinan teks standar. Beberapa sel di
# katalog salah ketik; koreksinya ditandai di komentar tiap baris dan
# dilaporkan sebagai warning saat flange dibuat.

module Chiisa
  module Flange
    module Data
      SOURCE = 'Fluid-Tec Flanges Master Catalog, hal. 33-36 (DIN 2501-1 / EN 1092-1)'
      CATALOG_NOTE = 'data katalog, bukan teks standar resmi'

      PN_LIST = [10, 16]
      DENSITY_STEEL = 7.85 # g/cm3, baja karbon A105N
      D4_NOTE = 'raised face d4 PN16 dikoreksi mengikuti pola PN10 ' \
                '(kolom katalog tergeser satu baris)'

      TYPE_SHORT = { :sop => 'SOP', :blff => 'BLFF', :wnrf => 'WNRF' }
      TYPE_LONG = {
        :sop  => 'Slip-on plate, flat face',
        :blff => 'Blind plate, flat face',
        :wnrf => 'Welded neck, raised face'
      }

      # dn, D, k, b, n, d2, d1(ISO), d1(DIN)
      PLATE = {
        10 => [
          [10, 90, 60, 14, 4, 14, 17.2, 14.0],
          [15, 95, 65, 14, 4, 14, 21.3, 20.0],
          [20, 105, 75, 16, 4, 14, 26.9, 25.0],
          [25, 115, 85, 16, 4, 14, 33.7, 30.0],
          [32, 140, 100, 16, 4, 18, 42.4, 38.0],
          [40, 150, 110, 16, 4, 18, 48.3, 44.5],
          [50, 165, 125, 18, 4, 18, 60.3, 57.0],
          [65, 185, 145, 18, 4, 18, 76.1, nil],
          [80, 200, 160, 20, 8, 18, 88.9, nil],   # katalog tertulis 8.9 -> 88.9
          [100, 220, 180, 20, 8, 18, 114.3, 108.0],
          [125, 250, 210, 22, 8, 18, 139.7, 133.0],
          [150, 285, 240, 22, 8, 22, 168.3, 159.0],
          [200, 340, 295, 24, 8, 22, 219.1, nil],
          [250, 395, 350, 26, 12, 22, 273.0, 267.0],
          [300, 445, 400, 26, 12, 22, 323.9, nil]
        ],
        16 => [
          [10, 90, 60, 14, 4, 14, 17.7, 14.5],
          [15, 95, 65, 14, 4, 14, 22.0, 21.0],
          [20, 105, 75, 16, 4, 14, 27.6, 26.0],
          [25, 115, 85, 16, 4, 14, 34.4, 31.0],
          [32, 140, 100, 16, 4, 18, 43.1, 39.0],
          [40, 150, 110, 16, 4, 18, 49.0, 45.5],
          [50, 165, 125, 18, 4, 18, 61.1, 58.1],
          [65, 185, 145, 18, 4, 18, 73.1, nil],   # katalog tertulis 7.1 -> 73.1
          [80, 200, 160, 20, 8, 18, 88.9, nil],   # katalog tertulis 90.3 -> 88.9
          [100, 220, 180, 20, 8, 18, 115.9, 109.6],
          [125, 250, 210, 22, 8, 18, 141.6, 134.8],
          [150, 285, 240, 22, 8, 22, 170.5, 161.1],
          [200, 340, 295, 24, 12, 22, 221.8, nil],
          [250, 405, 355, 26, 12, 26, 276.2, 270.2],
          [300, 460, 410, 28, 12, 26, 327.6, nil]
        ]
      }

      # dn, D, s, r, h2, h1, d4, f, k, b, n, d2,
      # d1(ISO), d3(ISO), d1(DIN), d3(DIN)
      WNECK = {
        10 => [
          [10, 90, 1.8, 4, 6, 35, 40, 2, 60, 14, 4, 14, 17.2, 28.0, 14, 25],
          [15, 95, 2.0, 4, 6, 35, 45, 2, 65, 14, 4, 14, 21.3, 32.0, 20, 30],
          [20, 105, 2.3, 4, 6, 38, 58, 2, 75, 16, 4, 14, 26.9, 40.0, 25, 38],
          [25, 115, 2.6, 4, 6, 38, 68, 2, 85, 16, 4, 14, 33.7, 45.0, 30, 42],
          [32, 140, 2.6, 6, 6, 40, 78, 2, 100, 16, 4, 18, 42.4, 56.0, 38, 52],
          [40, 150, 2.6, 6, 7, 42, 88, 3, 110, 16, 4, 18, 48.3, 64.0, 45, 60],
          [50, 165, 2.9, 6, 8, 45, 102, 3, 125, 18, 4, 18, 60.3, 75.0, 57, 72],
          [65, 185, 2.9, 6, 10, 45, 122, 3, 145, 18, 4, 18, 76.1, 90.0, nil, nil],
          [80, 200, 3.2, 8, 10, 50, 138, 3, 160, 20, 8, 18, 88.9, 105.0, nil, nil],
          [100, 220, 3.6, 8, 12, 52, 158, 3, 180, 20, 8, 18, 114.3, 131.0, 108, 125],
          [125, 250, 4.0, 10, 12, 55, 188, 3, 210, 22, 8, 18, 139.7, 156.0, 133, 150],
          [150, 285, 4.5, 10, 12, 55, 212, 3, 240, 22, 8, 22, 168.3, 184.0, 159, 175],
          [200, 340, 5.9, 12, 16, 62, 268, 3, 295, 24, 8, 22, 219.1, 235.0, nil, nil],
          [250, 395, 6.3, 12, 16, 68, 320, 3, 350, 26, 12, 22, 273.0, 292.0, 267, 285],
          [300, 445, 7.1, 12, 16, 68, 370, 4, 400, 26, 12, 22, 323.9, 344.0, nil, nil]
        ],
        16 => [
          [10, 90, 1.8, 4, 6, 35, 40, 2, 60, 14, 4, 14, 17.2, 28.0, 14, 25],
          [15, 95, 2.0, 4, 6, 35, 45, 2, 65, 14, 4, 14, 21.3, 32.0, 20, 30],
          [20, 105, 2.3, 4, 6, 38, 58, 2, 75, 16, 4, 14, 26.9, 40.0, 25, 38],
          [25, 115, 2.6, 4, 6, 38, 68, 2, 85, 16, 4, 14, 33.7, 45.0, 30, 42],
          [32, 140, 2.6, 6, 6, 40, 78, 2, 100, 16, 4, 18, 42.4, 56.0, 38, 52],
          [40, 150, 2.6, 6, 7, 42, 102, 3, 110, 16, 4, 18, 48.3, 64.0, 45, 60],
          [50, 165, 2.9, 6, 8, 45, 122, 3, 125, 18, 4, 18, 60.3, 75.0, 57, 72],
          [65, 185, 2.9, 6, 10, 45, 138, 3, 145, 18, 4, 18, 76.1, 90.0, nil, nil],
          [80, 200, 3.2, 8, 10, 50, 158, 3, 160, 20, 8, 18, 88.9, 105.0, nil, nil],
          # d4 katalog 188: kolom PN16 tergeser satu baris, dipakai pola PN10 (158)
          [100, 220, 3.6, 8, 12, 52, 158, 3, 180, 20, 8, 18, 114.3, 131.0, 108, 125],
          [125, 250, 4.0, 10, 12, 55, 188, 3, 210, 22, 8, 18, 139.7, 156.0, 133, 150],
          # d4 katalog 268/320/378/438: kolom tergeser, dipakai pola PN10
          [150, 285, 4.5, 10, 12, 55, 212, 3, 240, 22, 8, 22, 168.3, 184.0, 159, 175],
          [200, 340, 5.9, 10, 16, 62, 268, 3, 295, 24, 12, 22, 219.1, 235.0, nil, nil],
          [250, 405, 6.3, 12, 16, 70, 320, 3, 355, 26, 12, 26, 273.0, 292.0, 267, 285],
          [300, 460, 7.1, 12, 16, 78, 370, 4, 410, 28, 12, 26, 323.9, 344.0, nil, nil]
        ]
      }

      module_function

      def bore_key(bore)
        bore.to_s.downcase == 'din' ? :din : :iso
      end

      def find_row(table, pn, dn)
        rows = table[pn.to_i]
        return nil if rows.nil?
        rows.each { |r| return r if r[0].to_i == dn.to_i }
        nil
      end

      # -> Hash dimensi siap pakai, atau nil kalau DN tidak ada.
      def dims(type, pn, dn, bore)
        bk = bore_key(bore)
        warn = []
        d = { :type => type, :pn => pn.to_i, :dn => dn.to_i, :bore => bk }

        if type == :wnrf
          r = find_row(WNECK, pn, dn)
          return nil if r.nil?
          d[:D]  = r[1].to_f
          d[:s]  = r[2].to_f
          d[:r]  = r[3].to_f
          d[:h2] = r[4].to_f
          d[:h1] = r[5].to_f
          d[:d4] = r[6].to_f
          d[:f]  = r[7].to_f
          d[:k]  = r[8].to_f
          d[:b]  = r[9].to_f
          d[:n]  = r[10].to_i
          d[:d2] = r[11].to_f
          if bk == :din && !r[14].nil? && !r[15].nil?
            d[:d1] = r[14].to_f
            d[:d3] = r[15].to_f
          else
            d[:d1] = r[12].to_f
            d[:d3] = r[13].to_f
            if bk == :din
              warn << 'bore DIN tidak ada di katalog untuk DN ini, dipakai ISO'
              d[:bore] = :iso
            end
          end
        else
          r = find_row(PLATE, pn, dn)
          return nil if r.nil?
          d[:D]  = r[1].to_f
          d[:k]  = r[2].to_f
          d[:b]  = r[3].to_f
          d[:n]  = r[4].to_i
          d[:d2] = r[5].to_f
          if bk == :din && !r[7].nil?
            d[:d1] = r[7].to_f
          else
            d[:d1] = r[6].to_f
            if bk == :din
              warn << 'bore DIN tidak ada di katalog untuk DN ini, dipakai ISO'
              d[:bore] = :iso
            end
          end
        end

        # Koreksi d4 yang mustahil: raised face tidak boleh menembus lubang baut.
        if type == :wnrf
          warn << D4_NOTE if pn.to_i == 16
          lim = d[:k] - d[:d2]
          if d[:d4] > lim
            warn << format('d4 katalog %s mm tidak mungkin (k - d2 = %s), dipakai %s mm',
                           fmt(d[:d4]), fmt(lim), fmt(lim))
            d[:d4] = lim
          end
          if d[:h1] - d[:h2] <= d[:f] + d[:b]
            warn << 'ukuran leher tidak konsisten (h1 - h2 <= f + b)'
          end
        end

        d[:warnings] = warn
        d
      end

      # Daftar masalah konsistensi satu baris dimensi (kosong = sehat).
      # Dipakai self test; juga menangkap salah ketik katalog.
      def bad_rows(d)
        bad = []
        bad << 'D<=0' unless d[:D].to_f > 0.0
        bad << 'k<=0' unless d[:k].to_f > 0.0
        bad << 'b<=0' unless d[:b].to_f > 0.0
        bad << 'n<4' if d[:n].to_i < 4
        bad << 'd2<=0' unless d[:d2].to_f > 0.0
        bad << 'lubang keluar dari D' if d[:k].to_f + d[:d2].to_f > d[:D].to_f
        unless d[:type] == :blff
          bad << 'bore kena lubang' if d[:d1].to_f >= d[:k].to_f - d[:d2].to_f
        end
        if d[:n].to_i >= 4 && d[:k].to_f > 0.0
          chord = 2.0 * (d[:k].to_f / 2.0) * Math.sin(Math::PI / d[:n].to_i)
          bad << 'lubang berdempetan' if chord <= d[:d2].to_f
        end
        if d[:type] == :wnrf
          bad << 'd3<=d1' if d[:d3].to_f <= d[:d1].to_f
          bad << 'd4>k-d2' if d[:d4].to_f > d[:k].to_f - d[:d2].to_f
          bad << 'leher negatif' if d[:h1].to_f - d[:h2].to_f <= d[:f].to_f + d[:b].to_f
          bad << 's<=0' unless d[:s].to_f > 0.0
        end
        bad
      end

      def fmt(v, dec = 2)
        s = format('%.' + dec.to_s + 'f', v.to_f).sub(/0+$/, '').sub(/\.$/, '')
        s.empty? ? '0' : s
      end

      def table_for(type)
        type == :wnrf ? WNECK : PLATE
      end

      # daftar DN yang tersedia untuk kombinasi ini
      def dns(type, pn)
        rows = table_for(type)[pn.to_i]
        return [] if rows.nil?
        rows.map { |r| r[0].to_i }.sort
      end

      # Data untuk dialog (JSON). Semua nilai mm.
      def js_data
        out = {}
        PN_LIST.each do |pn|
          out[pn.to_s] = {}
          [:sop, :blff, :wnrf].each do |type|
            list = []
            dns(type, pn).each do |dn|
              a = dims(type, pn, dn, :iso)
              next if a.nil?
              b = dims(type, pn, dn, :din)
              row = {
                'dn' => dn, 'D' => a[:D], 'k' => a[:k], 'b' => a[:b],
                'n' => a[:n], 'd2' => a[:d2],
                'd1_iso' => a[:d1],
                'd1_din' => (b.nil? ? nil : b[:d1]),
                'w_iso' => a[:warnings].join(' | '),
                'w_din' => (b.nil? ? '' : b[:warnings].join(' | '))
              }
              if type == :wnrf
                row['s']  = a[:s]
                row['h1'] = a[:h1]
                row['h2'] = a[:h2]
                row['d4'] = a[:d4]
                row['f']  = a[:f]
                row['r']  = a[:r]
                row['d3_iso'] = a[:d3]
                row['d3_din'] = (b.nil? ? nil : b[:d3])
              end
              list << row
            end
            out[pn.to_s][type.to_s] = list
          end
        end
        out
      end
    end
  end
end