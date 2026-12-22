# Chiisa Flange

Generator flange DIN: SOP, BLFF, dan WNRF untuk PN10/PN16, DN10 sampai DN300.

| Item | Isi |
| --- | --- |
| Versi | 0.1.10 |
| SketchUp | 2016+ |
| Paket | `dist/chiisa_flange_v0.1.10.rbz` |

## Fungsi

- SOP: slip-on plate, flat face, ada bore.
- BLFF: blind plate, flat face, tanpa bore.
- WNRF: welded neck, raised face, bore + leher + bevel tumpul.
- Lubang baut dipotong dengan boolean grup (butuh SketchUp Pro/Make 2016+).
- Sumbu flange +Z, muka gasket di z = 0.

## Cara pakai

1. Extensions > Chiisa Flange (atau tombol toolbar).
2. Pilih tipe, DN, dan rating PN.
3. Isi opsi, lalu Buat.

## Instalasi

1. Tutup SketchUp.
2. Extension Manager > Install Extension -> pilih `dist/chiisa_flange_v0.1.10.rbz`.
3. Atau salin manual: `chiisa_flange.rb` dan folder `chiisa_flange/` ke `%APPDATA%\SketchUp\SketchUp 20XX\SketchUp\Plugins\`.

## Struktur

```text
chiisa_flange.rb           # loader extension
chiisa_flange/          # modul plugin + ikon
_test/                     # uji headless (tanpa SketchUp)
dist/                      # riwayat rbz
```

## Catatan

- Data dari Fluid-Tec "Flanges Master Catalog" halaman 33-36 (DIN 2501-1 / DIN EN 1092-1).
- Data KATALOG, bukan salinan teks standar. Cocokkan lagi dengan teks standar sebelum dipakai produksi.

## Lisensi

MIT, lihat [LICENSE](LICENSE). Bebas dipakai, diubah, dan dibagikan asal atribusi dipertahankan.

Plugin ini tidak resmi dan tidak berafiliasi dengan Trimble Inc. atau SketchUp. Merek dan data katalog yang disebut adalah milik pemiliknya masing-masing.
