# Fitur Zip Folder

## Deskripsi
Fitur untuk mengkompresi folder menjadi file ZIP langsung dari aplikasi Raymaizing.

## Cara Menggunakan

### 1. Zip Folder (Dari Database Viewer)
1. Buka **Database Viewer** dari menu utama
2. Cari atau pilih folder yang ingin di-zip
3. Klik folder tersebut untuk membuka detail panel
4. Klik tombol **"Zip Folder"** (tombol oranye dengan icon folder_zip)
5. Tunggu proses kompresi selesai
6. File ZIP akan dibuat di lokasi yang sama dengan folder asli

### 2. Extract ZIP (Dari Database Viewer)
1. Buka **Database Viewer** dari menu utama
2. Cari atau pilih file .zip yang ingin di-extract
3. Klik file tersebut untuk membuka detail panel
4. Klik tombol **"Extract ZIP"** (tombol hijau dengan icon folder_open)
5. Tunggu proses ekstraksi selesai
6. Folder hasil akan dibuat dengan nama yang sama (tanpa .zip)

### 3. Hasil
- File ZIP akan dibuat dengan nama: `[nama_folder].zip`
- Lokasi: Di folder parent yang sama dengan folder asli
- Notifikasi sukses akan muncul dengan opsi untuk membuka folder hasil

## Fitur ZipService

### Zip Folder
```dart
await ZipService.zipFolder(
  sourcePath: '/path/to/folder',
  outputPath: '/path/to/output.zip', // optional
  onProgress: (progress) {
    print('Progress: ${progress * 100}%');
  },
);
```

### Zip File
```dart
await ZipService.zipFolder(
  sourcePath: '/path/to/file.txt',
  outputPath: '/path/to/output.zip', // optional
);
```

### Unzip File
```dart
await ZipService.unzipFile(
  zipPath: '/path/to/archive.zip',
  outputDir: '/path/to/extract', // optional
  onProgress: (progress) {
    print('Progress: ${progress * 100}%');
  },
);
```

## Teknologi
- **Package**: `archive ^3.4.10`
- **Encoding**: ZIP format standar
- **Kompresi**: Otomatis untuk semua file dalam folder
- **Recursive**: Semua subfolder dan file akan di-include

## Catatan
- Proses zip berjalan di background dengan progress indicator
- Folder besar mungkin memerlukan waktu beberapa menit
- File ZIP kompatibel dengan WinRAR, 7-Zip, dan aplikasi zip lainnya
- Struktur folder akan dipertahankan dalam archive

## UI/UX
- **Tombol Zip**: Hanya muncul untuk folder (bukan file)
- **Tombol Extract**: Hanya muncul untuk file .zip
- **Warna Zip**: Orange (#FF9500) untuk membedakan dari aksi lain
- **Warna Extract**: Green (#34C759) untuk aksi ekstraksi
- **Progress Dialog**: Menampilkan animasi loading saat proses zip/unzip
- **Success Notification**: SnackBar hijau dengan tombol "Open" untuk membuka folder hasil
- **Error Handling**: Dialog error jika proses gagal

## Pengembangan Selanjutnya
Fitur yang bisa ditambahkan:
- [ ] Progress bar dengan persentase real-time
- [ ] Pilihan level kompresi (fast, normal, maximum)
- [ ] Batch zip multiple folders
- [x] Unzip langsung dari aplikasi ✓
- [ ] Password protection untuk ZIP
- [ ] Preview isi ZIP sebelum extract
- [ ] Pilih lokasi output untuk zip/unzip
- [ ] Context menu untuk zip/unzip dari file list
