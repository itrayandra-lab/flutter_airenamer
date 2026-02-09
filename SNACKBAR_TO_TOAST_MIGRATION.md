# SnackBar to Custom Toast Migration Guide

## Status
✅ **Partially Migrated** - Key functions in home_screen.dart have been migrated

## Migrated Functions

### Home Screen (`lib/screens/home_screen.dart`)
- ✅ Undo operations (Ctrl+Z)
- ✅ Copy files
- ✅ Cut files  
- ✅ Paste files (clipboard empty warning)
- ✅ Directory refresh

## Migration Pattern

### Before (SnackBar):
```dart
ScaffoldMessenger.of(context).showSnackBar(
  const SnackBar(
    content: Text('Operation successful'),
    backgroundColor: Colors.green,
    duration: Duration(seconds: 1),
  ),
);
```

### After (Custom Toast):
```dart
ToastUtils.showSuccess(
  context,
  message: 'Operation successful',
);
```

## Quick Reference

| SnackBar Color | Toast Method | Use Case |
|---------------|--------------|----------|
| `Colors.green` | `ToastUtils.showSuccess()` | Success operations |
| `Colors.red` | `ToastUtils.showError()` | Error messages |
| `Colors.orange` | `ToastUtils.showWarning()` | Warnings, validations |
| `Colors.blue` | `ToastUtils.showInfo()` | Info messages |

## Remaining Files to Migrate

### High Priority
- [ ] `lib/screens/home_screen.dart` - Remaining SnackBars (~15 more)
- [ ] `lib/widgets/description_panel.dart` - Form validations (~8)
- [ ] `lib/screens/settings_screen.dart` - Settings changes (~3)

### Medium Priority
- [ ] `lib/widgets/move_dialog.dart` - Move operations (~3)
- [ ] `lib/screens/database_viewer_screen.dart` - Database operations (~4)

## How to Migrate

1. **Add import** at the top of the file:
   ```dart
   import '../utils/toast_utils.dart';
   ```

2. **Find and replace** SnackBar patterns:
   
   **Success (Green):**
   ```dart
   // Old
   ScaffoldMessenger.of(context).showSnackBar(
     const SnackBar(
       content: Text('Success message'),
       backgroundColor: Colors.green,
     ),
   );
   
   // New
   ToastUtils.showSuccess(context, message: 'Success message');
   ```
   
   **Error (Red):**
   ```dart
   // Old
   ScaffoldMessenger.of(context).showSnackBar(
     SnackBar(
       content: Text('Error: ${error.toString()}'),
       backgroundColor: Colors.red,
     ),
   );
   
   // New
   ToastUtils.showError(context, message: 'Error: ${error.toString()}');
   ```
   
   **Warning (Orange):**
   ```dart
   // Old
   ScaffoldMessenger.of(context).showSnackBar(
     const SnackBar(
       content: Text('Please select a file'),
       backgroundColor: Colors.orange,
     ),
   );
   
   // New
   ToastUtils.showWarning(context, message: 'Please select a file');
   ```
   
   **Info (Blue):**
   ```dart
   // Old
   ScaffoldMessenger.of(context).showSnackBar(
     SnackBar(
       content: Text('Cut ${count} files'),
       backgroundColor: Colors.blue,
     ),
   );
   
   // New
   ToastUtils.showInfo(context, message: 'Cut $count files');
   ```

## Benefits of Custom Toast

✨ **Glassmorphism Design** - Modern, beautiful UI with blur effects  
🎯 **Consistent UX** - Same look across all platforms  
⚡ **Better Performance** - Lightweight, no platform dependencies  
🎨 **Customizable** - Easy to modify colors, icons, positions  
📱 **Cross-platform** - Works on Windows, macOS, Linux, mobile  

## Testing

After migration, test these scenarios:
- [ ] Undo operations (Ctrl+Z)
- [ ] Copy/Cut/Paste files
- [ ] Refresh directory
- [ ] Form validations
- [ ] Error handling
- [ ] Settings changes

## Notes

- Toast automatically dismisses after 2 seconds (success/warning/info) or 3 seconds (error)
- Only one toast shows at a time (new toast replaces old one)
- Toast appears at bottom by default (can be changed to top/center)
- All toasts have glassmorphism effect with blur and transparency
