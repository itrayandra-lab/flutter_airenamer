# Test Guide - Video Player Feature

## Pre-requisites
- [ ] WebView2 Runtime installed (check: Windows Settings > Apps > Microsoft Edge WebView2 Runtime)
- [ ] Sample video files ready (MP4, WebM, AVI, etc)
- [ ] Application built and running

## Quick Test

### 1. Basic Video Playback (MP4)
```
Steps:
1. Open Database Viewer
2. Search for .mp4 file
3. Click on the video file
4. Verify video player opens in overlay
5. Verify video starts playing automatically
6. Verify controls are visible (play/pause, volume, seek bar, fullscreen)

Expected:
✅ Video player opens smoothly
✅ Video plays automatically
✅ Controls work properly
✅ Audio is audible
```

### 2. Keyboard Shortcuts
```
Steps:
1. Open any video
2. Press Space → Video should pause
3. Press Space again → Video should play
4. Press → (right arrow) → Video should skip forward 5 seconds
5. Press ← (left arrow) → Video should skip backward 5 seconds
6. Press ↑ (up arrow) → Volume should increase
7. Press ↓ (down arrow) → Volume should decrease
8. Press F → Video should go fullscreen

Expected:
✅ All keyboard shortcuts work
✅ Visual feedback for actions
```

### 3. Close Video Player
```
Steps:
1. Open any video
2. Click X button in top-right corner
3. Verify overlay closes
4. Verify back to Database Viewer

Expected:
✅ Closes smoothly
✅ No memory leaks
```

### 4. Different Video Formats
```
Test with:
- [ ] MP4 (H.264) - Should work perfectly
- [ ] WebM - Should work
- [ ] AVI - May work (depends on codec)
- [ ] MOV - May work
- [ ] MKV - May work
- [ ] WMV - Likely won't work (show error)

Expected:
✅ Supported formats play
⚠️ Unsupported formats show error message
```

### 5. Large Video File
```
Steps:
1. Open video > 100 MB
2. Verify loading indicator shows
3. Wait for video to load
4. Verify playback is smooth

Expected:
✅ Loading indicator visible
✅ Video loads eventually
✅ Playback is smooth (no stuttering)
```

### 6. Video with Special Characters in Path
```
Steps:
1. Find video with spaces in filename
2. Find video with special chars (é, ñ, etc)
3. Open each video

Expected:
✅ All videos open correctly
✅ Path is properly encoded
```

### 7. Error Handling
```
Test Cases:
a) File not found:
   - Delete video file
   - Try to open from database
   - Expected: Error message "File not found"

b) Unsupported format:
   - Open .wmv or .flv file
   - Expected: Error message about format

c) Corrupted video:
   - Open corrupted video file
   - Expected: Error message from video player
```

## Performance Test

### Loading Time
```
Small video (< 10 MB):
- Expected: < 2 seconds
- Actual: _____ seconds

Medium video (10-100 MB):
- Expected: 2-5 seconds
- Actual: _____ seconds

Large video (> 100 MB):
- Expected: 5-10 seconds
- Actual: _____ seconds
```

### Playback Quality
```
720p video:
- [ ] Smooth playback
- [ ] No frame drops
- [ ] Audio sync

1080p video:
- [ ] Smooth playback
- [ ] No frame drops
- [ ] Audio sync

4K video (if available):
- [ ] Playback quality
- [ ] Frame drops? (acceptable for 4K)
```

### Memory Usage
```
Before opening video:
- Memory: _____ MB

After opening video:
- Memory: _____ MB

After closing video:
- Memory: _____ MB (should return to baseline)
```

## UI/UX Test

### Visual Elements
- [ ] Video header shows filename
- [ ] Video header shows full path
- [ ] Close button (X) is visible
- [ ] Video controls are visible
- [ ] Dark background (black)
- [ ] Controls info text is visible

### Responsiveness
- [ ] Video scales to window size
- [ ] Maintains aspect ratio
- [ ] Fullscreen works properly
- [ ] Exit fullscreen works (ESC key)

### User Experience
- [ ] Auto-play is convenient
- [ ] Controls are intuitive
- [ ] Keyboard shortcuts are helpful
- [ ] Loading indicator is clear
- [ ] Error messages are helpful

## Edge Cases

### 1. Multiple Videos
```
Steps:
1. Open video A
2. Close video A
3. Open video B
4. Verify video B plays correctly

Expected:
✅ No interference between videos
✅ Clean state for each video
```

### 2. Rapid Open/Close
```
Steps:
1. Open video
2. Immediately close (before fully loaded)
3. Repeat 5 times

Expected:
✅ No crashes
✅ No memory leaks
```

### 3. Very Long Video
```
Steps:
1. Open video > 1 hour
2. Seek to middle
3. Seek to end
4. Seek to beginning

Expected:
✅ Seeking works smoothly
✅ No lag
```

### 4. Video in Deep Path
```
Steps:
1. Open video in very deep folder structure
   (e.g., C:\A\B\C\D\E\F\G\H\I\J\video.mp4)

Expected:
✅ Opens correctly
✅ Path displayed properly
```

## Bug Report Template

```
Bug Title: _____________________

Steps to Reproduce:
1. 
2. 
3. 

Expected Behavior:


Actual Behavior:


Video Format: _____
Video Size: _____ MB
Video Resolution: _____
System: Windows _____
WebView2 Version: _____

Screenshots/Logs:


Severity: [ ] Critical [ ] High [ ] Medium [ ] Low
```

## Test Results Summary

**Date:** _____________
**Tester:** _____________
**Build Version:** _____________

### Results
- Total Tests: _____
- Passed: _____ ✅
- Failed: _____ ❌
- Skipped: _____ ⚠️

### Overall Status
- [ ] PASS - Ready for production
- [ ] PASS with minor issues - Can deploy with known issues
- [ ] FAIL - Needs fixes before deployment

### Critical Issues Found
1. 
2. 
3. 

### Recommendations
1. 
2. 
3. 

---

## Automated Test Script (Optional)

```dart
// test/video_player_test.dart
void main() {
  testWidgets('Video player opens and plays', (tester) async {
    // Test implementation
  });
  
  testWidgets('Keyboard shortcuts work', (tester) async {
    // Test implementation
  });
  
  testWidgets('Error handling works', (tester) async {
    // Test implementation
  });
}
```
