import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/hive_search_service.dart';
import '../utils/toast_utils.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isDeveloperModeEnabled = false;
  bool _isCheckingDeveloperMode = true;
  bool _fastSearchEnabled = false;
  bool _isLoadingFastSearch = true;
  bool _showFastSearchDetails = false;
  bool _showDevModeDetails = false;

  @override
  void initState() {
    super.initState();
    _checkDeveloperMode();
    _loadFastSearchSetting();
  }

  Future<void> _checkDeveloperMode() async {
    try {
      // Check if developer mode is enabled by trying to create a symlink
      final tempDir = Directory.systemTemp;
      final testFile = File('${tempDir.path}/test_file.txt');
      final testLink = Link('${tempDir.path}/test_link');
      
      await testFile.writeAsString('test');
      
      try {
        await testLink.create(testFile.path);
        await testLink.delete();
        setState(() {
          _isDeveloperModeEnabled = true;
          _isCheckingDeveloperMode = false;
        });
      } catch (e) {
        setState(() {
          _isDeveloperModeEnabled = false;
          _isCheckingDeveloperMode = false;
        });
      }
      
      await testFile.delete();
    } catch (e) {
      setState(() {
        _isDeveloperModeEnabled = false;
        _isCheckingDeveloperMode = false;
      });
    }
  }

  Future<void> _openDeveloperSettings() async {
    try {
      await Process.run('start', ['ms-settings:developers'], runInShell: true);
    } catch (e) {
      ToastUtils.showError(context, message: 'Failed to open Developer Settings');
    }
  }

  Future<void> _loadFastSearchSetting() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _fastSearchEnabled = prefs.getBool('fast_search_enabled') ?? false;
      _isLoadingFastSearch = false;
    });
  }

  Future<void> _toggleFastSearch(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('fast_search_enabled', value);
    
    setState(() {
      _fastSearchEnabled = value;
    });
    
    if (value) {
      // Start auto-indexing
      final searchService = HiveSearchService();
      await searchService.initialize();
      
      // Start auto-indexing in background (priority locations + drives)
      searchService.startAutoIndexing();
      
      if (mounted) {
        ToastUtils.showSuccess(context, message: 'Search Mode enabled. Auto-indexing started in background.');
      }
    } else {
      if (mounted) {
        ToastUtils.showWarning(context, message: 'Search Mode disabled. Using standard search.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1E1E1E),
      body: Column(
        children: [
          // Header
          Container(
            height: 60,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            decoration: const BoxDecoration(
              color: Color(0xFF2C2C2E),
              border: Border(
                bottom: BorderSide(color: Color(0xFF38383A), width: 1),
              ),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.settings,
                  color: Color(0xFF0A84FF),
                  size: 24,
                ),
                SizedBox(width: 12),
                Text(
                  'Settings',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          
          // Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Search Settings Section
                  _buildSectionHeader('Search Settings'),
                  const SizedBox(height: 12),
                  
                  // Search Card
                  _buildFastSearchCard(),
                  const SizedBox(height: 20),
                  
                  // System Requirements Section
                  _buildSectionHeader('System Requirements'),
                  const SizedBox(height: 12),
                  
                  // Developer Mode Card
                  _buildDeveloperModeCard(),
                  const SizedBox(height: 20),
                  
                  // About Section
                  _buildSectionHeader('About'),
                  const SizedBox(height: 12),
                  
                  _buildInfoCard(
                    icon: Icons.folder_open,
                    title: 'File Organizer',
                    subtitle: 'Version 4.0.0\nWindows File Manager Application',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _buildFastSearchCard() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF2C2C2E),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: _fastSearchEnabled 
              ? const Color(0xFF34C759) 
              : const Color(0xFF38383A),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          // Main toggle
          InkWell(
            onTap: () {
              setState(() {
                _showFastSearchDetails = !_showFastSearchDetails;
              });
            },
            child: Container(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: (_fastSearchEnabled 
                          ? const Color(0xFF34C759) 
                          : const Color(0xFF8E8E93)).withOpacity(0.2),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Icon(
                      Icons.flash_on,
                      color: _fastSearchEnabled 
                          ? const Color(0xFF34C759) 
                          : const Color(0xFF8E8E93),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Search Mode',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Advanced search engine',
                          style: TextStyle(
                            color: Color(0xFF8E8E93),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_isLoadingFastSearch)
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFF34C759),
                      ),
                    )
                  else
                    Switch(
                      value: _fastSearchEnabled,
                      onChanged: _toggleFastSearch,
                      activeColor: const Color(0xFF34C759),
                    ),
                  const SizedBox(width: 8),
                  Icon(
                    _showFastSearchDetails 
                        ? Icons.keyboard_arrow_up 
                        : Icons.keyboard_arrow_down,
                    color: const Color(0xFF8E8E93),
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
          
          // Details accordion
          if (_showFastSearchDetails)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E1E),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _fastSearchEnabled ? Icons.check_circle : Icons.info_outline,
                          color: _fastSearchEnabled 
                              ? const Color(0xFF34C759) 
                              : const Color(0xFF8E8E93),
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _fastSearchEnabled ? 'Active' : 'Inactive',
                          style: TextStyle(
                            color: _fastSearchEnabled 
                                ? const Color(0xFF34C759) 
                                : const Color(0xFF8E8E93),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _fastSearchEnabled
                          ? 'Advanced Search Mode utilizes an indexing system to deliver instant search results across your entire file collection. The system automatically maintains a searchable database in the background, enabling rapid file discovery without impacting system performance. This search technology is optimized for handling large-scale file repositories with thousands of documents, providing real-time results as you type.'
                          : 'Standard search mode performs direct file system queries for each search operation. While reliable for smaller collections, this method may experience slower response times with extensive file libraries. Enable Advanced Search Mode to leverage indexed database technology for significantly improved search performance, especially beneficial when working with large document repositories or requiring frequent file lookups.',
                      style: const TextStyle(
                        color: Color(0xFF8E8E93),
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDeveloperModeCard() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF2C2C2E),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: _isDeveloperModeEnabled 
              ? const Color(0xFF34C759) 
              : const Color(0xFF38383A),
          width: 1,
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: (_isDeveloperModeEnabled 
                    ? const Color(0xFF34C759) 
                    : const Color(0xFF8E8E93)).withOpacity(0.2),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Icon(
                _isDeveloperModeEnabled ? Icons.check_circle : Icons.info_outline,
                color: _isDeveloperModeEnabled 
                    ? const Color(0xFF34C759) 
                    : const Color(0xFF8E8E93),
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Developer Mode',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _isCheckingDeveloperMode 
                        ? 'Checking status...'
                        : _isDeveloperModeEnabled 
                            ? 'System feature enabled' 
                            : 'System feature disabled',
                    style: TextStyle(
                      color: _isDeveloperModeEnabled 
                          ? const Color(0xFF34C759) 
                          : const Color(0xFF8E8E93),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            if (!_isDeveloperModeEnabled && !_isCheckingDeveloperMode)
              ElevatedButton(
                onPressed: _openDeveloperSettings,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF34C759),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(5),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                ),
                child: const Text('Enable', style: TextStyle(fontSize: 13)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF2C2C2E),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF38383A)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF8E8E93).withOpacity(0.2),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(
              icon,
              color: const Color(0xFF8E8E93),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Color(0xFF8E8E93),
                    fontSize: 13,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}