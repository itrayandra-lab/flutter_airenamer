import 'package:flutter/material.dart';
import '../services/file_manager_service.dart';
import '../services/api_service.dart';
import '../utils/toast_utils.dart';

class DescriptionPanel extends StatefulWidget {
  final Set<String> selectedFiles;
  final VoidCallback? onClose;
  final VoidCallback? onStartOrganizing;

  const DescriptionPanel({
    super.key,
    required this.selectedFiles,
    this.onClose,
    this.onStartOrganizing,
  });

  @override
  State<DescriptionPanel> createState() => _DescriptionPanelState();
}

class _DescriptionPanelState extends State<DescriptionPanel> {
  final TextEditingController _eventNameController = TextEditingController();
  final TextEditingController _peopleController = TextEditingController();
  final TextEditingController _divisionController = TextEditingController();
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _tagsController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  
  DateTime? _selectedDate;
  List<String> _peopleList = [];
  List<String> _tagsList = [];
  
  // Organization state
  bool _isOrganizing = false;
  List<String> _progressMessages = [];
  String _currentMessage = '';
  double _progress = 0.0;

  @override
  void initState() {
    super.initState();
    // Don't set default date - leave empty
    _selectedDate = null;
  }

  void _updateDateDisplay() {
    if (_selectedDate != null) {
      _dateController.text = '${_selectedDate!.year}-${_selectedDate!.month.toString().padLeft(2, '0')}-${_selectedDate!.day.toString().padLeft(2, '0')}';
    } else {
      _dateController.text = '';
    }
  }

  @override
  void dispose() {
    _eventNameController.dispose();
    _peopleController.dispose();
    _divisionController.dispose();
    _dateController.dispose();
    _tagsController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 350,
      decoration: const BoxDecoration(
        color: Color(0xFF2C2C2E),
        border: Border(
          left: BorderSide(color: Color(0xFF38383A), width: 1),
        ),
      ),
      child: Column(
        children: [
          // Header
          Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Color(0xFF38383A), width: 1),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _isOrganizing ? Icons.auto_fix_high : Icons.folder_open,
                  color: const Color(0xFF0A84FF),
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _isOrganizing ? 'ORGANIZING FILES...' : 'FILE ORGANIZATION SETTINGS',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                if (_isOrganizing)
                  ElevatedButton.icon(
                    onPressed: _stopOrganization,
                    icon: const Icon(
                      Icons.stop,
                      size: 16,
                    ),
                    label: const Text('Stop'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                  )
                else if (!_isOrganizing)
                  IconButton(
                    onPressed: widget.onClose,
                    icon: const Icon(
                      Icons.close,
                      color: Color(0xFF8E8E93),
                      size: 18,
                    ),
                    tooltip: 'Close',
                  ),
              ],
            ),
          ),
          
