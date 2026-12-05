# encoding: UTF-8
# Matematika geometri flange. Modul ini TIDAK memakai API SketchUp,
# jadi bisa diuji headless dengan Ruby biasa.

module Chiisa
  module Flange
    module Revolve
      MM = 1.0 / 25.4 # mm -> inch (satuan internal SketchUp)

      module_function

      # Profil setengah potongan (r, z) dalam mm, tertutup, tanpa titik ganda.
      # z = 0 adalah muka gasket. Untuk WNRF bodi naik ke +Z.
      def profile(d)
        case d[:type]
        when :sop
          ri = d[:d1] / 2.0
          ro = d[:D] / 2.0
          b  = d[:b]
          [[ri, 0.0], [ro, 0.0], [ro, b], [ri, b]]
        when :wnrf
          ri = d[:d1] / 2.0
          rt = ri + d[:s]
          rh = d[:d3] / 2.0
          ro = d[:D] / 2.0
          rf = d[:d4] / 2.0
          f  = d[:f]
          zb = f + d[:b]
          zn = d[:h1] - d[:h2]
          [[ri, 0.0], [ri, d[:h1]], [rt, d[:h1]], [rt, zn],
           [rh, zb], [ro, zb], [ro, f], [rf, f], [rf, 0.0]]
        else
          []
        end
      end

      # Profil blind yang dibor tembus (opsional): cincin, bukan pelat pejal.
      # Blind standar DIN tidak punya bore, jadi ini hanya kalau user minta.
      def blff_profile(d)
        ri = d[:d1].to_f / 2.0
        ro = d[:D].to_f / 2.0
        b  = d[:b].to_f
        [[ri, 0.0], [ro, 0.0], [ro, b], [ri, b]]
      end

      def plate_z(d)
        case d[:type]
        when :wnrf then [d[:f], d[:f] + d[:b]]
        else [0.0, d[:b]]
        end
      end

      # Luas bersambung profil (shoelace, bidang r-z). Bisa negatif.
      def signed_area(pts)
        a = 0.0
        n = pts.length
        n.times do |i|
          j = (i + 1) % n
          a += pts[i][0] * pts[j][1] - pts[j][0] * pts[i][1]
        end
        a / 2.0
      end

      def centroid_r(pts)
        a = signed_area(pts)
        return 0.0 if a.abs < 1.0e-12
        s = 0.0
        n = pts.length
        n.times do |i|
          j = (i + 1) % n
          cr = pts[i][0] * pts[j][1] - pts[j][0] * pts[i][1]
          s += (pts[i][0] + pts[j][0]) * cr
        end
        s / (6.0 * a)
      end

      # Volume benda putar, teorema Pappus: V = 2*pi * A * r_centroid.
      def revolve_volume(pts)
        a = signed_area(pts)
        (2.0 * Math::PI * a * centroid_r(pts)).abs
      end

      def disc_volume(d)
        Math::PI * (d[:D] / 2.0) ** 2 * d[:b]
      end

      def holes_volume(d)
        d[:n].to_i * Math::PI * (d[:d2] / 2.0) ** 2 * d[:b]
      end

      def solid_volume(d)
        v = if d[:type] == :blff
              d[:bore_hole] ? revolve_volume(blff_profile(d)) : disc_volume(d)
            else
              revolve_volume(profile(d))
            end
        v - holes_volume(d)
      end

      def mass_kg(volume_mm3, density = 7.85)
        volume_mm3 / 1000.0 * density / 1000.0
      end

      # Sudut belok di tiap titik profil -> dipakai untuk memutus smoothing.
      def corner_flags(pts, tol_deg = 12.0)
        n = pts.length
        lim = Math.cos(tol_deg * Math::PI / 180.0)
        flags = []
        n.times do |i|
          p0 = pts[(i - 1) % n]
          p1 = pts[i]
          p2 = pts[(i + 1) % n]
          ax = p1[0] - p0[0]
          ay = p1[1] - p0[1]
          bx = p2[0] - p1[0]
          by = p2[1] - p1[1]
          la = Math.sqrt(ax * ax + ay * ay)
          lb = Math.sqrt(bx * bx + by * by)
          if la < 1.0e-9 || lb < 1.0e-9
            flags << true
            next
          end
          cosang = (ax * bx + ay * by) / (la * lb)
          flags << (cosang < lim)
        end
        flags
      end

      # Mesh benda putar.
      # -> { :verts => [[x,y,z]...] mm, :polys => [[i,j,k,l]...], :profile => pts }
      # Urutan titik: indeks = i * seg + j (i = titik profil, j = segmen sudut).
      def mesh(pts, seg)
        p = signed_area(pts) < 0 ? pts.reverse : pts.dup
        n = p.length
        verts = []
        p.each do |pt|
          seg.times do |j|
            th = 2.0 * Math::PI * j / seg
            verts << [pt[0] * Math.cos(th), pt[0] * Math.sin(th), pt[1]]
          end
        end
        polys = []
        n.times do |i|
          i2 = (i + 1) % n
          seg.times do |j|
            j2 = (j + 1) % seg
            polys << [i * seg + j, i2 * seg + j, i2 * seg + j2, i * seg + j2]
          end
        end
        data = { :verts => verts, :polys => polys, :profile => p, :seg => seg }
        # pastikan normal keluar (volume positif)
        data[:polys] = polys.map { |q| q.reverse } if mesh_volume(verts, polys) < 0.0
        data
      end

      def mesh_volume(verts, polys)
        v = 0.0
        polys.each do |q|
          p0 = verts[q[0]]
          p1 = verts[q[1]]
          p2 = verts[q[2]]
          p3 = verts[q[3]]
          v += tet(p0, p1, p2) + tet(p0, p2, p3)
        end
        v
      end

      def tet(a, b, c)
        (a[0] * (b[1] * c[2] - b[2] * c[1]) -
         a[1] * (b[0] * c[2] - b[2] * c[0]) +
         a[2] * (b[0] * c[1] - b[1] * c[0])) / 6.0
      end

      # Setiap sisi mesh harus dipakai tepat dua poligon (tertutup rapat).
      def closed?(polys)
        count = {}
        polys.each do |q|
          q.length.times do |i|
            a = q[i]
            b = q[(i + 1) % q.length]
            key = a < b ? "#{a}_#{b}" : "#{b}_#{a}"
            count[key] = (count[key] || 0) + 1
          end
        end
        count.each_value { |c| return false unless c == 2 }
        true
      end

      # Titik profil kembar -> mesh bakal rusak, jadi dicek terpisah.
      def duplicate_points(pts)
        seen = {}
        dup = []
        pts.each do |pt|
          key = format('%.6f_%.6f', pt[0], pt[1])
          if seen[key]
            dup << pt
          else
            seen[key] = true
          end
        end
        dup
      end
    end
  end
end
