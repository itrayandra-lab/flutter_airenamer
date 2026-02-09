# Fix: Regex Backreference Bug

## Masalah
Video dan file lainnya tidak bisa dibuka karena path berubah dari:
```
C:\Users\user\Desktop\FOLDER ROOT\WEB-DEVELOPMENT-2026-02-07-005.mp4
```
Menjadi:
```
C:\Users\user\Desktop\FOLDER ROOT\WEB-DEVELOPMENT-2026-02-07-005$1
```

## Penyebab
Penggunaan `r'$1'` dalam `replaceAll()` yang salah. Di Dart, `$` dalam raw string tetap diinterpretasi sebagai string interpolation, bukan sebagai regex backreference.

## Solusi
Mengubah semua `r'$1'` menjadi `r'\$1'` untuk escape karakter `$` dengan benar.

### File yang Diperbaiki:
1. `lib/screens/database_viewer_screen.dart` - 4 lokasi
2. `lib/widgets/file_viewer_overlay.dart` - 4 lokasi  
3. `lib/utils/database_cleaner.dart` - 2 lokasi

## Cara Kerja
- **Salah**: `r'$1'` → Dart menginterpretasi `$1` sebagai variabel
- **Benar**: `r'\$1'` → Regex backreference yang valid untuk grup capture pertama

## Testing
Setelah perbaikan, file dengan ekstensi normal seperti `.mp4`, `.txt`, dll akan dibuka dengan benar tanpa path corruption.
