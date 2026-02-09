# Changelog - Zip/Unzip Feature

## Version 4.0.0 - Zip Feature Added

### ✨ New Features

#### 1. Zip Folder
- Kompresi folder menjadi file ZIP langsung dari Database Viewer
- Progress indicator saat proses kompresi
- Notifikasi sukses dengan quick action untuk membuka folder hasil
- Support untuk folder dengan struktur kompleks dan banyak file

#### 2. Extract ZIP
- Ekstraksi file ZIP langsung dari Database Viewer
- Progress indicator saat proses ekstraksi
- Notifikasi sukses dengan quick action untuk membuka folder hasil
- Mempertahankan struktur folder original

### 📦 New Dependencies
- `archive: ^3.4.10` - Package untuk zip/unzip operations

### 🔧 New Files
1. **lib/services/zip_service.dart**
   - Service untuk handle zip/unzip operations
   - Methods: `zipFolder()`, `unzipFile()`
   - Support progress callback
   - Error handling yang robust

2. **Documentation**
   - `ZIP_FEATURE.md` - Dokumentasi lengkap fitur
   - `test_zip_feature.md` - Test plan
   - `CHANGELOG_ZIP_FEATURE.md` - Changelog ini

### 🎨 UI Changes
**Database Viewer Screen:**
- Tombol "Zip Folder" (orange) untuk folder
- Tombol "Extract ZIP" (green) untuk file .zip
- Progress dialog untuk zip operation
- Progress dialog untuk unzip operation
- Success notification dengan action button

### 🔄 Modified Files
1. **pubspec.yaml**
   - Added: `archive: ^3.4.10`

2. **lib/screens/database_viewer_screen.dart**
   - Added: Import `zip_service.dart`
   - Added: Method `_zipFolder()`
   - Added: Method `_unzipFile()`
   - Added: Widget `_ZipProgressDialog`
   - Added: Widget `_UnzipProgressDialog`
   - Modified: Action buttons section in `_buildDetailsPanel()`

### 🎯 Usage

**Zip Folder:**
```dart
// From Database Viewer
1. Select a folder
2. Click "Zip Folder" button
3. Wait for completion
4. Click "Open" to view result
```

**Extract ZIP:**
```dart
// From Database Viewer
1. Select a .zip file
2. Click "Extract ZIP" button
3. Wait for completion
4. Click "Open" to view result
```

### 🐛 Bug Fixes
- None (new feature)

### ⚡ Performance
- Efficient streaming untuk file besar
- Progress callback untuk user feedback
- Background processing tidak block UI

### 📝 Notes
- File ZIP kompatibel dengan WinRAR, 7-Zip, Windows Explorer
- Struktur folder dipertahankan dalam archive
- Support untuk path dengan spasi dan karakter khusus
- Error handling untuk file corrupt atau permission issues

### 🚀 Future Improvements
- Progress bar dengan persentase real-time
- Pilihan level kompresi
- Batch operations
- Password protection
- Preview ZIP contents
- Custom output location
