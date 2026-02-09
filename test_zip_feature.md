# Test Plan: Zip/Unzip Feature

## Test Cases

### 1. Zip Folder - Basic
- [ ] Buka Database Viewer
- [ ] Pilih folder kecil (< 10 files)
- [ ] Klik tombol "Zip Folder"
- [ ] Verifikasi progress dialog muncul
- [ ] Verifikasi file .zip terbuat
- [ ] Verifikasi success notification muncul
- [ ] Klik "Open" di notification
- [ ] Verifikasi folder parent terbuka di Explorer

### 2. Zip Folder - Large
- [ ] Pilih folder besar (> 100 files)
- [ ] Klik tombol "Zip Folder"
- [ ] Verifikasi progress dialog muncul
- [ ] Tunggu hingga selesai
- [ ] Verifikasi file .zip terbuat dengan ukuran yang sesuai

### 3. Extract ZIP - Basic
- [ ] Pilih file .zip dari database
- [ ] Verifikasi tombol "Extract ZIP" muncul (hijau)
- [ ] Klik tombol "Extract ZIP"
- [ ] Verifikasi progress dialog muncul
- [ ] Verifikasi folder hasil ekstraksi terbuat
- [ ] Verifikasi success notification muncul
- [ ] Klik "Open" di notification
- [ ] Verifikasi folder hasil terbuka di Explorer

### 4. Extract ZIP - Large
- [ ] Pilih file .zip besar
- [ ] Klik tombol "Extract ZIP"
- [ ] Tunggu hingga selesai
- [ ] Verifikasi semua file ter-extract dengan benar
- [ ] Verifikasi struktur folder dipertahankan

### 5. UI/UX Tests
- [ ] Tombol "Zip Folder" HANYA muncul untuk folder
- [ ] Tombol "Extract ZIP" HANYA muncul untuk file .zip
- [ ] Tombol "Zip Folder" berwarna orange
- [ ] Tombol "Extract ZIP" berwarna hijau
- [ ] Progress dialog tidak bisa di-dismiss
- [ ] Error dialog muncul jika proses gagal

### 6. Edge Cases
- [ ] Zip folder kosong
- [ ] Zip folder dengan nama yang mengandung spasi
- [ ] Zip folder dengan path panjang
- [ ] Extract ZIP yang corrupt
- [ ] Extract ZIP dengan file yang sudah ada (overwrite)
- [ ] Zip folder yang sudah ada file .zip dengan nama sama

### 7. Performance
- [ ] Zip folder 1 MB - harus < 5 detik
- [ ] Zip folder 10 MB - harus < 30 detik
- [ ] Zip folder 100 MB - harus < 2 menit
- [ ] Extract ZIP 1 MB - harus < 5 detik
- [ ] Extract ZIP 10 MB - harus < 30 detik

## Expected Results

### Zip Operation
- File .zip terbuat di lokasi yang sama dengan folder
- Nama file: `[nama_folder].zip`
- Semua file dan subfolder ter-include
- Struktur folder dipertahankan
- File ZIP kompatibel dengan WinRAR/7-Zip

### Extract Operation
- Folder terbuat dengan nama yang sama (tanpa .zip)
- Semua file ter-extract dengan benar
- Struktur folder dipertahankan
- File attributes (modified date, etc) dipertahankan

## Bug Reports
(Catat bug yang ditemukan di sini)

---

## Test Results
- Date: _______
- Tester: _______
- Status: [ ] PASS [ ] FAIL
- Notes: _______
