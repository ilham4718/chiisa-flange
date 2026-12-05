Chiisa Flange v0.1.10
=====================

Generator flange DIN (PN10 / PN16) untuk SketchUp.
Menu: Extensions > Chiisa Flange
Tombol toolbar "Chiisa Flange" (ikon flange tampak atas) langsung membuka panel.

TIPE
  SOP   slip-on plate, flat face, ada bore
  BLFF  blind plate, flat face, tanpa bore
  WNRF  welded neck, raised face, bore + leher + bevel tumpul

SATUAN
  Input tabel dalam mm. Hasil grup SketchUp.
  Sumbu flange = +Z. Muka gasket di z = 0.
  WNRF: bodi ke +Z, jadi leher menghadap atas.

SUMBER DATA
  Fluid-Tec "Flanges Master Catalog", halaman 33-36
  (DIN 2501-1 / DIN EN 1092-1), DN10 .. DN300.
  Ini data KATALOG, bukan salinan teks standar. Sebelum dipakai untuk
  produksi, cocokkan lagi dengan teks standar atau katalog supplier lain.

KOREKSI DATA
  Katalog punya beberapa sel yang jelas salah ketik; semuanya sudah
  dikoreksi di data.rb dan dicatat:
    - d1 DN80 PN10/PN16 : 8.9   -> 88.9 mm
    - d1 DN65 PN16      : 7.1   -> 73.1 mm
    - d1 DN80 PN16      : 90.3  -> 88.9 mm
    - d4 WNRF PN16 DN100..300: kolom katalog tergeser satu baris
      (188/212/268/320/378/438). Dipakai pola PN10:
      158/188/212/268/320/370. Ini ASUMSI - muka gasket PN10 dan PN16
      biasanya berdiameter sama, tapi belum dicek ke teks standar.
  Kalau kamu punya teks standar resmi, ganti angka di data.rb; semua
  modul lain membaca dari situ.

GEOMETRI
  Profil setengah potongan (r,z) diputar penuh (mesh benda putar),
  bukan Follow Me, jadi hasilnya langsung solid tanpa tepi terbuka.
  Lubang baut dipotong dengan boolean grup (SketchUp Pro/Make 2016+).
  Kalau boolean gagal, flange tetap terbentuk tanpa lubang + peringatan.

  Setelah membangun, volume hasil dibandingkan dengan hitungan analitik
  (Pappus + volume lubang). Selisih >5% jadi catatan, >25% dianggap
  mencurigakan.

BATAS v0.1.0
  - Fillet r pada sambungan leher WNRF belum dimodelkan (sudut tajam).
  - Ujung leher WNRF rata, belum ada bevel las 37.5 derajat.
  - Belum ada flange ANSI B16.5 / JIS B2220 / SAE (katalognya ada di PDF
    yang sama, bisa ditambah kemudian).
  - Belum bisa menempel otomatis ke pipa 3skeng (butuh pemetaan atribut).
  - Raised face hanya untuk WNRF. SOP/BLFF flat face sesuai katalog.

UJI
  _test/test_flange.rb  : uji tabel + geometri murni, tanpa SketchUp.
  _test/test_main.rb    : uji main/builder/dialog dengan stub SketchUp.
  Menu Self Test        : uji yang sama + membangun 3 flange lalu menghapusnya.
  Menu Cek Solid        : laporan solid/volume per tipe (langsung dihapus).

CATATAN BOOLEAN (penting)
  Group#subtract di SketchUp bisa MEMBUANG grup asli dan menaruh hasilnya di
  grup baru. Versi 0.1.0 memegang referensi bodi terus -> error
  "reference to deleted Group". Sejak 0.1.1 bodi dicari ulang lewat entityID
  setiap selesai boolean, bodi dicek solid dulu, dan kalau tetap gagal flange
  dibangun ulang tanpa lubang (bukan setengah jadi).

