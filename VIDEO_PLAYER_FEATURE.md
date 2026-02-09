# Fitur Video Player In-App

## Deskripsi
Video player terintegrasi di dalam aplikasi menggunakan WebView dengan HTML5 video player. Video dapat diputar langsung tanpa membuka aplikasi eksternal.

## Cara Menggunakan

### 1. Dari Database Viewer
1. Buka **Database Viewer** dari menu utama
2. Cari atau pilih file video (mp4, webm, avi, mov, mkv, dll)
3. Klik file video tersebut
4. Video player akan terbuka otomatis di dalam aplikasi
5. Gunakan controls untuk play/pause, volume, seek, fullscreen

### 2. Keyboard Shortcuts
- **Space**: Play/Pause
- **Arrow Left**: Mundur 5 detik
- **Arrow Right**: Maju 5 detik
- **Arrow Up**: Volume naik
- **Arrow Down**: Volume turun
- **F**: Fullscreen

## Format Video yang Didukung

### Fully Supported (HTML5 Native)
- ✅ **MP4** (H.264/AAC) - Recommended
- ✅ **WebM** (VP8/VP9)
- ✅ **OGG/OGV** (Theora)

### Partially Supported (Tergantung Codec)
- ⚠️ **AVI** - Tergantung codec yang digunakan
- ⚠️ **MOV** - QuickTime format
- ⚠️ **MKV** - Matroska format

### Not Supported
- ❌ **WMV** - Windows Media Video
- ❌ **FLV** - Flash Video

## Teknologi

### WebView Windows
- **Package**: `webview_windows ^0.4.0`
- **Engine**: Microsoft Edge WebView2 Runtime
- **HTML5**: Native video tag dengan controls

### Features
- **Auto-play**: Video mulai otomatis saat dibuka
- **Controls**: Play, pause, volume, seek, fullscreen
- **Responsive**: Menyesuaikan ukuran layar
- **Dark Theme**: Background hitam untuk pengalaman menonton
- **Error Handling**: Pesan error jika format tidak didukung

## UI/UX

### Video Player Interface
```
┌─────────────────────────────────────┐
│ Video Header                        │
│ • Nama file                         │
│ • Path lengkap                      │
├─────────────────────────────────────┤
│                                     │
│                                     │
│         VIDEO PLAYER                │
│         (HTML5 Controls)            │
│                                     │
│                                     │
├─────────────────────────────────────┤
│ Controls Info                       │
│ (Keyboard shortcuts)                │
└─────────────────────────────────────┘
```

### Close Button
- Tombol X di pojok kanan atas
- Menutup video player dan kembali ke database viewer

## Implementasi

### VideoPlayerWidget
```dart
VideoPlayerWidget(
  videoPath: '/path/to/video.mp4',
  videoName: 'video.mp4',
)
```

### HTML5 Video Player
- Menggunakan `<video>` tag dengan controls
- File URL: `file:///C:/path/to/video.mp4`
- MIME type detection otomatis
- JavaScript untuk keyboard shortcuts

## Performance

### Loading Time
- **Small video (< 10 MB)**: < 2 detik
- **Medium video (10-100 MB)**: 2-5 detik
- **Large video (> 100 MB)**: 5-10 detik

### Playback
- Smooth playback untuk video HD (1080p)
- Support untuk 4K (tergantung hardware)
- Hardware acceleration via WebView2

## Troubleshooting

### Video tidak muncul
1. Pastikan file video masih ada di lokasi yang sama
2. Cek format video (gunakan MP4 H.264 untuk kompatibilitas terbaik)
3. Pastikan WebView2 Runtime terinstall di Windows

### Video lag/stuttering
1. Coba video dengan resolusi lebih rendah
2. Tutup aplikasi lain yang menggunakan banyak resource
3. Update driver graphics card

### Format tidak didukung
1. Convert video ke MP4 (H.264/AAC) menggunakan FFmpeg atau HandBrake
2. Atau gunakan tombol "Open with System App" untuk membuka di VLC/Windows Media Player

## WebView2 Runtime

### Installation
WebView2 Runtime biasanya sudah terinstall di Windows 10/11 modern.

Jika belum terinstall:
1. Download dari: https://developer.microsoft.com/microsoft-edge/webview2/
2. Install "Evergreen Standalone Installer"
3. Restart aplikasi

### Verification
```powershell
# Check if WebView2 is installed
Get-ItemProperty -Path "HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}" -Name pv
```

## Catatan

### Keuntungan In-App Player
- ✅ Tidak perlu aplikasi eksternal
- ✅ Konsisten UI/UX
- ✅ Keyboard shortcuts terintegrasi
- ✅ Cepat (tidak perlu launch aplikasi lain)

### Kekurangan
- ❌ Terbatas pada format yang didukung HTML5
- ❌ Tidak ada advanced features (subtitle, audio track, dll)
- ❌ Memerlukan WebView2 Runtime

### Rekomendasi
- Gunakan in-app player untuk preview cepat
- Untuk video dengan format khusus atau advanced features, gunakan VLC/MPC-HC

## Future Improvements
- [ ] Progress bar dengan timestamp
- [ ] Playback speed control (0.5x, 1x, 1.5x, 2x)
- [ ] Subtitle support (.srt, .vtt)
- [ ] Multiple audio track selection
- [ ] Video thumbnail preview on seek
- [ ] Picture-in-Picture mode
- [ ] Playlist support
- [ ] Remember last position
