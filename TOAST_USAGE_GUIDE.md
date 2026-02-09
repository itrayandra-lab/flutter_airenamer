# Custom Toast Usage Guide

## Overview
Custom Toast adalah komponen notifikasi yang dapat digunakan di seluruh aplikasi untuk menampilkan pesan kepada user dengan animasi yang smooth dan tampilan yang modern (pill shape/full rounded).

## File Structure
```
lib/
├── widgets/
│   └── custom_toast.dart      # Toast widget component (reusable)
└── utils/
    └── toast_utils.dart        # Toast helper utilities
```

## Basic Usage

### 1. Import Toast Utils
```dart
import '../utils/toast_utils.dart';
```

### 2. Show Toast

#### Success Toast (Green with check icon)
```dart
ToastUtils.showSuccess(
  context,
  message: "Operation completed successfully!",
);
```

#### Error Toast (Red with error icon)
```dart
ToastUtils.showError(
  context,
  message: "Something went wrong!",
);
```

#### Warning Toast (Orange with warning icon)
```dart
ToastUtils.showWarning(
  context,
  message: "Please check your input",
);
```

#### Info Toast (Blue with info icon)
```dart
ToastUtils.showInfo(
  context,
  message: "New update available",
);
```

## Advanced Usage

### Custom Toast with Options
```dart
ToastUtils.showToast(
  context,
  message: "Custom message",
  backgroundColor: Colors.purple,
  textColor: Colors.white,
  duration: const Duration(seconds: 3),
  gravity: ToastGravity.top,  // top, center, or bottom
  icon: Icons.star,
);
```

### Toast Positions
```dart
// Bottom (default)
ToastUtils.showSuccess(context, message: "Bottom toast");

// Top
ToastUtils.showSuccess(
  context, 
  message: "Top toast",
  gravity: ToastGravity.top,
);

// Center
ToastUtils.showSuccess(
  context, 
  message: "Center toast",
  gravity: ToastGravity.center,
);
```

### Custom Duration
```dart
// Short duration (2 seconds - default)
ToastUtils.showSuccess(context, message: "Quick message");

// Long duration (3 seconds)
ToastUtils.showError(
  context,
  message: "Important error message",
  duration: const Duration(seconds: 3),
);

// Very long duration (5 seconds)
ToastUtils.showToast(
  context,
  message: "Very important message",
  duration: const Duration(seconds: 5),
);
```

### Cancel Current Toast
```dart
// Cancel any currently showing toast
ToastUtils.cancel();
```

## Examples in Different Scenarios

### File Operations
```dart
// File copied
ToastUtils.showSuccess(context, message: "File copied to clipboard");

// File deleted
ToastUtils.showSuccess(context, message: "File deleted successfully");

// File operation failed
ToastUtils.showError(context, message: "Failed to delete file");
```

### Form Validation
```dart
// Missing required field
ToastUtils.showWarning(context, message: "Please fill all required fields");

// Invalid input
ToastUtils.showWarning(context, message: "Invalid email format");

// Form submitted
ToastUtils.showSuccess(context, message: "Form submitted successfully");
```

### Network Operations
```dart
// Loading data
ToastUtils.showInfo(context, message: "Loading data...");

// Data loaded
ToastUtils.showSuccess(context, message: "Data loaded successfully");

// Network error
ToastUtils.showError(context, message: "Network connection failed");
```

### User Actions
```dart
// Undo operation
ToastUtils.showSuccess(context, message: "Action undone");

// Settings saved
ToastUtils.showSuccess(context, message: "Settings saved");

// Permission denied
ToastUtils.showWarning(context, message: "Permission denied");
```

## Using Custom Toast Widget Directly

If you need more control, you can use the `CustomToast` widget directly:

```dart
import '../widgets/custom_toast.dart';

// Create overlay entry
final overlayEntry = OverlayEntry(
  builder: (context) => CustomToast(
    message: "Custom toast",
    backgroundColor: Colors.teal,
    textColor: Colors.white,
    gravity: ToastGravity.bottom,
    icon: Icons.favorite,
    onDismiss: () {
      // Handle dismiss
    },
  ),
);

// Insert to overlay
Overlay.of(context).insert(overlayEntry);

// Remove after duration
Future.delayed(const Duration(seconds: 2), () {
  overlayEntry.remove();
});
```

## Design Specifications

- **Shape**: Full rounded (pill shape) with `borderRadius: 100`
- **Padding**: Horizontal 24px, Vertical 12px
- **Font Size**: 16px
- **Font Weight**: 500 (Medium)
- **Icon Size**: 20px
- **Shadow**: Black with 30% opacity, blur 10px, offset (0, 4)
- **Animation**: 300ms fade-in and slide-up

## Color Palette

- **Success**: `#34C759` (Green)
- **Error**: `#FF453A` (Red)
- **Warning**: `#FF9F0A` (Orange)
- **Info**: `#0A84FF` (Blue)

## Best Practices

1. **Keep messages short** - Toast should be readable in 2-3 seconds
2. **Use appropriate type** - Success for positive actions, Error for failures
3. **Don't overuse** - Too many toasts can be annoying
4. **Position wisely** - Bottom is default and least intrusive
5. **Consider duration** - Important messages should stay longer
6. **One at a time** - New toast automatically dismisses the previous one

## Notes

- Toast automatically dismisses after the specified duration
- Only one toast can be shown at a time (new toast replaces old one)
- Toast uses Overlay, so it appears above all other widgets
- Works perfectly on Windows, macOS, Linux, and mobile platforms