RIWAYAT
  0.1.0  2026-11-24  rilis pertama: SOP, BLFF, WNRF, PN10/PN16, DN10-300.
  0.1.1  2026-11-24  perbaikan "reference to deleted Group": bodi dicari ulang
                     setelah boolean, cek manifold sebelum memotong, fallback
                     tanpa lubang, opsi "Potong lubang baut", menu Cek Solid.
  0.1.2  2026-11-24  perbaikan menu "Buat Flange" tidak membuka jendela:
                     show_dialog ternyata hanya ada di Dialog, bukan di modul
                     Flange, jadi NoMethodError ditelan SketchUp. Sekarang
                     show_dialog ada di modul dan jendela dipakai ulang.
                     Callback 'info' yang tidak dipakai dibuang.
  0.1.3  2026-11-24  opsi lubang baut jadi tombol ON/OFF yang jelas (checkbox
                     bawaan IE11 nyaris tak bisa dibedakan nyala/mati), status
                     selalu menyebut "tanpa lubang baut" kalau dimatikan,
                     peringatan kalau volume menunjukkan lubang tidak terpotong,
                     opsi "bore tembus" untuk blind diselesaikan sampai jalan.
  0.1.4  2026-11-24  boolean SketchUp 2020 user ternyata membalik/membuang bodi:
                     hasil generate jadi silinder pemotong 5,5 cm3. Sekarang
                     setiap boolean diverifikasi dari perubahan volume, dicoba
                     dua urutan (body-tool lalu tool-body), dan kalau dua-duanya
                     gagal hasilnya flange bersih tanpa lubang + catatan jelas.
                     Tambah menu "Diagnosa Boolean" (uji subtract vs pushpull).
  0.1.5  2026-11-24  BLFF tetap tanpa lubang walau dua urutan boolean dicoba
                     (badan dibuat dari pushpull, bukan mesh putar). Ditambah
                     cara ketiga TANPA Solid Tools: dinding silinder ditabrakkan
                     lewat Entities#intersect_with, lalu tutup atas/bawah di
                     dalam lubang dan dinding di luar pelat dibuang. Tiap cara
                     diverifikasi dari volume; gagal semua = flange utuh tanpa
                     lubang + catatan.
  0.1.6  2026-11-24  SOP dan BLFF sekarang membentuk lubang LANGSUNG tanpa
                     boolean: satu bidang pelat -> lingkaran lubang dibuang ->
                     pushpull setebal pelat. Jadi tidak bergantung pada
                     Group#subtract yang rusak di SketchUp 2020 user.
                     Intersect juga diperbaiki (dinding menonjol ikut dibuang,
                     arah normal dinding dibalik, volume negatif dikoreksi).
  0.1.7  2026-11-24  DN kecil "gagal generate": cek volume bodi memakai
                     pembanding yang salah (bodi utuh dibandingkan dengan
                     volume yang sudah berlubang) -> DN10 ditolak. Sekarang
                     pembandingnya eksplisit. Tiap kegagalan pembentukan lubang
                     menulis catatan langkahnya, dan menu baru "Uji Lubang"
                     melaporkan hasil tiap langkah + volume + solid.
  0.1.8  2026-11-24  Cara potong yang berhasil diingat (urutan boolean terbalik
                     terbukti jalan di SketchUp user), jadi generate berikutnya
                     langsung pakai cara itu. Panel memberi peringatan merah
                     kalau blind dilubangi tengah (bore tembus) - blind standar
                     tidak begitu.
  0.1.10 2026-11-25  Toolbar "Chiisa Flange" dengan ikon flange tampak atas
                     (24 + 32 px) yang langsung membuka panel Generate, jadi
                     tidak perlu buka menu Extensions tiap kali. Toolbar dibuat
                     lebih dulu daripada menu, dan kegagalan toolbar tidak
                     mematikan menu.
  0.1.9  2026-11-24  AKAR MASALAH LUBANG BAUT: bidang pelat dibuat SketchUp
                     menghadap ke BAWAH, sedangkan pencarian bidangku hanya
                     menerima normal +Z -> "bidang pelat tidak ketemu (sisa 1
                     bidang)" dan lubang batal. Sekarang normal diterima dua
                     arah, bidang dibalik ke +Z sebelum pushpull, dan catatan
                     kegagalan menyebut nz/lebar tiap bidang.
