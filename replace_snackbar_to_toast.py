#!/usr/bin/env python3
"""
Script to replace all SnackBar with Custom Toast in Dart files
"""

import re
import os

def replace_snackbar_in_file(filepath):
    """Replace SnackBar with ToastUtils in a single file"""
    
    with open(filepath, 'r', encoding='utf-8') as f:
        content = f.read()
    
    original_content = content
    
    # Add import if not exists
    if 'import' in content and 'toast_utils.dart' not in content:
        # Find the last import statement
        import_pattern = r"(import\s+['\"].*?['\"];)"
        imports = list(re.finditer(import_pattern, content))
        if imports:
            last_import = imports[-1]
            # Calculate relative path
            if 'lib/screens/' in filepath:
                toast_import = "import '../utils/toast_utils.dart';"
            elif 'lib/widgets/' in filepath:
                toast_import = "import '../utils/toast_utils.dart';"
            else:
                toast_import = "import 'utils/toast_utils.dart';"
            
            insert_pos = last_import.end()
            content = content[:insert_pos] + '\n' + toast_import + content[insert_pos:]
    
    # Pattern 1: Green SnackBar (Success)
    pattern_green = r"ScaffoldMessenger\.of\(context\)\.showSnackBar\(\s*(?:const\s+)?SnackBar\(\s*content:\s*Text\('([^']+)'\),\s*backgroundColor:\s*Colors\.green,?\s*(?:duration:\s*(?:const\s+)?Duration\([^)]+\),?)?\s*\),?\s*\);"
    content = re.sub(pattern_green, r"ToastUtils.showSuccess(context, message: '\1');", content)
    
    # Pattern 2: Red SnackBar (Error)
    pattern_red = r"ScaffoldMessenger\.of\(context\)\.showSnackBar\(\s*(?:const\s+)?SnackBar\(\s*content:\s*Text\('([^']+)'\),\s*backgroundColor:\s*Colors\.red,?\s*(?:duration:\s*(?:const\s+)?Duration\([^)]+\),?)?\s*\),?\s*\);"
    content = re.sub(pattern_red, r"ToastUtils.showError(context, message: '\1');", content)
    
    # Pattern 3: Orange SnackBar (Warning)
    pattern_orange = r"ScaffoldMessenger\.of\(context\)\.showSnackBar\(\s*(?:const\s+)?SnackBar\(\s*content:\s*Text\('([^']+)'\),\s*backgroundColor:\s*Colors\.orange,?\s*(?:duration:\s*(?:const\s+)?Duration\([^)]+\),?)?\s*\),?\s*\);"
    content = re.sub(pattern_orange, r"ToastUtils.showWarning(context, message: '\1');", content)
    
    # Pattern 4: Blue SnackBar (Info)
    pattern_blue = r"ScaffoldMessenger\.of\(context\)\.showSnackBar\(\s*(?:const\s+)?SnackBar\(\s*content:\s*Text\('([^']+)'\),\s*backgroundColor:\s*Colors\.blue,?\s*(?:duration:\s*(?:const\s+)?Duration\([^)]+\),?)?\s*\),?\s*\);"
    content = re.sub(pattern_blue, r"ToastUtils.showInfo(context, message: '\1');", content)
    
    # Pattern 5: SnackBar with dynamic text (green)
    pattern_dynamic_green = r"ScaffoldMessenger\.of\(context\)\.showSnackBar\(\s*SnackBar\(\s*content:\s*Text\(([^)]+)\),\s*backgroundColor:\s*Colors\.green,?\s*(?:duration:\s*(?:const\s+)?Duration\([^)]+\),?)?\s*\),?\s*\);"
    content = re.sub(pattern_dynamic_green, r"ToastUtils.showSuccess(context, message: \1);", content)
    
    # Pattern 6: SnackBar with dynamic text (red)
    pattern_dynamic_red = r"ScaffoldMessenger\.of\(context\)\.showSnackBar\(\s*SnackBar\(\s*content:\s*Text\(([^)]+)\),\s*backgroundColor:\s*Colors\.red,?\s*(?:duration:\s*(?:const\s+)?Duration\([^)]+\),?)?\s*\),?\s*\);"
    content = re.sub(pattern_dynamic_red, r"ToastUtils.showError(context, message: \1);", content)
    
    # Pattern 7: SnackBar with dynamic text (orange)
    pattern_dynamic_orange = r"ScaffoldMessenger\.of\(context\)\.showSnackBar\(\s*SnackBar\(\s*content:\s*Text\(([^)]+)\),\s*backgroundColor:\s*Colors\.orange,?\s*(?:duration:\s*(?:const\s+)?Duration\([^)]+\),?)?\s*\),?\s*\);"
    content = re.sub(pattern_dynamic_orange, r"ToastUtils.showWarning(context, message: \1);", content)
    
    # Pattern 8: SnackBar with dynamic text (blue)
    pattern_dynamic_blue = r"ScaffoldMessenger\.of\(context\)\.showSnackBar\(\s*SnackBar\(\s*content:\s*Text\(([^)]+)\),\s*backgroundColor:\s*Colors\.blue,?\s*(?:duration:\s*(?:const\s+)?Duration\([^)]+\),?)?\s*\),?\s*\);"
    content = re.sub(pattern_dynamic_blue, r"ToastUtils.showInfo(context, message: \1);", content)
    
    # Write back if changed
    if content != original_content:
        with open(filepath, 'w', encoding='utf-8') as f:
            f.write(content)
        print(f"✓ Updated: {filepath}")
        return True
    else:
        print(f"- No changes: {filepath}")
        return False

def main():
    """Main function"""
    dart_files = [
        'lib/screens/home_screen.dart',
        'lib/screens/settings_screen.dart',
        'lib/screens/database_viewer_screen.dart',
        'lib/widgets/description_panel.dart',
        'lib/widgets/move_dialog.dart',
    ]
    
    updated_count = 0
    for filepath in dart_files:
        if os.path.exists(filepath):
            if replace_snackbar_in_file(filepath):
                updated_count += 1
        else:
            print(f"✗ File not found: {filepath}")
    
    print(f"\n{'='*50}")
    print(f"Total files updated: {updated_count}/{len(dart_files)}")
    print(f"{'='*50}")

if __name__ == '__main__':
    main()