          // Content
          Expanded(
            child: _isOrganizing ? _buildOrganizingView() : _buildFormView(),
          ),
        ],
      ),
    );
  }

  Widget _buildFormView() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Selected files info
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1E1E),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFF38383A)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.check_circle,
                      color: Color(0xFF0A84FF),
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${widget.selectedFiles.length} files selected',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Organize and categorize selected files',
                  style: TextStyle(
                    color: Color(0xFF8E8E93),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 20),
          
          // Event Name
          _buildFormField(
            label: 'Event Name',
            controller: _eventNameController,
            placeholder: 'Enter event name (e.g., Rapat Koordinasi, Kunjungan Kerja)',
            isRequired: true,
          ),
          
          const SizedBox(height: 16),
          
          // People Involved
          _buildMultiValueField(
            label: 'People Involved',
            controller: _peopleController,
            placeholder: 'Enter people names separated by commas (e.g., Jokowi, Prabowo, Megawati)',
            values: _peopleList,
            maxCount: 20,
            itemName: 'people',
          ),
          
          const SizedBox(height: 16),
          
          // Division
          _buildFormField(
            label: 'Division',
            controller: _divisionController,
            placeholder: 'Enter division name (e.g., HUMAS, PROTOKOL, KESRA)',
            isRequired: true,
          ),
          
          const SizedBox(height: 16),
          
          // Date
          _buildDateField(),
          
          const SizedBox(height: 16),
          
          // Tags / Labels
          _buildMultiValueField(
            label: 'Tags / Labels',
            controller: _tagsController,
            placeholder: 'Enter tags separated by commas (e.g., meeting, official, important)',
            values: _tagsList,
            maxCount: 10,
            itemName: 'tags',
          ),
          
          const SizedBox(height: 16),
          
          // Description
          _buildFormField(
            label: 'Description',
            controller: _descriptionController,
            placeholder: 'Enter additional description or notes...',
            maxLines: 4,
          ),
          
          const SizedBox(height: 20),
          
          // Action buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _clearAllFields,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF8E8E93),
                    side: const BorderSide(color: Color(0xFF38383A)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: const Text('Clear All'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _startOrganizer,
                  icon: const Icon(
                    Icons.auto_fix_high,
                    size: 18,
                  ),
                  label: const Text('Start Organizer'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0A84FF),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOrganizingView() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Progress info
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1E1E),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFF38383A)),
            ),
            child: Column(
              children: [
                // Progress bar
                Container(
                  width: double.infinity,
                  height: 8,
                  decoration: BoxDecoration(
                    color: const Color(0xFF38383A),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: _progress,
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF0A84FF),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${(_progress * 100).toInt()}% Complete',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 16),
          
          // Progress log
          Expanded(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E1E),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF38383A)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Organization Log:',
                    style: TextStyle(
                      color: Color(0xFF8E8E93),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E1E1E),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: const Color(0xFF38383A)),
                      ),
                      child: ListView.builder(
                        padding: const EdgeInsets.all(8),
                        itemCount: _progressMessages.length,
                        itemBuilder: (context, index) {
                          final message = _progressMessages[index];
                          
                          // Parse message type and content
                          IconData icon = Icons.circle;
                          Color iconColor = const Color(0xFF8E8E93);
                          String displayMessage = message;
                          
                          if (message.contains('→')) {
                            // File processing message
                            icon = Icons.insert_drive_file;
                            iconColor = const Color(0xFF0A84FF);
                          } else if (message.contains('Starting') || message.contains('Preparing')) {
                            icon = Icons.play_circle_outline;
                            iconColor = const Color(0xFF0A84FF);
                          } else if (message.contains('Creating folder')) {
                            icon = Icons.folder;
                            iconColor = const Color(0xFFFFCC00);
                          } else if (message.contains('completed') || message.contains('Success')) {
                            icon = Icons.check_circle;
                            iconColor = const Color(0xFF34C759);
                          } else if (message.contains('failed') || message.contains('Error')) {
                            icon = Icons.error;
                            iconColor = const Color(0xFFFF3B30);
                          } else if (message.contains('stopped')) {
                            icon = Icons.stop_circle;
                            iconColor = const Color(0xFFFF9500);
                          }
                          
                          // Clean message from emojis
                          displayMessage = message
                              .replaceAll('✅', '')
                              .replaceAll('❌', '')
                              .replaceAll('🎉', '')
                              .replaceAll('🛑', '')
                              .replaceAll('📁', '')
                              .replaceAll('📄', '')
                              .trim();
                          
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  icon,
                                  size: 14,
                                  color: iconColor,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    displayMessage,
                                    style: const TextStyle(
                                      color: Color(0xFFE5E5E7),
                                      fontSize: 11,
                                      height: 1.4,
                                    ),
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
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

  Widget _buildMultiValueField({
    required String label,
    required TextEditingController controller,
    required String placeholder,
    required List<String> values,
    required int maxCount,
    required String itemName,
    bool isRequired = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (isRequired)
              const Text(
                ' *',
                style: TextStyle(
                  color: Colors.red,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E1E),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFF38383A)),
          ),
          child: TextField(
            controller: controller,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
            ),
            decoration: InputDecoration(
              hintText: placeholder,
              hintStyle: const TextStyle(
                color: Color(0xFF8E8E93),
                fontSize: 13,
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.all(12),
            ),
            onSubmitted: (value) {
              _addValueToList(value.trim(), values, maxCount, controller);
            },
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${values.length}/$maxCount $itemName',
              style: const TextStyle(
                color: Color(0xFF8E8E93),
                fontSize: 11,
              ),
            ),
            Text(
              '• Press Enter to add $itemName',
              style: const TextStyle(
                color: Color(0xFF8E8E93),
                fontSize: 11,
              ),
            ),
          ],
        ),
        // Show list of added items
        if (values.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1E1E),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFF38383A)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Added $itemName:',
                  style: const TextStyle(
                    color: Color(0xFF8E8E93),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                ...values.asMap().entries.map((entry) {
                  final index = entry.key;
                  final value = entry.value;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0A84FF).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: const Color(0xFF0A84FF).withOpacity(0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            value,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: () => _removeValueFromList(index, values),
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: Colors.red.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(2),
                            ),
                            child: const Icon(
                              Icons.close,
                              size: 12,
                              color: Colors.red,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ],
            ),
          ),
        ],
      ],
    );
  }

  void _addValueToList(String value, List<String> targetList, int maxCount, TextEditingController controller) {
    if (value.isNotEmpty && !targetList.contains(value) && targetList.length < maxCount) {
      setState(() {
        targetList.add(value);
        controller.clear(); // Clear input after adding
      });
    } else if (targetList.contains(value)) {
      ToastUtils.showWarning(context, message: '$value already exists in the list');
    } else if (targetList.length >= maxCount) {
      ToastUtils.showWarning(context, message: 'Maximum $maxCount items allowed');
    }
  }

  void _removeValueFromList(int index, List<String> targetList) {
    setState(() {
      targetList.removeAt(index);
    });
  }

  Widget _buildDateField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Date',
          style: TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E1E),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFF38383A)),
                ),
                child: TextField(
                  controller: _dateController,
                  readOnly: true,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Select date',
                    hintStyle: TextStyle(
                      color: Color(0xFF8E8E93),
                      fontSize: 13,
                    ),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.all(12),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              onPressed: _selectDate,
              icon: const Icon(
                Icons.calendar_today,
                size: 16,
              ),
              label: const Text(''),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF38383A),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
                padding: const EdgeInsets.all(12),
                minimumSize: const Size(48, 48),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: Color(0xFF0A84FF),
              onPrimary: Colors.white,
              surface: Color(0xFF2C2C2E),
              onSurface: Colors.white,
            ),
            dialogBackgroundColor: const Color(0xFF2C2C2E),
          ),
          child: child!,
        );
      },
    );
    
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
        _updateDateDisplay();
      });
    }
  }

  void _clearAllFields() {
    _eventNameController.clear();
    _peopleController.clear();
    _divisionController.clear();
    _dateController.clear();
    _tagsController.clear();
    _descriptionController.clear();
    
    // Reset date to null (empty)
    _selectedDate = null;
    _updateDateDisplay();
    
    // Clear lists
    _peopleList.clear();
    _tagsList.clear();
  }

  void _stopOrganization() {
    // Cancel the organization process
    FileManagerService.cancelOrganization('User stopped the process');
    
    // Show confirmation dialog
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2C2C2E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(5),
        ),
        title: const Row(
          children: [
            Icon(
              Icons.stop_circle,
              color: Colors.red,
              size: 24,
            ),
            SizedBox(width: 12),
            Text(
              'Process Stopped',
              style: TextStyle(color: Colors.white),
            ),
          ],
        ),
        content: const Text(
          'The file organization process has been stopped. Files that were already processed will remain in their new locations.',
          style: TextStyle(
            color: Color(0xFF8E8E93),
            fontSize: 14,
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0A84FF),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(5),
              ),
            ),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _startOrganizer() async {
    // Validate required fields
    if (_eventNameController.text.trim().isEmpty) {
      ToastUtils.showWarning(context, message: 'Event Name is required');
      return;
    }

    if (_divisionController.text.trim().isEmpty) {
      ToastUtils.showWarning(context, message: 'Division is required');
      return;
    }

    // Convert selected file paths from Set<String> to List<String>
    final selectedFilePaths = widget.selectedFiles.toList();
    
    if (selectedFilePaths.isEmpty) {
      ToastUtils.showWarning(context, message: 'No files selected for organization');
      return;
    }

    // Check quota before starting
    final filesToProcess = selectedFilePaths.length;
    
    // Show checking quota dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: Card(
          color: Color(0xFF2C2C2E),
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: Color(0xFF0A84FF)),
                SizedBox(height: 16),
                Text(
                  'Checking quota...',
                  style: TextStyle(color: Colors.white),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final quotaResult = await ApiService.checkQuota(filesToProcess);
    
    // Close checking dialog
    if (mounted) Navigator.pop(context);

    if (!quotaResult['success']) {
      // Quota exceeded - show error dialog
      final data = quotaResult['data'];
      if (data != null && data['quota_exceeded'] == true) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: const Color(0xFF2C2C2E),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            title: const Text(
              'Quota Exceeded',
              style: TextStyle(color: Colors.white),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  quotaResult['message'] ?? 'Insufficient quota',
                  style: const TextStyle(color: Colors.white),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1E1E),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      _buildQuotaRow('Files Selected', '${data['files_requested']}'),
                      _buildQuotaRow('Remaining Quota', '${data['remaining_files']}'),
                      _buildQuotaRow('Monthly Limit', '${data['monthly_limit']}'),
                      _buildQuotaRow('Already Processed', '${data['files_processed']}'),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Please upgrade your plan to process more files.',
                  style: TextStyle(color: Color(0xFF8E8E93), fontSize: 13),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Color(0xFF8E8E93)),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  // Open upgrade page - can add url_launcher here
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0A84FF),
                  foregroundColor: Colors.white,
                ),
                child: const Text('Upgrade Plan'),
              ),
            ],
          ),
        );
      } else {
        // Other error
        ToastUtils.showError(context, message: quotaResult['message'] ?? 'Failed to check quota');
      }
      return;
    }

    // Quota is sufficient, proceed with organization
    // Prepare metadata for tracking
    final metadata = {
      'event_name': _eventNameController.text.trim(),
      'division': _divisionController.text.trim(),
      'date': _selectedDate?.toIso8601String(),
      'people': _peopleList,
      'tags': _tagsList,
      'description': _descriptionController.text.trim(),
    };

    // Switch to organizing view
    setState(() {
      _isOrganizing = true;
      _progressMessages.clear();
      _currentMessage = '';
      _progress = 0.0;
    });

    // Notify parent to start real-time refresh
    widget.onStartOrganizing?.call();

    // Start organization process
    final success = await FileManagerService.startFileOrganization(
      selectedFilePaths: selectedFilePaths,
      eventName: _eventNameController.text.trim(),
      division: _divisionController.text.trim(),
      selectedDate: _selectedDate,
      people: _peopleList.isNotEmpty ? _peopleList : null,
      tags: _tagsList.isNotEmpty ? _tagsList : null,
      description: _descriptionController.text.trim().isNotEmpty ? _descriptionController.text.trim() : null,
      onProgress: (message) {
        setState(() {
          _currentMessage = message;
          _progressMessages.add(message);
          
          // Update progress based on message type
          if (message.contains('Starting')) {
            _progress = 0.1;
          } else if (message.contains('Preparing metadata')) {
            _progress = 0.15;
          } else if (message.contains('Analyzing')) {
            _progress = 0.2;
          } else if (message.contains('Creating')) {
            _progress = 0.3;
          } else if (message.contains('Processing')) {
            // Extract progress from message if available
            final match = RegExp(r'\((\d+)/(\d+)\)').firstMatch(message);
            if (match != null) {
              final current = int.parse(match.group(1)!);
              final total = int.parse(match.group(2)!);
              _progress = 0.3 + (0.6 * current / total);
            }
          } else if (message.contains('Embedding metadata')) {
            // Small progress increment for metadata operations
            _progress = _progress + 0.01;
          } else if (message.contains('completed')) {
            _progress = 1.0;
          }
        });
      },
    );

    // Organization completed or cancelled
    if (success) {
      // Track usage to API
      _trackUsageToAPI(filesToProcess, metadata);
      
      await Future.delayed(const Duration(seconds: 2));
      
      ToastUtils.showSuccess(context, message: 'File organization completed successfully!');
      
      // Clear all fields and close panel
      _clearAllFields();
      setState(() {
        _isOrganizing = false;
      });
      
      // Close the description panel and refresh file list
      widget.onClose?.call();
    } else {
      // Check if it was cancelled
      if (FileManagerService.isCancelled) {
        setState(() {
          _isOrganizing = false;
          _currentMessage = '🛑 Organization stopped by user';
        });
        
        await Future.delayed(const Duration(seconds: 2));
        
        // Clear all fields and close panel
        _clearAllFields();
        
        // Close the description panel and refresh file list
        widget.onClose?.call();
      } else {
        setState(() {
          _isOrganizing = false;
          _currentMessage = '❌ Organization failed. Please try again.';
        });
      }
    }
  }

  Widget _buildFormField({
    required String label,
    required TextEditingController controller,
    required String placeholder,
    bool isRequired = false,
    String? helperText,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (isRequired)
              const Text(
                ' *',
                style: TextStyle(
                  color: Colors.red,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E1E),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFF38383A)),
          ),
          child: TextField(
            controller: controller,
            maxLines: maxLines,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
            ),
            decoration: InputDecoration(
              hintText: placeholder,
              hintStyle: const TextStyle(
                color: Color(0xFF8E8E93),
                fontSize: 13,
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.all(12),
            ),
          ),
        ),
        if (helperText != null) ...[
          const SizedBox(height: 4),
          Text(
            helperText,
            style: const TextStyle(
              color: Color(0xFF8E8E93),
              fontSize: 11,
            ),
          ),
        ],
      ],
    );
  }

  void _saveDescription() {
    final description = _descriptionController.text.trim();
    if (description.isEmpty) {
      ToastUtils.showWarning(context, message: 'Please enter a description');
      return;
    }

    // TODO: Implement save description functionality
    // For now, just show success message
    ToastUtils.showSuccess(context, message: 'Description saved for ${widget.selectedFiles.length} files');
    
    _descriptionController.clear();
  }

  // Helper function to build quota information row
  Widget _buildQuotaRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 13),
          ),
          Text(
            value,
            style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  // Track usage to API after successful organization
  void _trackUsageToAPI(int filesProcessed, Map<String, dynamic> metadata) async {
    try {
      final result = await ApiService.trackUsage(filesProcessed, metadata);
      
      if (result['success']) {
        print('✅ Usage tracked successfully: $filesProcessed files');
        
        // Show toast notification
        if (mounted) {
          ToastUtils.showSuccess(context, message: 'Usage tracked: $filesProcessed files processed');
        }
      } else {
        print('❌ Failed to track usage: ${result['message']}');
      }
    } catch (e) {
      print('❌ Error tracking usage: $e');
    }
  }
}
