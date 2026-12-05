# encoding: UTF-8
# Pembangun geometri flange di SketchUp: mesh benda putar + lubang baut.
#
# PENTING (pelajaran v0.1.1): setelah Group#subtract, SketchUp bisa MEMBUANG
# grup asli dan menaruh hasilnya di grup baru. Jadi referensi bodi tidak boleh
# dipegang terus: setiap habis boolean, bodi dicari ulang dari entityID grup
# yang ada di konteks, di luar daftar grup pemotong.

require 'sketchup.rb'
require File.join(__dir__, 'geom.rb')

module Chiisa
  module Flange
    # dilempar kalau bodi hilang di tengah operasi boolean
    class BodyLost < StandardError; end

    module Builder
      HOLE_SEG = 24
      M = 1.0 / 25.4

      module_function

      # Urutan percobaan: normal dulu, lalu dibalik. Pemenangnya ditentukan
      # oleh volume, bukan asumsi. Kalau dua-duanya gagal, flange tetap jadi
      # tanpa lubang (bukan geometri sampah).
      def build(d, seg, notes, opts = {})
        model = Sketchup.active_model
        return nil if model.nil?

        label = Flange.name_for(d)
        want_holes = (opts.fetch(:holes, true) ? true : false) && d[:n].to_i > 0

        unless want_holes
          return build_once(model, d, seg, notes, label, false, :normal)
        end

        last = []
        # Urutan percobaan. Kalau satu cara sudah terbukti jalan di mesin ini,
        # cara itu dicoba pertama supaya generate berikutnya cepat dan aman.
        order = [:construct, :subtract, :subtract_flipped, :intersect]
        unless @preferred.nil?
          order.delete(@preferred)
          order.unshift(@preferred)
        end

        order.each do |strategy|
          local = []
          g = build_once(model, d, seg, local, label, true, strategy)
          if g
            @preferred = strategy
            notes.concat(local)
            case strategy
            when :construct
              notes << 'lubang dibentuk langsung saat membuat pelat ' \
                       '(tanpa boolean)'
            when :subtract_flipped
              notes << 'lubang dipotong dengan urutan boolean terbalik ' \
                       '(tool.subtract(body))'
            when :intersect
              notes << 'lubang dipotong tanpa boolean (intersect + hapus bidang)'
            end
            return g
          end
          last.concat(local)
        end

        notes.concat(last)
        notes << 'lubang baut dibatalkan: boolean SketchUp tidak bisa dipakai ' \
                 'di sini, flange dibuat tanpa lubang baut'
        build_once(model, d, seg, notes, label, false, :normal)
      end

      # Bangun pelat LANGSUNG dengan lubangnya (tanpa boolean, tanpa intersect):
      # satu bidang atas -> lingkaran lubang dibuang -> pushpull setebal pelat.
      # Hanya untuk SOP dan BLFF (bentuknya pelat rata). WNRF -> false.
      def build_constructed(ents, d, seg, notes)
        unless [:sop, :blff].include?(d[:type])
          notes << 'lubang: tipe ini belum bisa dibentuk langsung'
          return false
        end

        seg = 36 if seg < 12
        z0 = 0.0
        thick = d[:b].to_f
        r_out = d[:D] / 2.0

        outer = ents.add_face(circle_pts(0.0, 0.0, z0, r_out, seg))
        unless outer.is_a?(Sketchup::Face)
          notes << 'lubang: bidang dasar pelat gagal dibuat'
          return false
        end

        if d[:type] == :sop || d[:bore_hole]
          unless punch_disc(ents, 0.0, 0.0, z0, d[:d1] / 2.0, seg)
            notes << 'lubang: cakram bore gagal dibuang'
            return false
          end
        end

        pcd = d[:k] / 2.0
        rad = d[:d2] / 2.0
        n = d[:n].to_i
        n.times do |i|
          ang = 2.0 * Math::PI * i / n
          ok = punch_disc(ents, pcd * Math.cos(ang), pcd * Math.sin(ang),
                          z0, rad, HOLE_SEG)
          unless ok
            notes << format('lubang: cakram baut ke-%d dari %d gagal dibuang',
                            i + 1, n)
            return false
          end
        end

        plate = nil
        ents.grep(Sketchup::Face).each do |f|
          next unless f.normal.z.abs > 0.9
          w = f.bounds.width.to_f / M
          next unless (w - d[:D]).abs < 1.0
          plate = f if plate.nil? || f.area > plate.area
        end
        if plate.nil?
          faces = ents.grep(Sketchup::Face)
          info = faces.map do |f|
            format('nz=%+.2f,w=%.1f', f.normal.z, f.bounds.width.to_f / M)
          end
          notes << format('lubang: bidang pelat tidak ketemu (sisa %d: %s)',
                          faces.length, info.join(' '))
          return false
        end

        begin
          plate.reverse! if plate.normal.z < 0.0
        rescue StandardError
          nil
        end

        begin
          plate.pushpull(thick * M)
        rescue StandardError => e
          notes << 'lubang: pushpull gagal - ' + e.message
          return false
        end

        smooth_generic(ents)
        true
      rescue StandardError => e
        notes << 'lubang: ' + e.class.to_s + ' - ' + e.message
        false
      end

      # Edge datar (z sama) = rusuk tajam; edge vertikal/miring dihaluskan
      # supaya dinding lubang dan silinder luar terlihat bulat.
      def smooth_generic(ents)
        ents.grep(Sketchup::Edge).each do |e|
          a = e.start.position
          b = e.end.position
          flat_ring = (a.z - b.z).abs < 1.0e-9
          e.smooth = !flat_ring
          e.soft = !flat_ring
        end
      end

      # Buang cakram di dalam lingkaran (lubang) pada bidang datar.
      def punch_disc(ents, cx, cy, z, rad, seg)
        pts = []
        seg.times do |j|
          t = 2.0 * Math::PI * j / seg
          pts << pt3(cx + rad * Math.cos(t), cy + rad * Math.sin(t), z)
        end

        begin
          ents.add_circle(pt3(cx, cy, z), ::Geom::Vector3d.new(0.0, 0.0, 1.0),
                          rad * M, seg)
        rescue StandardError
          nil
        end

        disc = find_disc(ents, cx, cy, z, rad)
        if disc.nil?
          # sebagian versi SketchUp tidak memecah bidang lewat add_circle
          begin
            ents.add_face(pts)
          rescue StandardError
            nil
          end
          disc = find_disc(ents, cx, cy, z, rad)
        end
        return false if disc.nil?
        disc.erase!
        true
      end

      def find_disc(ents, cx, cy, z, rad)
        want = Math::PI * rad * rad
        ents.grep(Sketchup::Face).find do |f|
          c = f.bounds.center
          f.normal.z.abs > 0.9 &&
            (c.x / M - cx).abs < 0.5 && (c.y / M - cy).abs < 0.5 &&
            (c.z / M - z).abs < 0.5 &&
            (f.area * (1.0 / M) * (1.0 / M) - want).abs < want * 0.5
        end
      end

      # Dipakai uji: lupakan cara yang terakhir berhasil.
      def reset_preferred
        @preferred = nil
      end

      def build_once(model, d, seg, notes, label, want_holes, strategy = :subtract)
        model.start_operation('Chiisa Flange: ' + label, true)
        body = nil
        begin
          body = model.active_entities.add_group

          constructed = false
          if want_holes && strategy == :construct
            if build_constructed(body.entities, d, seg, notes)
              constructed = true
            else
              model.abort_operation
              return nil
            end
          elsif d[:type] == :blff && !d[:bore_hole]
            build_disc(body.entities, d, seg)
          else
            pts = (d[:type] == :blff) ? Revolve.blff_profile(d) : Revolve.profile(d)
            build_turned(body.entities, pts, seg)
            smooth(body.entities, pts)
          end

          expect_body = if constructed
                          Revolve.solid_volume(d)
                        else
                          Revolve.solid_volume(d) + Revolve.holes_volume(d)
                        end
          unless body_ok?(body, expect_body, notes, constructed ? 0.04 : 0.10)
            model.abort_operation
            return nil
          end

          if want_holes && !constructed
            body = cut_holes(model, body, d, notes, strategy)
            unless body
              model.abort_operation
              return nil
            end
          end

          body.name = label
          check_geometry(body, d, notes, want_holes)
          body.set_attribute('chiisa_flange', 'params', params(d, seg))

          model.commit_operation
        rescue BodyLost
          begin
            model.abort_operation
          rescue StandardError
            nil
          end
          return nil
        rescue StandardError => e
          begin
            model.abort_operation
          rescue StandardError
            nil
          end
          UI.messagebox('Gagal membuat flange: ' + e.message)
          return nil
        end

        begin
          model.selection.clear
          model.selection.add(body)
        rescue StandardError
          nil
        end
        body
      end

      def params(d, seg)
        h = {
          'type' => d[:type].to_s, 'pn' => d[:pn], 'dn' => d[:dn],
          'bore' => d[:bore].to_s, 'D' => d[:D], 'k' => d[:k], 'b' => d[:b],
          'n' => d[:n], 'd2' => d[:d2], 'd1' => d[:d1], 'seg' => seg,
          'source' => Data::SOURCE
        }
        h['bore_hole'] = true if d[:bore_hole]
        [:s, :r, :h1, :h2, :d3, :d4, :f].each do |key|
          h[key.to_s] = d[key] unless d[key].nil?
        end
        h
      end

      # ------------------------------------------------------------------
      # Bodi
      # ------------------------------------------------------------------
      def build_revolved(ents, d, seg)
        build_turned(ents, Revolve.profile(d), seg)
      end

      def build_turned(ents, pts, seg)
        data = Revolve.mesh(pts, seg)
        add_mesh(ents, data)
        data
      end

      def build_disc(ents, d, seg)
        seg = 36 if seg < 12
        r = d[:D] / 2.0 * M
        pts = []
        seg.times do |i|
          t = 2.0 * Math::PI * i / seg
          pts << ::Geom::Point3d.new(r * Math.cos(t), r * Math.sin(t), 0.0)
        end
        face = ents.add_face(pts)
        raise 'gagal membuat bidang dasar blind flange' unless face.is_a?(Sketchup::Face)
        face.pushpull(d[:b] * M)
        face
      end

      def add_mesh(ents, data)
        verts = data[:verts]
        polys = data[:polys]
        pm = ::Geom::PolygonMesh.new(verts.length, polys.length + 2)
        ids = []
        verts.each do |v|
          ids << pm.add_point(::Geom::Point3d.new(v[0] * M, v[1] * M, v[2] * M))
        end
        polys.each { |p| pm.add_polygon(*p.map { |i| ids[i] }) }
        ents.add_faces_from_mesh(pm, 0)
      end

      # Edge melingkar (r dan z sama) disimpan tajam di sudut profil,
      # edge meridian selalu dihaluskan supaya silinder terlihat bulat.
      def smooth(ents, pts)
        flags = Revolve.corner_flags(pts)
        key_corner = {}
        pts.each_with_index do |pt, i|
          key_corner[cfg(pt[0], pt[1])] = flags[i]
        end

        ents.grep(Sketchup::Edge).each do |e|
          a = e.start.position
          b = e.end.position
          ra = Math.sqrt(a.x * a.x + a.y * a.y) / M
          rb = Math.sqrt(b.x * b.x + b.y * b.y) / M
          za = a.z / M
          zb = b.z / M
          ring = (ra - rb).abs < 1.0e-4 && (za - zb).abs < 1.0e-4
          if ring
            corner = key_corner[cfg(ra, za)]
            e.smooth = !corner
            e.soft = !corner
          else
            e.smooth = true
            e.soft = true
          end
        end
      end

      def cfg(r, z)
        format('%.4f_%.4f', r.to_f, z.to_f)
      end

      # ------------------------------------------------------------------
      # Lubang baut
      # -> grup bodi (bisa beda objek dari yang masuk) atau nil
      # ------------------------------------------------------------------
      def cut_holes(model, body, d, notes, strategy = :subtract)
        return body unless body && valid_entity?(body)

        if strategy == :intersect
          return cut_holes_intersect(model, body, d, notes)
        end

        order = (strategy == :subtract_flipped) ? :flipped : :normal
        ents = model.active_entities

        if !body.respond_to?(:subtract)
          notes << 'SketchUp ini tidak punya boolean grup, lubang baut dilewati'
          return body
        end

        solid = begin
                  body.respond_to?(:manifold?) ? body.manifold? : nil
                rescue StandardError
                  nil
                end
        if solid == false
          notes << 'bodi bukan solid tertutup, lubang baut dilewati ' \
                   '(biar bodi tidak rusak)'
          return body
        end

        # grup yang sudah ada sebelum kita mulai, selain bodi
        z0, z1 = Revolve.plate_z(d)
        rad = d[:d2] / 2.0
        pcd = d[:k] / 2.0
        z_lo = z0 - 1.0
        z_hi = z1 + 1.0
        hole_mm3 = Revolve.holes_volume(d) / d[:n].to_f
        cut = 0

        d[:n].times do |i|
          tool = nil
          prev = volume_mm3(body)
          begin
            tool = ents.add_group
            build_hole_tool(tool, pcd, rad, i, d[:n], z_lo, z_hi)
          rescue StandardError => e
            erase_entity(tool)
            notes << 'pemotong lubang gagal dibuat: ' + e.message
            break
          end

          body = subtract_find(model, body, tool, order)
          erase_entity(tool)

          if body.nil? || !valid_entity?(body)
            notes << format('bodi hilang saat memotong lubang ke-%d', i + 1)
            return nil
          end

          now = volume_mm3(body)
          delta = (prev && now) ? prev - now : nil
          if delta && (delta - hole_mm3).abs > hole_mm3 * 0.5
            notes << format('boolean tidak memotong lubang ke-%d dengan benar ' \
                            '(volume turun %.2f cm3, harus %.2f cm3)',
                            i + 1, delta / 1000.0, hole_mm3 / 1000.0)
            erase_entity(body)
            return nil
          end
          cut += 1
        end

        if cut < d[:n]
          notes << format('%d dari %d lubang baut terpotong', cut, d[:n])
          return nil if cut.zero?
        end
        body
      end

      # Potong lubang TANPA Solid Tools: dinding silinder ditabrakkan ke bodi
      # (Entities#intersect_with), lalu tutup atas/bawah di dalam lubang dan
      # dinding yang menonjol di luar pelat dibuang. Jalan di SketchUp yang
      # Group#subtract-nya tidak berfungsi.
      def cut_holes_intersect(model, body, d, notes)
        return nil unless body && valid_entity?(body)

        ents = body.entities
        z0, z1 = Revolve.plate_z(d)
        pcd = d[:k] / 2.0
        rad = d[:d2] / 2.0
        z_lo = z0 - 2.0
        z_hi = z1 + 2.0
        centers = []

        begin
          d[:n].times do |i|
            ang = 2.0 * Math::PI * i / d[:n]
            cx = pcd * Math.cos(ang)
            cy = pcd * Math.sin(ang)
            centers << [cx, cy]
            add_cylinder_wall(ents, cx, cy, rad, z_lo, z_hi)
          end
        rescue StandardError => e
          notes << 'dinding lubang gagal dibuat: ' + e.message
          return nil
        end

        begin
          ident = ::Geom::Transformation.new
          ents.intersect_with(false, ident, ents, ident, false, ents.to_a)
        rescue StandardError => e
          notes << 'intersect_with gagal: ' + e.message
          return nil
        end

        kill = []
        drop_cap = 0
        drop_wall = 0
        ents.grep(Sketchup::Face).each do |f|
          c = f.bounds.center
          cx = c.x / M
          cy = c.y / M
          cz = c.z / M
          flat = f.normal.z.abs > 0.7

          if flat
            hit = centers.find do |hx, hy|
              Math.hypot(cx - hx, cy - hy) < rad * 0.9
            end
            if hit
              kill << f
              drop_cap += 1
            end
          elsif cz < z0 - 0.5 || cz > z1 + 0.5
            # dinding silinder yang menonjol di luar tebal pelat
            hit = centers.find do |hx, hy|
              (Math.hypot(cx - hx, cy - hy) - rad).abs < rad * 0.6
            end
            if hit
              kill << f
              drop_wall += 1
            end
          end
        end

        begin
          ents.erase_entities(kill) if kill.any?
        rescue StandardError => e
          notes << 'pembersihan lubang gagal: ' + e.message
          return nil
        end

        got = volume_mm3(body)
        exp = Revolve.solid_volume(d)
        return body if got.nil? || exp <= 0.0

        if got < 0.0
          # orientasi bidang terbalik: balik semua, lalu ukur lagi
          ents.grep(Sketchup::Face).each do |f|
            begin
              f.reverse! if f.respond_to?(:reverse!)
            rescue StandardError
              nil
            end
          end
          got = volume_mm3(body)
          return nil if got.nil?
        end

        dev = (got - exp) / exp
        if dev.abs > 0.08
          notes << format('lubang (intersect) belum pas: %.1f vs %.1f cm3 ' \
                          '[tutup %d, dinding %d, bidang %d]',
                          got / 1000.0, exp / 1000.0, drop_cap, drop_wall,
                          ents.grep(Sketchup::Face).length)
          return nil
        end
        body
      end

      # Dinding silinder tanpa tutup, menembus pelat (untuk intersect).
      def add_cylinder_wall(ents, cx, cy, rad, z_lo, z_hi)
        HOLE_SEG.times do |j|
          t1 = 2.0 * Math::PI * j / HOLE_SEG
          t2 = 2.0 * Math::PI * (j + 1) / HOLE_SEG
          x1 = cx + rad * Math.cos(t1)
          y1 = cy + rad * Math.sin(t1)
          x2 = cx + rad * Math.cos(t2)
          y2 = cy + rad * Math.sin(t2)
          # urutan dibalik: normal menghadap ke sumbu lubang (ke dalam rongga),
          # bukan keluar -- kalau keluar, volume bodi jadi negatif.
          ents.add_face([
            ::Geom::Point3d.new(x1 * M, y1 * M, z_lo * M),
            ::Geom::Point3d.new(x1 * M, y1 * M, z_hi * M),
            ::Geom::Point3d.new(x2 * M, y2 * M, z_hi * M),
            ::Geom::Point3d.new(x2 * M, y2 * M, z_lo * M)
          ])
        end
      end

      # Satu langkah boolean + mencari grup hasilnya tanpa menebak-nebak.
      #
      # SketchUp 2020 yang diuji user berperilaku aneh: setelah
      # body.subtract(tool), yang tersisa justru berbentuk silinder pemotong
      # (5,5 cm3), bukan flange (463,5 cm3). Karena itu urutan boleh dibalik
      # (tool.subtract(body)); pemenangnya ditentukan oleh pemeriksaan volume
      # di pemanggil, bukan oleh asumsi soal arti method-nya.
      def subtract_find(model, body, tool, order)
        ents = model.active_entities
        before_ids = ents.grep(Sketchup::Group).map { |g| g.entityID }
        body_id = body.entityID
        tool_id = tool.entityID

        a = (order == :flipped) ? tool : body
        b = (order == :flipped) ? body : tool
        begin
          a.subtract(b)
        rescue StandardError
          return alive_body(ents, body_id)
        end

        alive = ents.grep(Sketchup::Group).select { |g| valid_entity?(g) }
        fresh = alive.reject do |g|
          before_ids.include?(g.entityID) || g.entityID == tool_id
        end
        return fresh.first if fresh.length == 1
        return pick_largest(fresh) if fresh.length > 1
        alive_body(ents, body_id)
      end

      def alive_body(ents, id)
        ents.grep(Sketchup::Group).find do |g|
          valid_entity?(g) && g.entityID == id
        end
      end

      def pick_largest(list)
        best = nil
        best_a = -1.0
        list.each do |g|
          a = begin
                g.bounds.width.to_f * g.bounds.depth.to_f
              rescue StandardError
                0.0
              end
          if a > best_a
            best_a = a
            best = g
          end
        end
        best
      end

      def valid_entity?(thing)
        return false if thing.nil?
        begin
          thing.valid?
        rescue StandardError
          false
        end
      end

      def erase_entity(thing)
        return unless valid_entity?(thing)
        begin
          thing.erase!
        rescue StandardError
          nil
        end
      end

      def volume_mm3(group)
        return nil unless group && valid_entity?(group)
        return nil unless group.respond_to?(:volume)
        begin
          group.volume.to_f / (M ** 3)
        rescue StandardError
          nil
        end
      end

      def build_hole_tool(tool, pcd, rad, index, total, z_lo, z_hi)
        ang = 2.0 * Math::PI * index / total
        cx = pcd * Math.cos(ang)
        cy = pcd * Math.sin(ang)
        pts = []
        HOLE_SEG.times do |j|
          t = 2.0 * Math::PI * j / HOLE_SEG
          pts << ::Geom::Point3d.new((cx + rad * Math.cos(t)) * M,
                                     (cy + rad * Math.sin(t)) * M,
                                     z_lo * M)
        end
        face = tool.entities.add_face(pts)
        raise 'bidang lubang gagal' unless face.is_a?(Sketchup::Face)
        face.pushpull((z_hi - z_lo) * M)
      end

      # ------------------------------------------------------------------
      # Diagnosa boolean: apa yang SEBENARNYA dilakukan SketchUp di mesin ini.
      # Dipakai kalau lubang baut tidak muncul. Hasilnya berupa baris teks.
      # ------------------------------------------------------------------
      def diagnose_boolean
        model = Sketchup.active_model
        return ['Tidak ada model aktif.'] if model.nil?

        out = []
        ents = model.active_entities
        z = ::Geom::Vector3d.new(0.0, 0.0, 1.0)

        out << 'Uji A: Group#subtract (balok 100 - lubang 20 mm)'
        begin
          model.start_operation('Chiisa Flange: diagnosa A', true)
          pre = ents.grep(Sketchup::Group).map { |g| g.entityID }
          box = ents.add_group
          bf = box.entities.add_face([pt3(0, 0, 0), pt3(100, 0, 0),
                                      pt3(100, 100, 0), pt3(0, 100, 0)])
          bf.pushpull(100 * M)
          v_box = (box.volume / (M ** 3) rescue -1.0)
          tool = ents.add_group
          tf = tool.entities.add_face(circle_pts(50, 50, -5, 10, 24))
          tf.pushpull(110 * M)
          v_tool = (tool.volume / (M ** 3) rescue -1.0)
          box_id = box.entityID
          ret = box.subtract(tool)
          out << format('  balok awal     : %.0f mm3', v_box)
          out << format('  pemotong       : %.0f mm3', v_tool)
          out << format('  nilai balik    : %s', ret.class.to_s)
          out << format('  balok asli     : %s',
                        (box.valid? rescue false) ? 'masih ada' : 'DIHAPUS')
          fresh = ents.grep(Sketchup::Group).select do |g|
            valid_entity?(g) && !pre.include?(g.entityID) &&
              g.entityID != box_id
          end
          if fresh.empty?
            out << '  grup hasil     : tidak ada grup baru'
          else
            fresh.each_with_index do |g, i|
              v = (g.volume / (M ** 3) rescue -1.0)
              out << format('  grup hasil %-2d  : %.0f mm3', i + 1, v)
            end
          end
          out << '  harapan        : 1 grup hasil ~968000 mm3'
          model.abort_operation
        rescue StandardError => e
          begin
            model.abort_operation
          rescue StandardError
            nil
          end
          out << ('  GAGAL: ' + e.message)
        end

        out << ''
        out << 'Uji B: pushpull tembus (tanpa boolean)'
        begin
          model.start_operation('Chiisa Flange: diagnosa B', true)
          box = ents.add_group
          bf = box.entities.add_face([pt3(0, 0, 0), pt3(100, 0, 0),
                                      pt3(100, 100, 0), pt3(0, 100, 0)])
          bf.pushpull(100 * M)
          box.entities.add_circle(pt3(50, 50, 100), z, 10 * M, 24)
          disc = box.entities.grep(Sketchup::Face).find do |f|
            next false unless f.normal.z > 0.9
            c = f.bounds.center
            (c.x / M - 50.0).abs < 2.0 && (c.y / M - 50.0).abs < 2.0 &&
              (c.z / M - 100.0).abs < 2.0
          end
          if disc.nil?
            out << '  bidang lingkaran di permukaan atas tidak terbentuk'
          else
            disc.pushpull(-110 * M)
            v = (box.volume / (M ** 3) rescue -1.0)
            solid = (box.manifold? rescue nil)
            out << format('  volume         : %.0f mm3', v)
            out << format('  solid?         : %s', solid.inspect)
            out << '  harapan        : ~968600 mm3 dan solid=true'
          end
          model.abort_operation
        rescue StandardError => e
          begin
            model.abort_operation
          rescue StandardError
            nil
          end
          out << ('  GAGAL: ' + e.message)
        end

        out << ''
        ver = begin
                Sketchup.version.to_s
              rescue StandardError
                '?'
              end
        out << ('SketchUp ' + ver + ' / Chiisa Flange v' + VERSION)
        out
      end

      # Uji cepat pembentukan lubang tanpa boolean: pelat D100 b10, 4 lubang
      # d14 di PCD 60. Hasilnya dilaporkan lalu dihapus.
      def test_holes(seg = 24)
        model = Sketchup.active_model
        return ['Tidak ada model aktif.'] if model.nil?

        d = { :type => :blff, :D => 100.0, :b => 10.0, :k => 60.0,
              :d2 => 14.0, :n => 4, :d1 => 60.0, :bore_hole => false,
              :pn => 10, :dn => 0, :bore => :iso, :warnings => [] }
        want = Math::PI * 50.0 * 50.0 * 10.0 -
               4 * Math::PI * 7.0 * 7.0 * 10.0

        out = ['Uji lubang tanpa boolean (pelat D100 b10, 4 lubang d14)']
        begin
          model.start_operation('Chiisa Flange: uji lubang', true)
          g = model.active_entities.add_group
          notes = []
          ok = build_constructed(g.entities, d, seg, notes)
          out << ('  hasil        : ' + ok.to_s)
          notes.each { |n| out << ('  catatan      : ' + n) }
          faces = g.entities.grep(Sketchup::Face).length
          out << format('  bidang       : %d', faces)
          out << format('  volume       : %.0f mm3', volume_mm3(g).to_f)
          out << format('  harapan      : %.0f mm3 (+-2%%)', want)
          out << ('  solid        : ' + (begin
                                          g.manifold?
                                        rescue StandardError
                                          'tidak bisa dicek'
                                        end).to_s)
          model.abort_operation
        rescue StandardError => e
          begin
            model.abort_operation
          rescue StandardError
            nil
          end
          out << ('  GAGAL: ' + e.class.to_s + ' - ' + e.message)
        end
        out
      end

      def pt3(x, y, z)
        ::Geom::Point3d.new(x * M, y * M, z * M)
      end

      def circle_pts(cx, cy, z, rad, seg)
        list = []
        seg.times do |j|
          t = 2.0 * Math::PI * j / seg
          list << pt3(cx + rad * Math.cos(t), cy + rad * Math.sin(t), z)
        end
        list
      end


      # ------------------------------------------------------------------
      # Pemeriksaan hasil
      # ------------------------------------------------------------------
      # Bodi harus mendekati hitungan analitik SEBELUM dilubangi. Kalau mesh
      # cacat (mis. sesi lain mengubah pembangun profil), lebih baik berhenti
      # daripada menghasilkan silinder aneh.
      def body_ok?(body, exp_mm3, notes, tol = 0.10)
        got = volume_mm3(body)
        return true if got.nil? || got <= 0.0
        return true if exp_mm3 <= 0.0

        dev = (got - exp_mm3) / exp_mm3
        return true if dev.abs <= tol

        notes << format('bodi tidak sesuai hitungan (%.1f vs %.1f cm3)',
                        got / 1000.0, exp_mm3 / 1000.0)
        false
      end

      def check_geometry(group, d, notes, want_holes = true)
        return unless group && group.valid?

        solid = begin
                  group.respond_to?(:manifold?) ? group.manifold? : nil
                rescue StandardError
                  nil
                end
        notes << 'hasil bukan solid tertutup' if solid == false

        return unless group.respond_to?(:volume)

        got = begin
                group.volume.to_f
              rescue StandardError
                nil
              end
        return if got.nil? || got <= 0.0

        exp_mm3 = Revolve.solid_volume(d)
        exp_mm3 += Revolve.holes_volume(d) unless want_holes
        exp = exp_mm3 * (M ** 3)
        dev = (got - exp) / exp
        if want_holes && dev > 0.02
          # lubang baut hilang tapi boolean mengaku sukses: ini yang perlu
          # ketahuan cepat, bukan sekadar "beda sedikit".
          notes << format('lubang baut tampaknya tidak terpotong (volume %+.1f%% ' \
                          'dari analitik, selisih %.1f cm3 = volume %d lubang)',
                          dev * 100.0,
                          (got - exp) / (M ** 3) / 1000.0,
                          d[:n].to_i)
        elsif dev.abs > 0.25
          notes << format('volume meleset %.0f%% dari hitungan analitik (%.1f vs %.1f cm3)',
                          dev * 100.0, got / (M ** 3) / 1000.0, exp_mm3 / 1000.0)
        elsif dev.abs > 0.05
          notes << format('volume beda %.1f%% dari hitungan analitik', dev * 100.0)
        end
      end

      # Laporan diagnosa satu flange: solid?, volume, deviasi.
      def diagnose(d, seg)
        model = Sketchup.active_model
        return nil if model.nil?
        notes = []
        g = build(d, seg, notes, :holes => true)
        return nil if g.nil?
        info = {
          :label => Flange.name_for(d),
          :valid => (begin
                       g.valid?
                     rescue StandardError
                       false
                     end),
          :solid => (begin
                       g.respond_to?(:manifold?) ? g.manifold? : nil
                     rescue StandardError
                       nil
                     end),
          :volume_mm3 => (begin
                           g.volume.to_f / (M ** 3)
                         rescue StandardError
                           nil
                         end),
          :expect_mm3 => Revolve.solid_volume(d),
          :notes => notes
        }
        begin
          model.active_entities.erase_entities(g) if g.valid?
        rescue StandardError
          nil
        end
        info
      end
    end
  end
end
