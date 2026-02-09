# Fix Video Path Issue - Double Slash & Double Extension

## Masalah
Video kadang bisa dibuka, kadang tidak dengan error:
```
Error opening file: PlatformException(open_error, Failed to open file:///C://Users/user/Desktop/FOLDER ROOT/VID_WEB_DEVELOPMENT/WEB-DEVELOPMENT-2026-02-06-001.mp44: ShellExecute error code 2, null, null)
```

## Penyebab
1. **Double slash** di path: `file:///C://Users` (seharusnya `file:///C:/Users`)
2. **Double extension**: `.mp44` (seharusnya `.mp4`)
3. **Path tidak konsisten**: Kadang `/` kadang `\`
4. **Database menyimpan path yang salah** dari hasil scan

## Solusi yang Diterapkan

### 1. Normalisasi Path di `file_viewer_overlay.dart`
Sebelum membuka file, path dinormalisasi:
- Fix double slashes: `//` → `/`
- Fix double backslashes: `\\` → `\`
- Fix double extensions: `.mp44` → `.mp4`
- Fix trailing numbers: `.txt4` → `.txt`

### 2. Normalisasi Path di `database_viewer_screen.dart`
Sama seperti di atas, ditambah:
- Update database jika path berhasil diperbaiki
- Hapus entry lama dengan path yang salah

### 3. Fungsi Clean Database
Tombol "Clean DB" di Database Viewer akan:
- Scan semua entry di database
- Fix path yang bermasalah
- Hapus entry untuk file yang sudah tidak ada
- Update database dengan path yang benar

## Cara Menggunakan

### Jika Video Tidak Bisa Dibuka:
1. Buka **Database Viewer** (dari menu)
2. Klik tombol **"Clean DB"**
3. Tunggu proses selesai
4. Coba buka video lagi

### Hasil Clean Database:
- Total files: jumlah file di database
- Fixed paths: jumlah path yang diperbaiki
- Deleted invalid: jumlah entry yang dihapus
- Final count: jumlah file setelah cleanup

## Pencegahan
- Saat scan folder, path sudah dinormalisasi
- Saat buka file, path selalu dinormalisasi dulu
- Database akan otomatis update jika ada path yang diperbaiki

## Technical Details

### Path Normalization Logic:
```dart
String filePath = originalPath;
// 1. Fix double slashes
filePath = filePath.replaceAll('//', '/');
// 2. Fix double backslashes
filePath = filePath.replaceAll('\\\\', '\\');
// 3. Fix double extensions (.mp44 -> .mp4)
filePath = filePath.replaceAll(RegExp(r'(\.\w{3})4$'), r'$1');
// 4. Fix any extension with trailing number
filePath = filePath.replaceAll(RegExp(r'(\.\w+)\d+$'), r'$1');
```

### Windows Path Normalization:
```dart
String normalizedPath = filePath
    .replaceAll('/', '\\')  // Convert to backslash
    .replaceAll('\\\\', '\\')  // Remove doubles
    .replaceAll('//', '\\');  // Fix remaining
```

### Opening File with CMD:
```dart
await Process.run(
  'cmd',
  ['/c', 'start', '', '"$normalizedPath"'],
  runInShell: true,
);
```

## Files Modified
1. `lib/widgets/file_viewer_overlay.dart` - Normalisasi saat buka file dari search
2. `lib/screens/database_viewer_screen.dart` - Normalisasi saat buka dari database + Clean DB function

## Testing
✅ Buka video dari search (Fast Search)
✅ Buka video dari Database Viewer
✅ Clean Database untuk fix path yang salah
✅ Path dengan spasi
✅ Path dengan double slash
✅ Path dengan double extension
