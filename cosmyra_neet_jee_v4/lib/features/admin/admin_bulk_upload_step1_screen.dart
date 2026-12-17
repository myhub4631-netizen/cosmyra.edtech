import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import '../../core/services/supabase_service.dart';
import '../../models/models.dart';
import '../../shared/utils/neet_subject_helper.dart';
import '../../shared/utils/json_question_parser.dart';
import 'admin_bulk_upload_step2_screen.dart';

class AdminBulkUploadStep1Screen extends StatefulWidget {
  final UserProfileModel userProfile;
  final VoidCallback? onBack;
  final Function(Map<String, dynamic> paperDetails)? onProceedToStep2;
  final String? initialWorkflowMode;
  final String? initialPaperId;

  const AdminBulkUploadStep1Screen({
    Key? key,
    required this.userProfile,
    this.onBack,
    this.onProceedToStep2,
    this.initialWorkflowMode,
    this.initialPaperId,
  }) : super(key: key);

  @override
  State<AdminBulkUploadStep1Screen> createState() => _AdminBulkUploadStep1ScreenState();
}

class _AdminBulkUploadStep1ScreenState extends State<AdminBulkUploadStep1Screen> {
  // Workflow Mode: 'create' (default) or 'edit'
  String _workflowMode = 'create';
  String? _selectedEditPaperId;
  Map<String, dynamic>? _selectedEditPaperRecord;
  List<Map<String, dynamic>> _availableEditPapers = [];
  bool _isLoadingEditPapers = false;
  String? _editPapersError;
  final TextEditingController _editPaperSearchCtrl = TextEditingController();
  // Years range from 2029 down to 1988
  static final List<String> availableYears = List<String>.generate(
    2029 - 1988 + 1,
    (index) => (2029 - index).toString(),
  );

  // Form Controllers
  late TextEditingController _paperNameCtrl;
  late TextEditingController _paperCodeCtrl;
  late TextEditingController _questionCountCtrl;
  late TextEditingController _totalMarksCtrl;
  late TextEditingController _durationCtrl;
  late TextEditingController _negativeMarksCtrl;
  late TextEditingController _positiveMarksCtrl;
  late TextEditingController _instructionsCtrl;

  // Dropdown Values
  String _sourceCategory = 'PYQ';
  String _examName = 'NEET';
  String _year = '2026';
  String _phaseSession = 'Phase 1';
  String _paperType = 'Medical (UG)';
  String _language = 'English';
  String _conductingBody = 'NTA';
  String _negativeMarking = 'Yes';
  String? _paperShift;
  String? _difficultyDistribution;
  String _questionOrdering = 'Subject-wise';

  late TextEditingController _testDateTimeCtrl;
  DateTime? _selectedTestDateTime;

  // Test Series Selection State
  String _testSeriesOption = 'existing'; // 'existing' or 'new'
  String _existingTestSeries = '';
  // Test Series Commercial & Metadata Controllers
  late TextEditingController _newTestSeriesCtrl;
  late TextEditingController _testSeriesDescCtrl;
  late TextEditingController _testSeriesBannerCtrl;
  late TextEditingController _testSeriesPriceCtrl;
  late TextEditingController _testSeriesOrigPriceCtrl;
  late TextEditingController _testSeriesPurchaseLinkCtrl;
  late TextEditingController _testSeriesButtonTextCtrl;
  bool _testSeriesIsFree = false;
  bool _testSeriesShowButton = true;
  List<Map<String, dynamic>> _loadedSeriesObjects = [];
  List<String> _availableTestSeriesList = [];

  // Paper Selection State within Test Series
  String _paperOption = 'new'; // 'existing' or 'new'
  String _existingPaper = '';
  List<String> _availablePapersForSelectedSeries = [];
  List<Map<String, dynamic>> _loadedPapersList = [];

  // Dedicated Source Paper State (Distinct from Destination Test Name)
  String _selectedSourcePaperId = '';
  String _selectedSourcePaperName = '';
  String _selectedSourcePaperMode = 'biology';

  // Checkboxes for subjects
  bool _subjectPhysics = true;
  bool _subjectChemistry = true;
  bool _subjectBotany = true;
  bool _subjectZoology = true;
  bool _subjectMathematics = false;

  // Visibility / Available In Multi-Select Checkboxes
  bool _visCustomPractice = true;
  bool _visCustomTest = true;
  bool _visPyqPractice = true;
  bool _visNtaQuestions = true;
  bool _visTestSeries = true;

  // Build Paper Method (for Test Series existing content reuse)
  String _buildPaperMethod = 'existing_pyq'; // 'existing_pyq', 'existing_nta', 'question_bank', 'manual'

  // Upload Method Radio
  String _uploadMethod = 'manual'; // 'manual', 'excel', 'json', 'paste'

  // JSON File Upload State
  List<Map<String, dynamic>> _jsonUploadedQuestions = [];
  String? _jsonFileName;
  String? _jsonErrorMsg;

  // Toggle Switch
  bool _showSectionBreaks = true;

  // Option Bulk Preset State
  String _defaultOptionPreset = '1_2_3_4'; // '1_2_3_4', 'A_B_C_D', '(1)_(2)_(3)_(4)', '(A)_(B)_(C)_(D)', 'blank'

  // Active Sidebar Item tracking
  String _activeSidebarItem = 'Question & Paper Bank';

  // Step 1 Question Source Section State (Existing Content Selection)
  String _questionSourceMode = 'new'; // 'new' or 'existing'
  String _selectedSourceType = 'pyq'; // 'pyq', 'nta', 'qbank', 'qset'
  final List<Map<String, dynamic>> _addedSources = [];
  bool _isLoadingStep1Content = false;

  // Search Controllers for Step 1 Existing Content
  final TextEditingController _step1PyqSearchCtrl = TextEditingController();
  final TextEditingController _step1NtaSearchCtrl = TextEditingController();
  final TextEditingController _step1QBankSearchCtrl = TextEditingController();
  final TextEditingController _step1QSetSearchCtrl = TextEditingController();

  String _step1PyqExamFilter = 'NEET';
  String _step1PyqYearFilter = 'All';
  String _step1PyqSubjectFilter = 'All';
  String _step1PyqPaperTypeFilter = 'All';

  String _step1NtaExamFilter = 'NEET';
  String _step1NtaYearFilter = 'All';
  String _step1NtaSessionFilter = 'All';

  String _step1QBankSubjectFilter = 'Physics';
  String _step1QBankChapterFilter = 'All';
  String _step1QBankDifficultyFilter = 'All';
  final Set<String> _selectedQBankIdsInStep1 = {};

  List<Map<String, dynamic>> _step1PyqPapersList = [];
  List<Map<String, dynamic>> _step1NtaPapersList = [];
  List<Map<String, dynamic>> _step1QBankResults = [];
  List<Map<String, dynamic>> _step1QuestionSetsList = [];

  String _getCanonicalQuestionId(Map<String, dynamic> q) {
    return q['id']?.toString() ??
        q['question_id']?.toString() ??
        q['questionId']?.toString() ??
        'q_${q['question_text']?.toString().hashCode}';
  }

  String _resolveQuestionSubject(Map<String, dynamic> q, {String? exam}) {
    // 1. Direct subject string
    final rawSub = (q['subject'] ?? q['subject_name'])?.toString().trim() ?? '';
    if (rawSub.isNotEmpty && !rawSub.toLowerCase().contains('uuid') && rawSub.length < 35) {
      final mapped = NeetSubjectHelper.getSubjectNameFromId(rawSub, exam: exam);
      if (mapped.isNotEmpty && mapped != rawSub) {
        return mapped;
      }
      final sLower = rawSub.toLowerCase();
      if (sLower.contains('phys')) return 'Physics';
      if (sLower.contains('chem')) return 'Chemistry';
      if (sLower.contains('botan')) return 'Botany';
      if (sLower.contains('zool')) return 'Zoology';
      if (sLower.contains('bio')) return 'Biology';
      if (sLower.contains('math')) return 'Mathematics';
    }

    // 2. Check subject_id
    final rawSubId = (q['subject_id'] ?? q['subjectId'])?.toString().trim() ?? '';
    if (rawSubId.isNotEmpty) {
      final mapped = NeetSubjectHelper.getSubjectNameFromId(rawSubId, exam: exam);
      if (mapped.isNotEmpty && mapped != rawSubId) {
        return mapped;
      }
    }

    // 3. Check section_name / section
    final rawSection = (q['section_name'] ?? q['section'])?.toString().trim() ?? '';
    if (rawSection.isNotEmpty) {
      final sLower = rawSection.toLowerCase();
      if (sLower.contains('phys')) return 'Physics';
      if (sLower.contains('chem')) return 'Chemistry';
      if (sLower.contains('botan')) return 'Botany';
      if (sLower.contains('zool')) return 'Zoology';
      if (sLower.contains('bio')) return 'Biology';
      if (sLower.contains('math')) return 'Mathematics';
    }

    // 4. Sequence-based fallback for NEET official papers
    final bool isNeet = exam == null || exam.toUpperCase().contains('NEET');
    if (isNeet) {
      final rawNum = q['question_number'] ?? q['questionNumber'] ?? q['order_index'] ?? q['sequence_order'];
      final int? qNum = rawNum is num ? rawNum.toInt() : int.tryParse(rawNum?.toString() ?? '');
      if (qNum != null && qNum > 0) {
        if (qNum >= 1 && qNum <= 45) return 'Physics';
        if (qNum >= 46 && qNum <= 90) return 'Chemistry';
        if (qNum >= 91 && qNum <= 180) return 'Biology';
      }
    }

    return 'Unknown';
  }

  Map<String, dynamic> _getSourceSubjectBreakdown(Map<String, dynamic> src) {
    final List rawList = (src['rawQuestions'] as List? ?? src['questions'] as List? ?? []);
    final String exam = (src['exam'] ?? _examName ?? 'NEET').toString();
    final bool isJee = exam.toUpperCase().contains('JEE');

    int physics = 0;
    int chemistry = 0;
    int biology = 0;
    int botany = 0;
    int zoology = 0;
    int mathematics = 0;
    int unknown = 0;

    for (var q in rawList) {
      if (q is! Map) continue;
      final qMap = Map<String, dynamic>.from(q as Map);
      final String sub = _resolveQuestionSubject(qMap, exam: exam);
      if (sub == 'Physics') {
        physics++;
      } else if (sub == 'Chemistry') {
        chemistry++;
      } else if (sub == 'Mathematics') {
        mathematics++;
      } else if (sub == 'Botany') {
        botany++;
        biology++;
      } else if (sub == 'Zoology') {
        zoology++;
        biology++;
      } else if (sub == 'Biology') {
        biology++;
      } else {
        unknown++;
      }
    }

    return {
      'total': rawList.length,
      'physics': physics,
      'chemistry': chemistry,
      'biology': biology,
      'botany': botany,
      'zoology': zoology,
      'mathematics': mathematics,
      'unknown': unknown,
      'isJee': isJee,
    };
  }

  List<Map<String, dynamic>> _filterQuestionsByMode(
    Map<String, dynamic> src,
    String mode, {
    Set<String>? customIds,
  }) {
    final List rawList = (src['rawQuestions'] as List? ?? src['questions'] as List? ?? []);
    final String exam = (src['exam'] ?? _examName ?? 'NEET').toString();
    final List<Map<String, dynamic>> rawQuestions = rawList.map((e) => Map<String, dynamic>.from(e as Map)).toList();

    if (mode == 'full') {
      return rawQuestions;
    } else if (mode == 'physics') {
      return rawQuestions.where((q) => _resolveQuestionSubject(q, exam: exam) == 'Physics').toList();
    } else if (mode == 'chemistry') {
      return rawQuestions.where((q) => _resolveQuestionSubject(q, exam: exam) == 'Chemistry').toList();
    } else if (mode == 'biology') {
      return rawQuestions.where((q) {
        final s = _resolveQuestionSubject(q, exam: exam);
        return s == 'Biology' || s == 'Botany' || s == 'Zoology';
      }).toList();
    } else if (mode == 'mathematics') {
      return rawQuestions.where((q) => _resolveQuestionSubject(q, exam: exam) == 'Mathematics').toList();
    } else if (mode == 'custom') {
      final Set<String> targetIds = customIds ?? (src['customSelectedIds'] as Set<String>? ?? <String>{});
      return rawQuestions.where((q) {
        final id = _getCanonicalQuestionId(q);
        return targetIds.contains(id);
      }).toList();
    }
    return rawQuestions;
  }

  String _getModeDisplayName(String mode) {
    switch (mode) {
      case 'full':
        return 'Full Paper';
      case 'physics':
        return 'Physics Only';
      case 'chemistry':
        return 'Chemistry Only';
      case 'biology':
        return 'Biology Only';
      case 'mathematics':
        return 'Mathematics Only';
      case 'custom':
        return 'Custom Selection';
      default:
        return mode;
    }
  }

  void _setSourceSelectionMode(int idx, String mode) {
    if (idx < 0 || idx >= _addedSources.length) return;
    final src = _addedSources[idx];
    final currentMode = src['selectionMode']?.toString() ?? 'full';
    final customIds = (src['customSelectedIds'] as Set<String>?) ?? <String>{};

    if (mode == 'custom') {
      _openCustomQuestionSelectorModal(idx);
      return;
    }

    if (currentMode == 'custom' && customIds.length > 5) {
      showDialog(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Color(0xFFF59E0B)),
              SizedBox(width: 8),
              Text('Change Selection Mode?'),
            ],
          ),
          content: Text(
            'You currently have ${customIds.length} custom-selected questions in "${src['name']}".\n\n'
            'Switching to ${_getModeDisplayName(mode)} will reset your custom selection.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Keep Custom Selection'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
              onPressed: () {
                Navigator.pop(dialogCtx);
                _applyModeToSource(idx, mode);
              },
              child: const Text('Switch Mode', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
      return;
    }

    _applyModeToSource(idx, mode);
  }

  void _applyModeToSource(int idx, String mode) {
    final src = _addedSources[idx];
    final filtered = _filterQuestionsByMode(src, mode);
    setState(() {
      src['selectionMode'] = mode;
      src['questions'] = filtered;
      src['count'] = filtered.length;
      _questionCountCtrl.text = _allDeduplicatedQuestions.length.toString();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('✓ Selected ${_getModeDisplayName(mode)} (${filtered.length} Qs) from "${src['name']}"'),
        backgroundColor: const Color(0xFF4F46E5),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Set<int> _parseRangeString(String text) {
    final Set<int> numbers = {};
    final parts = text.split(RegExp(r'[,;\s]+'));
    for (var part in parts) {
      final clean = part.trim();
      if (clean.isEmpty) continue;
      if (clean.contains('-')) {
        final rangeParts = clean.split('-');
        if (rangeParts.length == 2) {
          final start = int.tryParse(rangeParts[0].trim());
          final end = int.tryParse(rangeParts[1].trim());
          if (start != null && end != null) {
            final low = start < end ? start : end;
            final high = start < end ? end : start;
            for (int i = low; i <= high; i++) {
              numbers.add(i);
            }
          }
        }
      } else {
        final single = int.tryParse(clean);
        if (single != null) {
          numbers.add(single);
        }
      }
    }
    return numbers;
  }

  void _openCustomQuestionSelectorModal(int srcIdx) {
    if (srcIdx < 0 || srcIdx >= _addedSources.length) return;
    final src = _addedSources[srcIdx];
    final List rawList = (src['rawQuestions'] as List? ?? src['questions'] as List? ?? []);
    final List<Map<String, dynamic>> rawQuestions = rawList.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final String paperName = src['name']?.toString() ?? 'Selected Paper';
    final String exam = (src['exam'] ?? _examName ?? 'NEET').toString();
    final bool isJee = exam.toUpperCase().contains('JEE');

    if (rawQuestions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No questions available in this source paper to select from.'),
          backgroundColor: Color(0xFFEF4444),
        ),
      );
      return;
    }

    final existingCustomIds = (src['customSelectedIds'] as Set<String>?);
    final Set<String> tempSelectedIds = (existingCustomIds != null && existingCustomIds.isNotEmpty)
        ? Set<String>.from(existingCustomIds)
        : (src['selectionMode'] == 'custom'
            ? <String>{}
            : (src['questions'] as List? ?? [])
                .map((q) => _getCanonicalQuestionId(Map<String, dynamic>.from(q as Map)))
                .toSet());

    final breakdown = _getSourceSubjectBreakdown(src);

    final Set<String> availableChapters = {};
    for (var q in rawQuestions) {
      final ch = (q['chapter'] ?? q['chapter_name'] ?? q['chapterTopic'])?.toString().trim() ?? '';
      if (ch.isNotEmpty && ch != 'General') availableChapters.add(ch);
    }
    final List<String> chapterList = ['All', ...availableChapters.toList()..sort()];

    final TextEditingController searchCtrl = TextEditingController();
    final TextEditingController rangeCtrl = TextEditingController();

    String filterSubject = 'All';
    String filterChapter = 'All';
    int currentPage = 0;
    const int pageSize = 25;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final query = searchCtrl.text.trim().toLowerCase();
            final filteredList = rawQuestions.where((q) {
              final sub = _resolveQuestionSubject(q, exam: exam);
              if (filterSubject != 'All') {
                if (filterSubject == 'Biology') {
                  if (sub != 'Biology' && sub != 'Botany' && sub != 'Zoology') return false;
                } else if (sub != filterSubject) {
                  return false;
                }
              }

              if (filterChapter != 'All') {
                final ch = (q['chapter'] ?? q['chapter_name'] ?? q['chapterTopic'])?.toString().trim() ?? '';
                if (ch != filterChapter) return false;
              }

              if (query.isNotEmpty) {
                final qText = (q['question_text'] ?? q['questionText'] ?? '').toString().toLowerCase();
                final rawNum = (q['question_number'] ?? '').toString();
                if (!qText.contains(query) && !rawNum.contains(query)) {
                  return false;
                }
              }
              return true;
            }).toList();

            final totalPages = (filteredList.length / pageSize).ceil().clamp(1, 9999);
            if (currentPage >= totalPages) currentPage = totalPages - 1;
            final startIndex = currentPage * pageSize;
            final endIndex = (startIndex + pageSize).clamp(0, filteredList.length);
            final pageItems = (startIndex < filteredList.length)
                ? filteredList.sublist(startIndex, endIndex)
                : <Map<String, dynamic>>[];

            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              child: Container(
                width: 980,
                height: 720,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(color: Color.fromRGBO(0, 0, 0, 0.15), blurRadius: 24, offset: Offset(0, 8)),
                  ],
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
                      decoration: const BoxDecoration(
                        color: Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                        border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEEF2FF),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.checklist_rounded, color: Color(0xFF4F46E5), size: 22),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        'Custom Questions Selector: $paperName',
                                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEEF2FF),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        exam,
                                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF4F46E5)),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Select exactly which questions to include (${rawQuestions.length} total available in source paper)',
                                  style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              color: tempSelectedIds.isNotEmpty ? const Color(0xFFDCFCE7) : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: tempSelectedIds.isNotEmpty ? const Color(0xFF86EFAC) : const Color(0xFFCBD5E1),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.check_circle_rounded,
                                  size: 16,
                                  color: tempSelectedIds.isNotEmpty ? const Color(0xFF16A34A) : const Color(0xFF64748B),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${tempSelectedIds.length} Selected',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: tempSelectedIds.isNotEmpty ? const Color(0xFF15803D) : const Color(0xFF475569),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          IconButton(
                            icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                            onPressed: () => Navigator.pop(dialogCtx),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                flex: 4,
                                child: SizedBox(
                                  height: 38,
                                  child: TextField(
                                    controller: searchCtrl,
                                    onChanged: (_) => setModalState(() => currentPage = 0),
                                    decoration: InputDecoration(
                                      hintText: 'Search question text or question #...',
                                      hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                                      prefixIcon: const Icon(Icons.search_rounded, size: 18, color: Color(0xFF64748B)),
                                      suffixIcon: searchCtrl.text.isNotEmpty
                                          ? IconButton(
                                              icon: const Icon(Icons.clear_rounded, size: 16),
                                              onPressed: () {
                                                searchCtrl.clear();
                                                setModalState(() => currentPage = 0);
                                              },
                                            )
                                          : null,
                                      contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF4F46E5), width: 1.5)),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 3,
                                child: SizedBox(
                                  height: 38,
                                  child: DropdownButtonFormField<String>(
                                    value: filterSubject,
                                    isExpanded: true,
                                    decoration: InputDecoration(
                                      labelText: 'Subject Filter',
                                      labelStyle: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                                    ),
                                    items: [
                                      DropdownMenuItem(value: 'All', child: Text('All Subjects (${breakdown['total']})', style: const TextStyle(fontSize: 12))),
                                      DropdownMenuItem(value: 'Physics', child: Text('Physics (${breakdown['physics']})', style: const TextStyle(fontSize: 12))),
                                      DropdownMenuItem(value: 'Chemistry', child: Text('Chemistry (${breakdown['chemistry']})', style: const TextStyle(fontSize: 12))),
                                      if (!isJee) ...[
                                        DropdownMenuItem(value: 'Biology', child: Text('Biology (${breakdown['biology']})', style: const TextStyle(fontSize: 12))),
                                        if (breakdown['botany'] > 0)
                                          DropdownMenuItem(value: 'Botany', child: Text('Botany (${breakdown['botany']})', style: const TextStyle(fontSize: 12))),
                                        if (breakdown['zoology'] > 0)
                                          DropdownMenuItem(value: 'Zoology', child: Text('Zoology (${breakdown['zoology']})', style: const TextStyle(fontSize: 12))),
                                      ] else ...[
                                        DropdownMenuItem(value: 'Mathematics', child: Text('Mathematics (${breakdown['mathematics']})', style: const TextStyle(fontSize: 12))),
                                      ],
                                      if (breakdown['unknown'] > 0)
                                        DropdownMenuItem(value: 'Unknown', child: Text('Unclassified (${breakdown['unknown']})', style: const TextStyle(fontSize: 12, color: Color(0xFFB45309)))),
                                    ],
                                    onChanged: (val) {
                                      if (val != null) {
                                        setModalState(() {
                                          filterSubject = val;
                                          currentPage = 0;
                                        });
                                      }
                                    },
                                  ),
                                ),
                              ),
                              if (chapterList.length > 2) ...[
                                const SizedBox(width: 12),
                                Expanded(
                                  flex: 3,
                                  child: SizedBox(
                                    height: 38,
                                    child: DropdownButtonFormField<String>(
                                      value: filterChapter,
                                      isExpanded: true,
                                      decoration: InputDecoration(
                                        labelText: 'Chapter',
                                        labelStyle: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                                      ),
                                      items: chapterList.map((ch) {
                                        return DropdownMenuItem(value: ch, child: Text(ch, style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis));
                                      }).toList(),
                                      onChanged: (val) {
                                        if (val != null) {
                                          setModalState(() {
                                            filterChapter = val;
                                            currentPage = 0;
                                          });
                                        }
                                      },
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              SizedBox(
                                width: 260,
                                height: 34,
                                child: TextField(
                                  controller: rangeCtrl,
                                  style: const TextStyle(fontSize: 12),
                                  decoration: InputDecoration(
                                    hintText: 'Range (e.g. 1-45, 91-180 or 1,2,5)',
                                    hintStyle: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: () {
                                  final numbers = _parseRangeString(rangeCtrl.text);
                                  if (numbers.isNotEmpty) {
                                    setModalState(() {
                                      for (int i = 0; i < rawQuestions.length; i++) {
                                        final q = rawQuestions[i];
                                        final rawNum = q['question_number'];
                                        final int qNum = rawNum is num ? rawNum.toInt() : (int.tryParse(rawNum?.toString() ?? '') ?? (i + 1));
                                        if (numbers.contains(qNum)) {
                                          tempSelectedIds.add(_getCanonicalQuestionId(q));
                                        }
                                      }
                                    });
                                  }
                                },
                                child: const Text('+ Select Range', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                              ),
                              const SizedBox(width: 6),
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFFEF4444),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: () {
                                  final numbers = _parseRangeString(rangeCtrl.text);
                                  if (numbers.isNotEmpty) {
                                    setModalState(() {
                                      for (int i = 0; i < rawQuestions.length; i++) {
                                        final q = rawQuestions[i];
                                        final rawNum = q['question_number'];
                                        final int qNum = rawNum is num ? rawNum.toInt() : (int.tryParse(rawNum?.toString() ?? '') ?? (i + 1));
                                        if (numbers.contains(qNum)) {
                                          tempSelectedIds.remove(_getCanonicalQuestionId(q));
                                        }
                                      }
                                    });
                                  }
                                },
                                child: const Text('- Deselect Range', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                              ),
                              const Spacer(),
                              TextButton.icon(
                                icon: const Icon(Icons.select_all_rounded, size: 16),
                                label: Text('Select All (${filteredList.length})', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                onPressed: () {
                                  setModalState(() {
                                    for (var q in filteredList) {
                                      tempSelectedIds.add(_getCanonicalQuestionId(q));
                                    }
                                  });
                                },
                              ),
                              const SizedBox(width: 4),
                              TextButton.icon(
                                icon: const Icon(Icons.deselect_rounded, size: 16, color: Color(0xFFEF4444)),
                                label: const Text('Deselect All', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFEF4444))),
                                onPressed: () {
                                  setModalState(() {
                                    for (var q in filteredList) {
                                      tempSelectedIds.remove(_getCanonicalQuestionId(q));
                                    }
                                  });
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: filteredList.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.filter_alt_off_rounded, size: 40, color: Color(0xFF94A3B8)),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'No questions match the active filters.',
                                    style: TextStyle(fontSize: 14, color: Color(0xFF64748B)),
                                  ),
                                  const SizedBox(height: 8),
                                  TextButton(
                                    onPressed: () {
                                      setModalState(() {
                                        searchCtrl.clear();
                                        filterSubject = 'All';
                                        filterChapter = 'All';
                                        currentPage = 0;
                                      });
                                    },
                                    child: const Text('Reset Filters'),
                                  ),
                                ],
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                              itemCount: pageItems.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 8),
                              itemBuilder: (context, idx) {
                                final q = pageItems[idx];
                                final canonicalId = _getCanonicalQuestionId(q);
                                final isSelected = tempSelectedIds.contains(canonicalId);
                                final sub = _resolveQuestionSubject(q, exam: exam);
                                final rawNum = q['question_number'];
                                final int qNum = rawNum is num
                                    ? rawNum.toInt()
                                    : (int.tryParse(rawNum?.toString() ?? '') ?? (startIndex + idx + 1));
                                final qText = (q['question_text'] ?? q['questionText'] ?? 'Question #$qNum').toString();
                                final chapter = (q['chapter'] ?? q['chapter_name'] ?? q['chapterTopic'])?.toString() ?? '';

                                Color subColor;
                                if (sub == 'Physics') {
                                  subColor = const Color(0xFF0284C7);
                                } else if (sub == 'Chemistry') {
                                  subColor = const Color(0xFFD97706);
                                } else if (sub == 'Biology' || sub == 'Botany' || sub == 'Zoology') {
                                  subColor = const Color(0xFF059669);
                                } else if (sub == 'Mathematics') {
                                  subColor = const Color(0xFF7C3AED);
                                } else {
                                  subColor = const Color(0xFF64748B);
                                }

                                return InkWell(
                                  onTap: () {
                                    setModalState(() {
                                      if (isSelected) {
                                        tempSelectedIds.remove(canonicalId);
                                      } else {
                                        tempSelectedIds.add(canonicalId);
                                      }
                                    });
                                  },
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: isSelected ? const Color(0xFFF0FDF4) : Colors.white,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: isSelected ? const Color(0xFF86EFAC) : const Color(0xFFE2E8F0),
                                        width: isSelected ? 1.5 : 1.0,
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Checkbox(
                                          value: isSelected,
                                          activeColor: const Color(0xFF16A34A),
                                          onChanged: (val) {
                                            setModalState(() {
                                              if (val == true) {
                                                tempSelectedIds.add(canonicalId);
                                              } else {
                                                tempSelectedIds.remove(canonicalId);
                                              }
                                            });
                                          },
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFF1F5F9),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            '#$qNum',
                                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: subColor.withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            sub,
                                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: subColor),
                                          ),
                                        ),
                                        if (chapter.isNotEmpty && chapter != 'General') ...[
                                          const SizedBox(width: 8),
                                          Container(
                                            constraints: const BoxConstraints(maxWidth: 160),
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFF8FAFC),
                                              borderRadius: BorderRadius.circular(6),
                                              border: Border.all(color: const Color(0xFFE2E8F0)),
                                            ),
                                            child: Text(
                                              chapter,
                                              style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            qText.replaceAll(RegExp(r'\s+'), ' ').trim(),
                                            style: const TextStyle(fontSize: 12, color: Color(0xFF334155), height: 1.4),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          '+${q['marks'] ?? 4} / ${q['negative_marks'] ?? -1}',
                                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF94A3B8)),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                    if (totalPages > 1)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF8FAFC),
                          border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Showing ${startIndex + 1}–${endIndex} of ${filteredList.length} questions',
                              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                            ),
                            Row(
                              children: [
                                OutlinedButton.icon(
                                  icon: const Icon(Icons.chevron_left_rounded, size: 16),
                                  label: const Text('Previous', style: TextStyle(fontSize: 11)),
                                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4)),
                                  onPressed: currentPage > 0
                                      ? () => setModalState(() => currentPage--)
                                      : null,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Page ${currentPage + 1} of $totalPages',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton.icon(
                                  icon: const Icon(Icons.chevron_right_rounded, size: 16),
                                  label: const Text('Next', style: TextStyle(fontSize: 11)),
                                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4)),
                                  onPressed: currentPage < totalPages - 1
                                      ? () => setModalState(() => currentPage++)
                                      : null,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.vertical(bottom: Radius.circular(16)),
                        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            tempSelectedIds.isNotEmpty ? Icons.check_circle_rounded : Icons.info_outline_rounded,
                            size: 16,
                            color: tempSelectedIds.isNotEmpty ? const Color(0xFF16A34A) : const Color(0xFF94A3B8),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            tempSelectedIds.isNotEmpty
                                ? '${tempSelectedIds.length} questions will be imported into destination paper'
                                : 'No questions selected yet',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: tempSelectedIds.isNotEmpty ? const Color(0xFF15803D) : const Color(0xFF64748B),
                            ),
                          ),
                          const Spacer(),
                          OutlinedButton(
                            onPressed: () => Navigator.pop(dialogCtx),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                            ),
                            child: const Text('Cancel'),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton.icon(
                            icon: const Icon(Icons.check_rounded, size: 16),
                            label: Text('Apply Selection (${tempSelectedIds.length} Qs)'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF16A34A),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                            ),
                            onPressed: () {
                              if (tempSelectedIds.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Please select at least 1 question before applying.'),
                                    backgroundColor: Color(0xFFF59E0B),
                                  ),
                                );
                                return;
                              }

                              Navigator.pop(dialogCtx);

                              final filtered = _filterQuestionsByMode(src, 'custom', customIds: tempSelectedIds);
                              setState(() {
                                src['customSelectedIds'] = Set<String>.from(tempSelectedIds);
                                src['selectionMode'] = 'custom';
                                src['questions'] = filtered;
                                src['count'] = filtered.length;
                                _questionCountCtrl.text = _allDeduplicatedQuestions.length.toString();
                              });

                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('✓ Applied ${filtered.length} custom questions from "$paperName"'),
                                  backgroundColor: const Color(0xFF16A34A),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  List<Map<String, dynamic>> get _allDeduplicatedQuestions {
    final Map<String, Map<String, dynamic>> uniqueMap = {};
    for (var src in _addedSources) {
      final qList = src['questions'];
      final String exam = (src['exam'] ?? _examName ?? 'NEET').toString();
      if (qList is List) {
        for (var q in qList) {
          if (q is Map) {
            final qMap = Map<String, dynamic>.from(q as Map);
            final String canonicalId = _getCanonicalQuestionId(qMap);
            final resolvedSub = _resolveQuestionSubject(qMap, exam: exam);
            if (resolvedSub != 'Unknown') {
              qMap['subject'] = resolvedSub;
            }
            if (!uniqueMap.containsKey(canonicalId)) {
              uniqueMap[canonicalId] = qMap;
            }
          }
        }
      }
    }
    return uniqueMap.values.toList();
  }

  int get _rawTotalSelectedCount {
    int total = 0;
    for (var src in _addedSources) {
      final qList = src['questions'];
      if (qList is List) {
        total += qList.length;
      }
    }
    return total;
  }

  Future<void> _loadStep1PyqPapers() async {
    setState(() => _isLoadingStep1Content = true);
    try {
      final res = await SupabaseService.fetchExistingPYQPapers(
        exam: _step1PyqExamFilter == 'All' ? null : _step1PyqExamFilter,
        year: _step1PyqYearFilter == 'All' ? null : _step1PyqYearFilter,
        subject: _step1PyqSubjectFilter == 'All' ? null : _step1PyqSubjectFilter,
        search: _step1PyqSearchCtrl.text.trim(),
      );
      if (mounted) {
        setState(() {
          _step1PyqPapersList = res;
          _isLoadingStep1Content = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingStep1Content = false);
    }
  }

  Future<void> _loadStep1NtaPapers() async {
    setState(() => _isLoadingStep1Content = true);
    try {
      final res = await SupabaseService.fetchExistingNTAPapers(
        exam: _step1NtaExamFilter == 'All' ? null : _step1NtaExamFilter,
        year: _step1NtaYearFilter == 'All' ? null : _step1NtaYearFilter,
        session: _step1NtaSessionFilter == 'All' ? null : _step1NtaSessionFilter,
        search: _step1NtaSearchCtrl.text.trim(),
      );
      if (mounted) {
        setState(() {
          _step1NtaPapersList = res;
          _isLoadingStep1Content = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingStep1Content = false);
    }
  }

  Future<void> _loadStep1QBankQuestions() async {
    setState(() => _isLoadingStep1Content = true);
    try {
      final res = await SupabaseService.queryQuestionBank(
        exam: _examName,
        subject: _step1QBankSubjectFilter == 'All' ? null : _step1QBankSubjectFilter,
        chapter: _step1QBankChapterFilter == 'All' ? null : _step1QBankChapterFilter,
        difficulty: _step1QBankDifficultyFilter == 'All' ? null : _step1QBankDifficultyFilter,
        search: _step1QBankSearchCtrl.text.trim(),
        limit: 50,
      );
      if (mounted) {
        setState(() {
          _step1QBankResults = (res['items'] as List? ?? []).cast<Map<String, dynamic>>();
          _isLoadingStep1Content = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingStep1Content = false);
    }
  }

  Future<void> _loadStep1QuestionSets() async {
    setState(() => _isLoadingStep1Content = true);
    try {
      final res = await SupabaseService.fetchAllPapersAndTestSeries(exam: _examName);
      if (mounted) {
        setState(() {
          _step1QuestionSetsList = res;
          _isLoadingStep1Content = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingStep1Content = false);
    }
  }

  Future<void> _addPaperSourceToStep1(Map<String, dynamic> paperMap, String sourceType, {String? targetMode}) async {
    final String paperId = paperMap['id']?.toString() ?? '';
    final String pName = paperMap['paper_name'] ?? paperMap['paperName'] ?? 'Selected Paper';

    // Store source paper reference separately from destination test name!
    setState(() {
      _selectedSourcePaperId = paperId;
      _selectedSourcePaperName = pName;

      // DO NOT overwrite destination test / paper name if in Test Series category or already named!
      if (_paperNameCtrl.text.trim().isEmpty && _sourceCategory != 'Test Series') {
        _paperNameCtrl.text = pName;
      }
      if (paperMap['paper_code'] != null || paperMap['code'] != null) {
        if (_paperCodeCtrl.text.trim().isEmpty) {
          _paperCodeCtrl.text = (paperMap['paper_code'] ?? paperMap['code']).toString();
        }
      }
      if (paperMap['exam'] != null && _examName.isEmpty) _examName = paperMap['exam'].toString();
      if (paperMap['year'] != null && _year.isEmpty) _year = paperMap['year'].toString();
      if (paperMap['phase_session'] != null && _phaseSession.isEmpty) _phaseSession = paperMap['phase_session'].toString();
      if (paperMap['paper_type'] != null && _paperType.isEmpty) _paperType = paperMap['paper_type'].toString();
      if (paperMap['conducting_body'] != null && _conductingBody.isEmpty) _conductingBody = paperMap['conducting_body'].toString();
      if (paperMap['instructions'] != null && _instructionsCtrl.text.trim().isEmpty) {
        _instructionsCtrl.text = paperMap['instructions'].toString();
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Fetching questions for "$pName"...'),
        duration: const Duration(seconds: 1),
      ),
    );

    final questions = await SupabaseService.fetchQuestionsForPaper(paperId, paperName: pName, forceRefresh: true);
    final rawList = List<Map<String, dynamic>>.from(questions);
    final paperExam = (paperMap['exam'] ?? _examName ?? 'NEET').toString();

    if (!mounted) return;

    // Prevent duplicate source paper addition
    final existingIdx = _addedSources.indexWhere((s) => s['id'] == paperId);
    if (existingIdx != -1) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('"$pName" is already in selected sources list.'),
          backgroundColor: const Color(0xFFF59E0B),
        ),
      );
      return;
    }

    // Determine initial selection mode:
    // If targetMode is provided, use it.
    // If destination test or test series title contains "Biology" or "Bio", default to 'biology' (90 Qs).
    // If it contains "Physics", default to 'physics' (45 Qs).
    // If it contains "Chemistry", default to 'chemistry' (45 Qs).
    // Otherwise 'full'.
    String initialMode = targetMode ?? 'full';
    if (targetMode == null) {
      final contextText = ('$_existingTestSeries ${_newTestSeriesCtrl.text} ${_paperNameCtrl.text}').toLowerCase();
      if (contextText.contains('biology') || contextText.contains('bio')) {
        initialMode = 'biology';
      } else if (contextText.contains('physics') || contextText.contains('phy')) {
        initialMode = 'physics';
      } else if (contextText.contains('chemistry') || contextText.contains('chem')) {
        initialMode = 'chemistry';
      }
    }
    _selectedSourcePaperMode = initialMode;

    final Map<String, dynamic> dummySource = {
      'rawQuestions': rawList,
      'exam': paperExam,
    };
    final filtered = _filterQuestionsByMode(dummySource, initialMode);

    setState(() {
      _addedSources.add({
        'type': sourceType,
        'id': paperId,
        'source_paper_id': paperId,
        'source_paper_name': pName,
        'name': pName,
        'exam': paperExam,
        'count': filtered.length,
        'paperMap': paperMap,
        'rawQuestions': rawList,
        'questions': filtered,
        'selectionMode': initialMode,
        'customSelectedIds': <String>{},
      });
      _questionCountCtrl.text = _allDeduplicatedQuestions.length.toString();
      _totalMarksCtrl.text = (_allDeduplicatedQuestions.length * 4).toString();
      if (initialMode == 'biology') {
        _durationCtrl.text = '90';
      } else if (initialMode == 'physics' || initialMode == 'chemistry') {
        _durationCtrl.text = '45';
      }
    });

    final String destName = _paperNameCtrl.text.trim().isNotEmpty ? _paperNameCtrl.text.trim() : 'Test';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('✓ Selected ${_getModeDisplayName(initialMode)} (${filtered.length} questions) from "$pName" for destination test "$destName"!'),
        backgroundColor: const Color(0xFF16A34A),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _addSelectedQBankQuestionsToStep1() {
    final selectedQuestions = _step1QBankResults.where((q) {
      final qId = q['id']?.toString() ?? '';
      return _selectedQBankIdsInStep1.contains(qId);
    }).toList();

    if (selectedQuestions.isEmpty) return;

    final rawList = List<Map<String, dynamic>>.from(selectedQuestions);
    setState(() {
      _addedSources.add({
        'type': 'Question Bank',
        'id': 'qbank_${DateTime.now().millisecondsSinceEpoch}',
        'name': 'Question Bank (${_step1QBankSubjectFilter} - ${selectedQuestions.length} Qs)',
        'exam': _examName,
        'paperMap': {'exam': _examName, 'subject': _step1QBankSubjectFilter},
        'count': rawList.length,
        'rawQuestions': rawList,
        'questions': rawList,
        'selectionMode': 'full',
        'customSelectedIds': <String>{},
      });
      _selectedQBankIdsInStep1.clear();
      _questionCountCtrl.text = _allDeduplicatedQuestions.length.toString();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('✓ Added ${selectedQuestions.length} Question Bank items to paper content!'),
        backgroundColor: const Color(0xFF16A34A),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _paperNameCtrl = TextEditingController(text: 'NEET 2026 Phase 1');
    _paperCodeCtrl = TextEditingController(text: 'N26P1');
    _questionCountCtrl = TextEditingController(text: '180');
    _totalMarksCtrl = TextEditingController(text: '720');
    _durationCtrl = TextEditingController(text: '180');
    _negativeMarksCtrl = TextEditingController(text: '-1');
    _positiveMarksCtrl = TextEditingController(text: '+4');
    _instructionsCtrl = TextEditingController();
    _newTestSeriesCtrl = TextEditingController();
    _testSeriesDescCtrl = TextEditingController(text: 'Comprehensive mock tests covering full syllabus with step-by-step solutions.');
    _testSeriesBannerCtrl = TextEditingController(text: 'https://images.unsplash.com/photo-1532094349884-543bc11b234d?w=800&auto=format&fit=crop&q=60');
    _testSeriesPriceCtrl = TextEditingController(text: '299');
    _testSeriesOrigPriceCtrl = TextEditingController(text: '999');
    _testSeriesPurchaseLinkCtrl = TextEditingController(text: 'https://neet-jee.in/test-series');
    _testSeriesButtonTextCtrl = TextEditingController(text: 'Enroll Now - ₹299');
    _selectedTestDateTime = DateTime.now();
    _testDateTimeCtrl = TextEditingController(text: DateFormat('yyyy-MM-dd HH:mm').format(_selectedTestDateTime!));
    _loadCustomTestSeries();
    if (widget.initialWorkflowMode == 'edit') {
      _workflowMode = 'edit';
      _selectedEditPaperId = widget.initialPaperId;
      _loadMatchingEditPapers();
    }
  }

  Future<void> _loadMatchingEditPapers({bool forceRefresh = false}) async {
    if (!mounted) return;
    setState(() {
      _isLoadingEditPapers = true;
      _editPapersError = null;
    });
    try {
      List<Map<String, dynamic>> papers = [];
      final query = _editPaperSearchCtrl.text.trim();

      debugPrint('[EditPaperSelector] Fetching papers: sourceCat=$_sourceCategory, exam=$_examName, search="$query", forceRefresh=$forceRefresh');

      if (_sourceCategory == 'PYQ') {
        papers = await SupabaseService.fetchExistingPYQPapers(
          exam: _examName,
          search: query,
          forceRefresh: forceRefresh,
        );
      } else if (_sourceCategory == 'NTA') {
        papers = await SupabaseService.fetchExistingNTAPapers(
          exam: _examName,
          search: query,
          forceRefresh: forceRefresh,
        );
      } else {
        final all = await SupabaseService.fetchAllPapersAndTestSeries(exam: _examName, forceRefresh: forceRefresh);
        papers = all.where((p) {
          final pExam = (p['exam'] ?? p['exam_name'] ?? '').toString().toUpperCase();
          if (!pExam.contains(_examName.toUpperCase())) return false;
          final cat = (p['source_category'] ?? p['sourceCategory'] ?? p['category'] ?? '').toString().toUpperCase();
          if (_sourceCategory == 'Test Series') {
            final isTs = cat.contains('TEST SERIES') || p['is_test_series'] == true;
            if (!isTs) return false;
          } else {
            if (cat.contains('TEST SERIES') || p['is_test_series'] == true) return false;
          }
          if (query.isNotEmpty) {
            final name = (p['paper_name'] ?? p['title'] ?? '').toString().toLowerCase();
            final pYear = (p['year'] ?? '').toString().toLowerCase();
            final pCode = (p['paper_code'] ?? p['paperCode'] ?? '').toString().toLowerCase();
            final pId = (p['id'] ?? p['paper_id'] ?? '').toString().toLowerCase();
            if (!name.contains(query.toLowerCase()) && !pYear.contains(query.toLowerCase()) && !pCode.contains(query.toLowerCase()) && !pId.contains(query.toLowerCase())) return false;
          }
          return true;
        }).toList();
      }

      final Map<String, Map<String, dynamic>> dedup = {};
      for (var p in papers) {
        final id = (p['id'] ?? p['paper_id'] ?? '').toString();
        if (id.isNotEmpty && !dedup.containsKey(id)) {
          dedup[id] = p;
        }
      }
      final dedupList = dedup.values.toList();

      debugPrint('[EditPaperSelector] Success: Loaded ${dedupList.length} papers: ${dedupList.map((p) => p['id']).toList()}');

      if (mounted) {
        setState(() {
          _availableEditPapers = dedupList;
          _isLoadingEditPapers = false;
          _editPapersError = null;

          if (_selectedEditPaperId != null) {
            final found = dedupList.firstWhere(
              (p) => (p['id'] ?? p['paper_id'] ?? '').toString() == _selectedEditPaperId,
              orElse: () => {},
            );
            if (found.isNotEmpty) {
              _selectExistingPaperForEdit(found);
            }
          }
        });
      }
    } catch (e) {
      debugPrint('[EditPaperSelector] Error loading edit papers: $e');
      if (mounted) {
        setState(() {
          _isLoadingEditPapers = false;
          _editPapersError = 'Failed to load papers: $e';
        });
      }
    }
  }

  void _selectExistingPaperForEdit(Map<String, dynamic> paper) {
    setState(() {
      _selectedEditPaperId = (paper['id'] ?? paper['paper_id'] ?? '').toString();
      _selectedEditPaperRecord = paper;

      final name = (paper['paper_name'] ?? paper['paperName'] ?? paper['title'] ?? '').toString();
      if (name.isNotEmpty) _paperNameCtrl.text = name;

      final code = (paper['paper_code'] ?? paper['paperCode'] ?? '').toString();
      _paperCodeCtrl.text = code;

      final yearStr = (paper['year'] ?? '').toString();
      if (availableYears.contains(yearStr)) _year = yearStr;

      final phase = (paper['phase_session'] ?? paper['phaseSession'] ?? '').toString();
      if (['Phase 1', 'Phase 2', 'Session 1', 'Session 2', 'Full Paper'].contains(phase)) {
        _phaseSession = phase;
      }

      final pType = (paper['paper_type'] ?? paper['paperType'] ?? '').toString();
      if (['Medical (UG)', 'Engineering', 'Foundation', 'Board'].contains(pType)) {
        _paperType = pType;
      }

      final lang = (paper['language'] ?? '').toString();
      if (['English', 'Hindi', 'Bilingual'].contains(lang)) _language = lang;

      final cond = (paper['conducting_body'] ?? paper['conductingBody'] ?? '').toString();
      if (['NTA', 'CBSE', 'IIT', 'AIIMS', 'State Board', 'neet-jee.in'].contains(cond)) {
        _conductingBody = cond;
      }

      final qCount = paper['question_count'] ?? paper['expected_question_count'] ?? paper['saved_questions_count'];
      if (qCount != null) _questionCountCtrl.text = qCount.toString();

      final tMarks = paper['total_marks'] ?? paper['totalMarks'];
      if (tMarks != null) _totalMarksCtrl.text = tMarks.toString();

      final dur = paper['duration_minutes'] ?? paper['duration'];
      if (dur != null) _durationCtrl.text = dur.toString();

      final tDate = (paper['test_date_time'] ?? paper['test_date'] ?? paper['scheduled_at'] ?? '').toString();
      if (tDate.isNotEmpty) _testDateTimeCtrl.text = tDate;

      final neg = paper['negative_marking'] ?? paper['negativeMarking'];
      _negativeMarking = (neg == false || neg == 'No') ? 'No' : 'Yes';

      final negM = paper['negative_marks'] ?? paper['negativeMarks'];
      if (negM != null) _negativeMarksCtrl.text = negM.toString();

      final posM = paper['positive_marks'] ?? paper['positiveMarks'];
      if (posM != null) _positiveMarksCtrl.text = posM.toString();

      final instr = (paper['instructions'] ?? '').toString();
      _instructionsCtrl.text = instr;

      final dynamic subs = paper['subjects'];
      if (subs is List && subs.isNotEmpty) {
        final lowerSubs = subs.map((s) => s.toString().toLowerCase()).toList();
        _subjectPhysics = lowerSubs.any((s) => s.contains('phys'));
        _subjectChemistry = lowerSubs.any((s) => s.contains('chem'));
        _subjectBotany = lowerSubs.any((s) => s.contains('botan') || s.contains('bio'));
        _subjectZoology = lowerSubs.any((s) => s.contains('zool') || s.contains('bio'));
        _subjectMathematics = lowerSubs.any((s) => s.contains('math'));
      }

      final dynamic avail = paper['available_in'] ?? paper['availableIn'];
      if (avail is List && avail.isNotEmpty) {
        final lowerAvail = avail.map((a) => a.toString().toLowerCase()).toList();
        _visCustomPractice = lowerAvail.contains('custom_practice');
        _visCustomTest = lowerAvail.contains('custom_test');
        _visPyqPractice = lowerAvail.contains('pyq_practice');
        _visNtaQuestions = lowerAvail.contains('nta_questions');
        _visTestSeries = lowerAvail.contains('test_series');
      }
    });
  }

  Future<void> _pickTestDateTime() async {
    final now = DateTime.now();
    final defaultDateTime = DateTime(now.year, now.month, now.day, 14, 0);
    final date = await showDatePicker(
      context: context,
      initialDate: _selectedTestDateTime ?? defaultDateTime,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (date != null) {
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(_selectedTestDateTime ?? defaultDateTime),
      );
      final selectedTime = time ?? const TimeOfDay(hour: 14, minute: 0);
      final dt = DateTime(date.year, date.month, date.day, selectedTime.hour, selectedTime.minute);
      setState(() {
        _selectedTestDateTime = dt;
        _testDateTimeCtrl.text = DateFormat('yyyy-MM-dd HH:mm').format(dt);
      });
    }
  }

  Future<void> _loadCustomTestSeries() async {
    try {
      final list = await SupabaseService.fetchAllTestSeries(exam: _examName);
      final papers = await SupabaseService.fetchAllPapersAndTestSeries(exam: _examName);
      if (mounted) {
        setState(() {
          _loadedSeriesObjects = list;
          _loadedPapersList = papers;
          _availableTestSeriesList = list
              .map((e) => (e['title'] ?? e['name'] ?? '').toString().trim())
              .where((t) => t.isNotEmpty)
              .toSet()
              .toList();

          if (_availableTestSeriesList.isNotEmpty) {
            _testSeriesOption = 'existing';
            _existingTestSeries = _availableTestSeriesList.first;
            _onExistingTestSeriesSelected(_existingTestSeries);
          } else {
            _testSeriesOption = 'new';
            _onNewTestSeriesOptionSelected();
          }
        });
      }
    } catch (e) {
      debugPrint('Notice loading test series: $e');
    }
  }

  void _onExamChanged(String newExam) {
    setState(() {
      _examName = newExam;
      _applyExamDefaults(newExam);

      // 1. Reset Test Series selection & clear state
      _testSeriesOption = 'new';
      _existingTestSeries = '';
      _existingPaper = '';
      _availableTestSeriesList.clear();
      _availablePapersForSelectedSeries.clear();
      _loadedSeriesObjects.clear();
      _loadedPapersList.clear();

      // 2. Reset filters for PYQ, NTA, and Question Bank
      _step1PyqExamFilter = newExam;
      _step1NtaExamFilter = newExam;
      _step1QBankSubjectFilter = newExam.contains('JEE') ? 'Physics' : 'Physics';
      _step1QBankChapterFilter = 'All';
      _step1QBankDifficultyFilter = 'All';

      _step1PyqPapersList.clear();
      _step1NtaPapersList.clear();
      _step1QBankResults.clear();
      _step1QuestionSetsList.clear();
      _addedSources.clear();
      _selectedQBankIdsInStep1.clear();

      // 3. Reload Exam-scoped data
      _loadCustomTestSeries();
      if (_workflowMode == 'edit') {
        _selectedEditPaperId = null;
        _selectedEditPaperRecord = null;
        _loadMatchingEditPapers();
      }
      if (_uploadMethod == 'pyq') _loadStep1PyqPapers();
      if (_uploadMethod == 'nta') _loadStep1NtaPapers();
      if (_uploadMethod == 'qbank') _loadStep1QBankQuestions();
    });
  }

  void _applyExamDefaults(String exam, {bool preserveMarks = false}) {
    final format = ExamPaperFormatConfig.getPaperFormat(
      exam: exam,
      sourceCategory: _sourceCategory,
      year: _year,
      paperType: _paperType,
    );

    final int targetCount = format['totalQuestions'] as int;

    if (exam.contains('JEE')) {
      _conductingBody = 'NTA';
      _paperType = 'Engineering';
      if (!preserveMarks) {
        _questionCountCtrl.text = targetCount.toString();
        _totalMarksCtrl.text = exam.contains('ADVANCED') ? '180' : '300';
        _durationCtrl.text = '180';
        _positiveMarksCtrl.text = '+4';
        _negativeMarksCtrl.text = '-1';
      }
      _subjectPhysics = true;
      _subjectChemistry = true;
      _subjectBotany = false;
      _subjectZoology = false;
    } else {
      _conductingBody = 'NTA';
      _paperType = 'Medical (UG)';
      if (!preserveMarks) {
        _questionCountCtrl.text = targetCount.toString();
        _totalMarksCtrl.text = '720';
        _durationCtrl.text = targetCount >= 200 ? '200' : '180';
        _positiveMarksCtrl.text = '+4';
        _negativeMarksCtrl.text = '-1';
      }
      _subjectPhysics = true;
      _subjectChemistry = true;
      _subjectBotany = true;
      _subjectZoology = true;
    }
  }

  void _onExistingTestSeriesSelected(String title) {
    setState(() {
      _existingTestSeries = title;
      final found = _loadedSeriesObjects.firstWhere(
        (e) => (e['title'] ?? e['name'] ?? '').toString().trim().toLowerCase() == title.trim().toLowerCase(),
        orElse: () => {},
      );
      if (found.isNotEmpty) {
        if (found['exam'] != null && found['exam'].toString().isNotEmpty) {
          _examName = found['exam'].toString();
        }
        if (found['year'] != null && found['year'].toString().isNotEmpty) {
          _year = found['year'].toString();
        }
        if (found['description'] != null) _testSeriesDescCtrl.text = found['description'].toString();
        if (found['banner_image_url'] != null) _testSeriesBannerCtrl.text = found['banner_image_url'].toString();
        if (found['price'] != null) _testSeriesPriceCtrl.text = found['price'].toString();
        if (found['original_price'] != null) _testSeriesOrigPriceCtrl.text = found['original_price'].toString();
        if (found['purchase_link'] != null) _testSeriesPurchaseLinkCtrl.text = found['purchase_link'].toString();
        if (found['purchase_button_text'] != null) _testSeriesButtonTextCtrl.text = found['purchase_button_text'].toString();
        if (found['is_free'] != null) _testSeriesIsFree = found['is_free'] == true;
        if (found['show_purchase_button'] != null) _testSeriesShowButton = found['show_purchase_button'] != false;

        if (found['question_count'] != null) {
          _questionCountCtrl.text = found['question_count'].toString();
        }
        if (found['duration_minutes'] != null) {
          _durationCtrl.text = found['duration_minutes'].toString();
        }
        if (found['total_marks'] != null) {
          _totalMarksCtrl.text = found['total_marks'].toString();
        } else {
          _totalMarksCtrl.text = _examName.contains('JEE') ? '300' : '720';
        }
        if (found['conducting_body'] != null) {
          _conductingBody = found['conducting_body'].toString();
        } else {
          _conductingBody = 'NTA';
        }

        _applyExamDefaults(_examName, preserveMarks: found['total_marks'] != null);
      }
      _updateAvailablePapersForTestSeries(title);
    });
  }

  void _onNewTestSeriesOptionSelected() {
    setState(() {
      _testSeriesOption = 'new';
      _applyExamDefaults(_examName);
      _paperOption = 'new';
      final pTitle = _newTestSeriesCtrl.text.isNotEmpty
          ? '${_newTestSeriesCtrl.text.trim()} - Paper 1'
          : 'NEET 2026 Phase 1';
      _paperNameCtrl.text = pTitle;
      _paperCodeCtrl.text = 'N26P1';
      _availablePapersForSelectedSeries = [];
    });
  }

  void _updateAvailablePapersForTestSeries(String seriesTitle) {
    final titleLower = seriesTitle.trim().toLowerCase();
    final seriesObj = _loadedSeriesObjects.firstWhere(
      (s) => (s['title'] ?? s['name'] ?? '').toString().trim().toLowerCase() == titleLower,
      orElse: () => {},
    );
    final String seriesId = seriesObj['id']?.toString() ?? '';
    final String seriesPaperId = seriesObj['paper_id']?.toString() ?? '';

    // 1. Extract embedded tests created inside Test Series Manager dialog
    final List<Map<String, dynamic>> embeddedTests = [];
    if (seriesObj['tests'] is List) {
      int testCounter = 1;
      for (var t in (seriesObj['tests'] as List)) {
        if (t is Map) {
          final tMap = Map<String, dynamic>.from(t);
          final tTitle = (tMap['title'] ?? tMap['name'] ?? '').toString().trim();
          if (tTitle.isNotEmpty) {
            embeddedTests.add({
              'id': tMap['id'] ?? tMap['paper_id'] ?? 'test_${DateTime.now().millisecondsSinceEpoch}',
              'paper_name': tTitle,
              'paperName': tTitle,
              'paper_code': tMap['code'] ?? 'P$testCounter',
              'question_count': tMap['questions'] ?? tMap['question_count'] ?? 180,
              'total_marks': tMap['marks'] ?? tMap['total_marks'] ?? 720,
              'duration_minutes': tMap['duration'] ?? tMap['duration_minutes'] ?? 180,
              'exam': seriesObj['exam'] ?? _examName,
              'year': seriesObj['year'] ?? _year,
              'test_series_title': seriesTitle,
              'test_series_id': seriesId,
              'is_embedded': true,
            });
            testCounter++;
          }
        }
      }
    }

    // 2. Extract matched papers from papers database table
    final matched = _loadedPapersList.where((p) {
      final pTsTitle = (p['test_series_title'] ?? p['existing_test_series'] ?? p['new_test_series_name'] ?? '').toString().trim().toLowerCase();
      final pTsId = (p['test_series_id'] ?? '').toString().trim();
      final pId = (p['id'] ?? '').toString().trim();

      if (pTsTitle.isNotEmpty && pTsTitle == titleLower) return true;
      if (seriesId.isNotEmpty && pTsId == seriesId) return true;
      if (seriesPaperId.isNotEmpty && pId == seriesPaperId) return true;
      return false;
    }).toList();

    // 3. Combine both sources safely
    final Map<String, Map<String, dynamic>> combinedMap = {};
    for (var et in embeddedTests) {
      final key = (et['paper_name'] ?? '').toString().trim().toLowerCase();
      if (key.isNotEmpty) combinedMap[key] = et;
    }
    for (var mp in matched) {
      final key = (mp['paper_name'] ?? mp['paperName'] ?? '').toString().trim().toLowerCase();
      if (key.isNotEmpty) {
        if (combinedMap.containsKey(key)) {
          combinedMap[key] = {...combinedMap[key]!, ...mp};
        } else {
          combinedMap[key] = mp;
        }
      }
    }

    final allCombined = combinedMap.values.toList();
    final titles = allCombined
        .map((p) => (p['paper_name'] ?? p['paperName'] ?? '').toString().trim())
        .where((t) => t.isNotEmpty)
        .toList();

    setState(() {
      _availablePapersForSelectedSeries = titles;
      if (_paperOption == 'existing' && titles.isNotEmpty) {
        if (_existingPaper.isEmpty || !titles.contains(_existingPaper)) {
          _existingPaper = titles.first;
        }
        _onExistingPaperSelected(_existingPaper, customPaperMapList: allCombined);
      } else {
        _paperOption = 'new';
        _existingPaper = '';
        final int nextPaperNum = titles.length + 1;
        if (_paperNameCtrl.text.trim().isEmpty) {
          _paperNameCtrl.text = seriesTitle.isNotEmpty ? '$seriesTitle - Test #$nextPaperNum' : 'NEET 2026 Phase 1';
        }
        _paperCodeCtrl.text = 'P$nextPaperNum';
      }
    });
  }

  List<int> _selectedPaperPendingQNumbers = [];
  int _selectedPaperSavedCount = 0;
  bool _isLoadingPaperPendingStatus = false;

  Future<void> _checkPaperPendingQuestions(String paperId, int totalQCount, {String? paperName}) async {
    if (paperId.isEmpty && (paperName == null || paperName.isEmpty)) return;
    setState(() => _isLoadingPaperPendingStatus = true);
    try {
      final savedQuestions = await SupabaseService.fetchQuestionsForPaper(
        paperId,
        paperName: paperName ?? _existingPaper,
      );
      final Set<int> savedNumSet = {};
      for (var sq in savedQuestions) {
        final rawNum = sq['question_number'] ?? sq['questionNumber'];
        final int? parsedNum = rawNum is num ? rawNum.toInt() : int.tryParse(rawNum?.toString() ?? '');
        if (parsedNum != null && parsedNum > 0) {
          savedNumSet.add(parsedNum);
        }
      }

      final List<int> pending = [];
      for (int i = 1; i <= totalQCount; i++) {
        if (!savedNumSet.contains(i)) {
          pending.add(i);
        }
      }

      if (mounted) {
        setState(() {
          _selectedPaperSavedCount = savedNumSet.length;
          _selectedPaperPendingQNumbers = pending;
          _isLoadingPaperPendingStatus = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingPaperPendingStatus = false);
    }
  }

  void _onExistingPaperSelected(String paperTitle, {List<Map<String, dynamic>>? customPaperMapList}) {
    setState(() {
      _existingPaper = paperTitle;
      final targetTitleLower = paperTitle.trim().toLowerCase();

      Map<String, dynamic> foundPaper = {};
      if (customPaperMapList != null && customPaperMapList.isNotEmpty) {
        foundPaper = customPaperMapList.firstWhere(
          (p) => (p['paper_name'] ?? p['paperName'] ?? '').toString().trim().toLowerCase() == targetTitleLower,
          orElse: () => {},
        );
      }

      if (foundPaper.isEmpty) {
        foundPaper = _loadedPapersList.firstWhere(
          (p) => (p['paper_name'] ?? p['paperName'] ?? '').toString().trim().toLowerCase() == targetTitleLower,
          orElse: () => {},
        );
      }

      if (foundPaper.isEmpty && _existingTestSeries.isNotEmpty) {
        final seriesObj = _loadedSeriesObjects.firstWhere(
          (s) => (s['title'] ?? s['name'] ?? '').toString().trim().toLowerCase() == _existingTestSeries.trim().toLowerCase(),
          orElse: () => {},
        );
        if (seriesObj['tests'] is List) {
          for (var t in (seriesObj['tests'] as List)) {
            if (t is Map) {
              final tMap = Map<String, dynamic>.from(t);
              final tTitle = (tMap['title'] ?? tMap['name'] ?? '').toString().trim();
              if (tTitle.toLowerCase() == targetTitleLower) {
                foundPaper = {
                  'id': tMap['id'] ?? tMap['paper_id'] ?? 'test_${DateTime.now().millisecondsSinceEpoch}',
                  'paper_name': tTitle,
                  'paperName': tTitle,
                  'question_count': tMap['questions'] ?? tMap['question_count'] ?? 180,
                  'total_marks': tMap['marks'] ?? tMap['total_marks'] ?? 720,
                  'duration_minutes': tMap['duration'] ?? tMap['duration_minutes'] ?? 180,
                  'exam': seriesObj['exam'] ?? _examName,
                  'year': seriesObj['year'] ?? _year,
                };
                break;
              }
            }
          }
        }
      }

      if (foundPaper.isNotEmpty) {
        if (_paperNameCtrl.text.trim().isEmpty || _sourceCategory != 'Test Series') {
          _paperNameCtrl.text = foundPaper['paper_name'] ?? foundPaper['paperName'] ?? paperTitle;
        }
        _selectedSourcePaperId = foundPaper['id']?.toString() ?? '';
        _selectedSourcePaperName = foundPaper['paper_name'] ?? foundPaper['paperName'] ?? paperTitle;
        _paperCodeCtrl.text = foundPaper['paper_code'] ?? foundPaper['paperCode'] ?? 'P1';

        if (foundPaper['exam'] != null && foundPaper['exam'].toString().isNotEmpty) {
          _examName = foundPaper['exam'].toString();
        }
        if (foundPaper['year'] != null && foundPaper['year'].toString().isNotEmpty) {
          _year = foundPaper['year'].toString();
        }
        if (foundPaper['phase_session'] != null || foundPaper['phaseSession'] != null) {
          _phaseSession = (foundPaper['phase_session'] ?? foundPaper['phaseSession']).toString();
        }
        if (foundPaper['paper_type'] != null || foundPaper['paperType'] != null) {
          _paperType = (foundPaper['paper_type'] ?? foundPaper['paperType']).toString();
        }
        if (foundPaper['language'] != null) {
          _language = foundPaper['language'].toString();
        }
        if (foundPaper['conducting_body'] != null || foundPaper['conductingBody'] != null) {
          _conductingBody = (foundPaper['conducting_body'] ?? foundPaper['conductingBody']).toString();
        }

        if (foundPaper['total_marks'] != null || foundPaper['totalMarks'] != null || foundPaper['marks'] != null) {
          _totalMarksCtrl.text = (foundPaper['total_marks'] ?? foundPaper['totalMarks'] ?? foundPaper['marks']).toString();
        }
        if (foundPaper['question_count'] != null || foundPaper['questionCount'] != null || foundPaper['questions'] != null) {
          _questionCountCtrl.text = (foundPaper['question_count'] ?? foundPaper['questionCount'] ?? foundPaper['questions']).toString();
        }
        if (foundPaper['duration_minutes'] != null || foundPaper['duration'] != null) {
          _durationCtrl.text = (foundPaper['duration_minutes'] ?? foundPaper['duration']).toString();
        }
        if (foundPaper['negative_marking'] != null || foundPaper['negativeMarking'] != null) {
          _negativeMarking = (foundPaper['negative_marking'] ?? foundPaper['negativeMarking']).toString();
        }
        if (foundPaper['negative_marks'] != null || foundPaper['negativeMarks'] != null) {
          _negativeMarksCtrl.text = (foundPaper['negative_marks'] ?? foundPaper['negativeMarks']).toString();
        }
        if (foundPaper['positive_marks'] != null || foundPaper['positiveMarks'] != null) {
          _positiveMarksCtrl.text = (foundPaper['positive_marks'] ?? foundPaper['positiveMarks']).toString();
        }
        if (foundPaper['instructions'] != null) {
          _instructionsCtrl.text = foundPaper['instructions'].toString();
        }
        if (foundPaper['shift'] != null) {
          _paperShift = foundPaper['shift'].toString();
        }

        final dynamic rawSubjects = foundPaper['subjects'] ?? foundPaper['subjectList'];
        if (rawSubjects is List) {
          final subList = rawSubjects.map((s) => s.toString().toLowerCase()).toList();
          _subjectPhysics = subList.contains('physics');
          _subjectChemistry = subList.contains('chemistry');
          _subjectMathematics = subList.contains('mathematics') || subList.contains('maths') || subList.contains('math');
          _subjectBotany = subList.contains('botany') || subList.contains('biology');
          _subjectZoology = subList.contains('zoology') || subList.contains('biology');
        }

        final String paperId = foundPaper['id']?.toString() ?? '';
        final int totalQ = int.tryParse(foundPaper['question_count']?.toString() ?? foundPaper['questions']?.toString() ?? '') ?? 180;
        _checkPaperPendingQuestions(paperId, totalQ, paperName: paperTitle);
      }
    });

    if (_sourceCategory == 'Test Series' && paperTitle.isNotEmpty) {
      final Map<String, dynamic> paperToLoad = (customPaperMapList != null && customPaperMapList.isNotEmpty)
          ? customPaperMapList.firstWhere(
              (p) => (p['paper_name'] ?? p['paperName'] ?? '').toString().trim().toLowerCase() == paperTitle.trim().toLowerCase(),
              orElse: () => {},
            )
          : _loadedPapersList.firstWhere(
              (p) => (p['paper_name'] ?? p['paperName'] ?? '').toString().trim().toLowerCase() == paperTitle.trim().toLowerCase(),
              orElse: () => {},
            );
      if (paperToLoad.isNotEmpty) {
        _addPaperSourceToStep1(paperToLoad, 'Selected Paper');
      }
    }
  }

  void _onNewPaperOptionSelected() {
    setState(() {
      _paperOption = 'new';
      final int nextNum = _availablePapersForSelectedSeries.length + 1;
      final prefix = _testSeriesOption == 'new'
          ? (_newTestSeriesCtrl.text.isNotEmpty ? _newTestSeriesCtrl.text.trim() : 'Test Series')
          : _existingTestSeries;
      if (_paperNameCtrl.text.trim().isEmpty) {
        _paperNameCtrl.text = '$prefix - Paper $nextNum';
      }
      _paperCodeCtrl.text = 'P$nextNum';
      _applyExamDefaults(_examName);
    });
  }

  @override
  void dispose() {
    _paperNameCtrl.dispose();
    _paperCodeCtrl.dispose();
    _questionCountCtrl.dispose();
    _totalMarksCtrl.dispose();
    _durationCtrl.dispose();
    _negativeMarksCtrl.dispose();
    _positiveMarksCtrl.dispose();
    _instructionsCtrl.dispose();
    _newTestSeriesCtrl.dispose();
    _testSeriesDescCtrl.dispose();
    _testSeriesBannerCtrl.dispose();
    _editPaperSearchCtrl.dispose();
    _priceCtrlDispose();
    super.dispose();
  }

  void _priceCtrlDispose() {
    _testSeriesPriceCtrl.dispose();
    _testSeriesOrigPriceCtrl.dispose();
    _testSeriesPurchaseLinkCtrl.dispose();
    _testSeriesButtonTextCtrl.dispose();
  }

  Future<void> _handleProceed() async {
    final List<String> availableInModules = [
      if (_visCustomPractice) 'custom_practice',
      if (_visCustomTest) 'custom_test',
      if (_visPyqPractice) 'pyq_practice',
      if (_visNtaQuestions) 'nta_questions',
      if (_visTestSeries) 'test_series',
    ];

    if (availableInModules.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select at least one "Visibility / Available In" module for the questions.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final String pName = _paperNameCtrl.text.trim().isNotEmpty ? _paperNameCtrl.text.trim() : 'Bio Fst Test 1';
    final String effectiveTestSeriesTitle = _sourceCategory == 'Test Series'
        ? (_testSeriesOption == 'new' && _newTestSeriesCtrl.text.trim().isNotEmpty
            ? _newTestSeriesCtrl.text.trim()
            : _existingTestSeries)
        : '';
    
    // Maintain separate destination test ID
    String paperId = _sourceCategory == 'Test Series'
        ? SupabaseService.toValidUuid('test_ts_${effectiveTestSeriesTitle}_$pName')
        : SupabaseService.toValidUuid('paper_${_examName}_${_year}_${_phaseSession}_$pName');

    if (_workflowMode == 'edit') {
      if (_selectedEditPaperId == null || _selectedEditPaperId!.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please select an existing paper to edit from the list above, or switch to "Create New Paper".'),
            backgroundColor: Color(0xFFDC2626),
          ),
        );
        return;
      }
      paperId = _selectedEditPaperId!;
    } else if (_sourceCategory == 'Test Series' && _paperOption == 'existing' && _existingPaper.isNotEmpty) {
      // Find the existing test strictly within the test series container
      Map<String, dynamic> foundTestInSeries = {};
      if (effectiveTestSeriesTitle.isNotEmpty) {
        final seriesObj = _loadedSeriesObjects.firstWhere(
          (s) => (s['title'] ?? s['name'] ?? '').toString().trim().toLowerCase() == effectiveTestSeriesTitle.trim().toLowerCase(),
          orElse: () => {},
        );
        if (seriesObj['tests'] is List) {
          for (var t in (seriesObj['tests'] as List)) {
            if (t is Map) {
              final tMap = Map<String, dynamic>.from(t);
              final tTitle = (tMap['title'] ?? tMap['name'] ?? '').toString().trim();
              if (tTitle.toLowerCase() == _existingPaper.trim().toLowerCase()) {
                foundTestInSeries = tMap;
                break;
              }
            }
          }
        }
      }
      if (foundTestInSeries.isNotEmpty && foundTestInSeries['id'] != null && foundTestInSeries['id'].toString().isNotEmpty) {
        paperId = SupabaseService.toValidUuid(foundTestInSeries['id'].toString());
      }
    }

    final now = DateTime.now();
    final defaultDateTime = DateTime(now.year, now.month, now.day, 14, 0);
    final String formattedIsoDateTime = _selectedTestDateTime != null
        ? _selectedTestDateTime!.toIso8601String()
        : defaultDateTime.toIso8601String();

    final int qCountCalculated = _allDeduplicatedQuestions.isNotEmpty
        ? _allDeduplicatedQuestions.length
        : (int.tryParse(_questionCountCtrl.text) ?? 90);
    final double marksCalculated = _allDeduplicatedQuestions.isNotEmpty
        ? (_allDeduplicatedQuestions.length * 4.0)
        : (double.tryParse(_totalMarksCtrl.text) ?? 360.0);

    final Map<String, dynamic> paperDetails = {
      'id': paperId,
      'isEditMode': _workflowMode == 'edit',
      'editingPaperId': _selectedEditPaperId,
      'originalPaperRecord': _selectedEditPaperRecord,
      'sourceCategory': _sourceCategory,
      'source_category': _sourceCategory,
      'available_in': availableInModules,
      'availableIn': availableInModules,
      'examName': _examName,
      'exam': _examName,
      'year': _year,
      'phaseSession': _phaseSession,
      'phase_session': _phaseSession,
      'paperType': _paperType,
      'paper_type': _paperType,
      'paperName': pName,
      'paper_name': pName,
      'destination_test_name': pName,
      'destinationTestName': pName,
      'source_paper_id': _selectedSourcePaperId,
      'source_paper_name': _selectedSourcePaperName,
      'source_paper': _selectedSourcePaperName,
      'selection_mode': _selectedSourcePaperMode,
      'paperCode': _paperCodeCtrl.text.trim(),
      'paper_code': _paperCodeCtrl.text.trim(),
      'language': _language,
      'conductingBody': _conductingBody,
      'conducting_body': _conductingBody,
      'questionCount': qCountCalculated,
      'question_count': qCountCalculated,
      'totalMarks': marksCalculated.toInt(),
      'total_marks': marksCalculated,
      'durationMinutes': int.tryParse(_durationCtrl.text) ?? 90,
      'duration': int.tryParse(_durationCtrl.text) ?? 90,
      'test_date_time': formattedIsoDateTime,
      'test_date': formattedIsoDateTime,
      'scheduled_at': formattedIsoDateTime,
      'negativeMarking': _negativeMarking == 'Yes',
      'negativeMarks': double.tryParse(_negativeMarksCtrl.text) ?? -1.0,
      'positiveMarks': double.tryParse(_positiveMarksCtrl.text) ?? 4.0,
      'subjects': [
        if (_subjectPhysics) 'Physics',
        if (_subjectChemistry) 'Chemistry',
        if (_examName.contains('JEE') && _subjectMathematics) 'Mathematics',
        if (!_examName.contains('JEE') && _subjectBotany) 'Botany',
        if (!_examName.contains('JEE') && _subjectZoology) 'Zoology',
      ],
      'paperShift': _paperShift,
      'instructions': _instructionsCtrl.text,
      'uploadMethod': _uploadMethod,
      'difficultyDistribution': _difficultyDistribution,
      'questionOrdering': _questionOrdering,
      'showSectionBreaks': _showSectionBreaks,
      'testSeriesOption': _testSeriesOption,
      'test_series_option': _testSeriesOption,
      'existingTestSeries': _existingTestSeries,
      'existing_test_series': _existingTestSeries,
      'newTestSeriesName': _newTestSeriesCtrl.text.trim(),
      'new_test_series_name': _newTestSeriesCtrl.text.trim(),
      'testSeriesTitle': effectiveTestSeriesTitle,
      'test_series_title': effectiveTestSeriesTitle,
      'paperOption': _paperOption,
      'paper_option': _paperOption,
      'existingPaper': _existingPaper,
      'existing_paper': _existingPaper,
      'is_test_series': _sourceCategory == 'Test Series' || availableInModules.contains('test_series'),
      'defaultOptionPreset': _defaultOptionPreset,
      'default_option_preset': _defaultOptionPreset,
      'buildPaperMethod': _buildPaperMethod,
      'build_paper_method': _buildPaperMethod,
      'questionSourceMode': _questionSourceMode,
      'question_source_mode': _questionSourceMode,
      'preselectedQuestions': _uploadMethod == 'json' ? _jsonUploadedQuestions : _allDeduplicatedQuestions,
      'preselected_questions': _uploadMethod == 'json' ? _jsonUploadedQuestions : _allDeduplicatedQuestions,
      'addedSources': _addedSources,
      'added_sources': _addedSources,
    };

    // Immediately persist created Test Series without wiping other tests in container
    if (_sourceCategory == 'Test Series' && effectiveTestSeriesTitle.isNotEmpty) {
      try {
        final seriesObj = _loadedSeriesObjects.firstWhere(
          (s) => (s['title'] ?? s['name'] ?? '').toString().trim().toLowerCase() == effectiveTestSeriesTitle.trim().toLowerCase(),
          orElse: () => {},
        );
        final List<dynamic> existingTests = (seriesObj['tests'] is List)
            ? List<dynamic>.from(seriesObj['tests'])
            : <dynamic>[];

        final newTestEntry = {
          'id': paperId,
          'paper_id': paperId,
          'title': pName,
          'name': pName,
          'source_paper_id': _selectedSourcePaperId,
          'source_paper_name': _selectedSourcePaperName,
          'selection_mode': _selectedSourcePaperMode,
          'questions': qCountCalculated,
          'marks': marksCalculated,
          'duration': int.tryParse(_durationCtrl.text) ?? 90,
          'type': 'Full Syllabus',
          'status': 'Published',
          'test_date_time': formattedIsoDateTime,
          'scheduled_at': formattedIsoDateTime,
        };

        final existingIdx = existingTests.indexWhere((t) =>
          (t is Map && t['id'] != null && t['id'].toString() == paperId) ||
          (t is Map && (t['title'] ?? t['name'] ?? '').toString().trim().toLowerCase() == pName.toLowerCase())
        );

        if (existingIdx != -1) {
          existingTests[existingIdx] = newTestEntry;
        } else {
          existingTests.add(newTestEntry);
        }

        await SupabaseService.saveTestSeries({
          'id': seriesObj['id'] ?? SupabaseService.toValidUuid('ts_${_examName}_${_year}_$effectiveTestSeriesTitle'),
          'title': effectiveTestSeriesTitle,
          'name': effectiveTestSeriesTitle,
          'description': _testSeriesDescCtrl.text.trim().isNotEmpty ? _testSeriesDescCtrl.text.trim() : (seriesObj['description'] ?? 'Curated test series'),
          'banner_image_url': _testSeriesBannerCtrl.text.trim().isNotEmpty ? _testSeriesBannerCtrl.text.trim() : (seriesObj['banner_image_url'] ?? ''),
          'exam': _examName,
          'year': _year,
          'category': 'Full Syllabus',
          'paper_id': paperId,
          'paper_name': pName,
          'is_free': _testSeriesIsFree,
          'price': double.tryParse(_testSeriesPriceCtrl.text) ?? 299.0,
          'original_price': double.tryParse(_testSeriesOrigPriceCtrl.text) ?? 999.0,
          'purchase_link': _testSeriesPurchaseLinkCtrl.text.trim(),
          'purchase_button_text': _testSeriesButtonTextCtrl.text.trim(),
          'show_purchase_button': _testSeriesShowButton,
          'question_count': qCountCalculated,
          'total_marks': marksCalculated,
          'conducting_body': _conductingBody,
          'duration_minutes': int.tryParse(_durationCtrl.text) ?? 90,
          'difficulty': 'High',
          'status': 'Published',
          'test_date_time': formattedIsoDateTime,
          'scheduled_at': formattedIsoDateTime,
          'tests': existingTests,
          'test_count': existingTests.length,
        });
      } catch (e) {
        debugPrint('Notice persisting test series in step 1: $e');
      }
    }

    if (_allDeduplicatedQuestions.isNotEmpty) {
      try {
        final seriesObj = effectiveTestSeriesTitle.isNotEmpty
            ? _loadedSeriesObjects.firstWhere(
                (s) => (s['title'] ?? s['name'] ?? '').toString().trim().toLowerCase() == effectiveTestSeriesTitle.trim().toLowerCase(),
                orElse: () => {},
              )
            : <String, dynamic>{};
        await SupabaseService.createTestSeriesPaperFromExistingQuestions(
          paperDetails: paperDetails,
          selectedQuestionItems: _allDeduplicatedQuestions,
          testSeriesDetails: {
            'id': seriesObj['id'],
            'title': effectiveTestSeriesTitle,
            'description': _testSeriesDescCtrl.text.trim().isNotEmpty ? _testSeriesDescCtrl.text.trim() : (seriesObj['description'] ?? 'Curated test series'),
            'banner_image_url': _testSeriesBannerCtrl.text.trim().isNotEmpty ? _testSeriesBannerCtrl.text.trim() : (seriesObj['banner_image_url'] ?? ''),
          },
        );
      } catch (e) {
        debugPrint('Notice persisting test series paper from existing questions: $e');
      }
    }

    try {
      await SupabaseService.savePaperRecord(paperDetails);
    } catch (e) {
      debugPrint('Notice saving paper record: $e');
    }

    final bool isExistingContent = _uploadMethod == 'pyq' ||
        _uploadMethod == 'nta' ||
        _uploadMethod == 'qbank' ||
        _uploadMethod == 'combine';

    if (_workflowMode != 'edit' && isExistingContent) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✓ Paper "$pName" successfully created and built from existing content!'),
          backgroundColor: const Color(0xFF16A34A),
          duration: const Duration(seconds: 4),
        ),
      );
      if (widget.onBack != null) {
        widget.onBack!();
      } else {
        Navigator.of(context).maybePop();
      }
      return;
    }

    if (widget.onProceedToStep2 != null) {
      widget.onProceedToStep2!(paperDetails);
    } else {
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AdminBulkUploadStep2Screen(
            userProfile: widget.userProfile,
            paperRecord: paperDetails,
            paperName: pName,
            totalQuestionsCount: paperDetails['questionCount'] as int? ?? 180,
            isEditMode: _workflowMode == 'edit',
            editingPaperId: _selectedEditPaperId,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          // 1. Top Navbar Header
          _buildTopHeader(),

          // 2. Main Content Split (Sidebar + Scrollable Form Area)
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Left Sidebar
                SizedBox(
                  width: 240,
                  child: _buildLeftSidebar(),
                ),

                // Vertical Divider
                Container(width: 1, color: const Color(0xFFE2E8F0)),

                // Right Scrollable Page Content
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(28.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Breadcrumbs
                        _buildBreadcrumbs(),

                        const SizedBox(height: 12),

                        // Title & Subtitle
                        Text(
                          'Upload Questions in Bulk - Step 1 of 2',
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF0F172A),
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Enter paper details and settings. You will add questions in the next step.',
                          style: TextStyle(
                            fontSize: 14,
                            color: const Color(0xFF64748B),
                          ),
                        ),

                        const SizedBox(height: 28),

                        // Stepper Bar
                        _buildStepperBar(),

                        const SizedBox(height: 24),

                        // Mode Selector (Create New Paper vs Edit Existing Paper)
                        _buildWorkflowModeSelector(),

                        const SizedBox(height: 20),

                        // If in edit mode, show Existing Paper selection card
                        if (_workflowMode == 'edit') ...[
                          _buildEditExistingPaperCard(),
                          const SizedBox(height: 20),
                        ],

                        // Card 1: Paper / Exam Details
                        _buildPaperExamDetailsCard(),

                        const SizedBox(height: 24),

                        // Card 2: Upload Options
                        _buildUploadOptionsCard(),

                        const SizedBox(height: 24),

                        // Card 3: Other Settings
                        _buildOtherSettingsCard(),

                        const SizedBox(height: 24),

                        // Tip Card
                        _buildTipCard(),

                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // TOP NAVBAR HEADER WIDGET
  // ==========================================
  Widget _buildTopHeader() {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Color(0xFFE2E8F0), width: 1),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Left: App Brand Logo & Name
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFF4F46E5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.school_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'neet-jee.in Admin',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),

          // Right: Notification Bell & Admin Profile
          Row(
            children: [
              // Notification Bell with red badge
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.notifications_none_rounded,
                      color: Color(0xFF475569),
                      size: 22,
                    ),
                  ),
                  Positioned(
                    top: -2,
                    right: -2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                      child: const Text(
                        '12',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(width: 20),

              // Admin Avatar & User Info Dropdown
              InkWell(
                onTap: () {},
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Image.network(
                          'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=100&auto=format&fit=crop&q=80',
                          width: 36,
                          height: 36,
                          fit: BoxFit.cover,
                          errorBuilder: (ctx, err, stack) => Container(
                            width: 36,
                            height: 36,
                            color: const Color(0xFF6366F1),
                            child: const Icon(Icons.person, color: Colors.white, size: 20),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          Text(
                            'Admin User',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            'Super Admin',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: Color(0xFF64748B),
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // LEFT SIDEBAR NAVIGATION WIDGET
  // ==========================================
  Widget _buildLeftSidebar() {
    return Container(
      color: Colors.white,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        children: [
          // Single top item
          _buildSidebarItem('Dashboard', Icons.space_dashboard_outlined),

          const SizedBox(height: 16),
          _buildSidebarSectionHeader('CONTENT MANAGEMENT'),
          _buildSidebarItem('Exams', Icons.assignment_outlined),
          _buildSidebarItem('Subjects', Icons.tune_outlined),
          _buildSidebarItem('Chapters', Icons.menu_book_outlined),
          _buildSidebarItem('Topics', Icons.topic_outlined),
          _buildSidebarItem('Question & Paper Bank', Icons.quiz_outlined, isActive: true),
          _buildSidebarItem('NTA Mock Papers', Icons.collections_bookmark_outlined),

          const SizedBox(height: 16),
          _buildSidebarSectionHeader('PRACTICE & TEST'),
          _buildSidebarItem('Custom Practice', Icons.edit_note_outlined),
          _buildSidebarItem('Custom Tests', Icons.timer_outlined),
          _buildSidebarItem('PYQ Practice', Icons.history_edu_outlined),
          _buildSidebarItem('Test Series', Icons.track_changes_outlined),
          _buildSidebarItem('Mock Tests', Icons.fact_check_outlined),

          const SizedBox(height: 16),
          _buildSidebarSectionHeader('TEST MANAGEMENT'),
          _buildSidebarItem('Test Attempts', Icons.assignment_turned_in_outlined),
          _buildSidebarItem('Analytics', Icons.bar_chart_outlined),

          const SizedBox(height: 16),
          _buildSidebarSectionHeader('USER MANAGEMENT'),
          _buildSidebarItem('Users', Icons.people_outline_rounded),
          _buildSidebarItem('Roles & Permissions', Icons.key_outlined),

          const SizedBox(height: 16),
          _buildSidebarSectionHeader('OTHER'),
          _buildSidebarItem('Settings', Icons.settings_outlined),
          _buildSidebarItem('Logs', Icons.grid_view_outlined),
          _buildSidebarItem('Help & Support', Icons.help_outline_rounded),
        ],
      ),
    );
  }

  Widget _buildSidebarSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 20, right: 20, top: 8, bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Color(0xFF94A3B8),
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _buildSidebarItem(String title, IconData icon, {bool isActive = false}) {
    final bool selected = isActive || (_activeSidebarItem == title);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      decoration: BoxDecoration(
        color: selected ? const Color(0xFFEEF2FF) : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
      ),
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
        minLeadingWidth: 24,
        leading: Icon(
          icon,
          size: 18,
          color: selected ? const Color(0xFF4F46E5) : const Color(0xFF64748B),
        ),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.bold : FontWeight.w500,
            color: selected ? const Color(0xFF4F46E5) : const Color(0xFF334155),
          ),
        ),
        onTap: () {
          setState(() {
            _activeSidebarItem = title;
          });
          if (title == 'Dashboard') {
            if (widget.onBack != null) {
              widget.onBack!();
            } else {
              context.go('/admin');
            }
          } else if (title == 'Question & Paper Bank') {
            context.go('/admin/questions');
          } else if (title == 'Exams') {
            context.go('/admin/exams');
          } else if (title == 'Subjects') {
            context.go('/admin/subjects');
          } else if (title == 'Chapters') {
            context.go('/admin/chapters');
          } else if (title == 'Topics') {
            context.go('/admin/topics');
          } else if (title == 'NTA Mock Papers') {
            context.go('/admin/mock-papers');
          } else if (title == 'Custom Practice') {
            context.go('/practice');
          } else if (title == 'Custom Tests') {
            context.go('/mock-tests');
          } else if (title == 'PYQ Practice') {
            context.go('/pyq');
          } else if (title == 'Test Series') {
            context.go('/test-series');
          } else if (title == 'Mock Tests') {
            context.go('/mock-tests');
          }
        },
      ),
    );
  }

  // ==========================================
  // BREADCRUMBS WIDGET
  // ==========================================
  Widget _buildBreadcrumbs() {
    return Row(
      children: const [
        Text(
          'Question & Paper Bank',
          style: TextStyle(
            fontSize: 13,
            color: Color(0xFF64748B),
            fontWeight: FontWeight.w500,
          ),
        ),
        SizedBox(width: 8),
        Icon(Icons.chevron_right_rounded, size: 16, color: Color(0xFF94A3B8)),
        SizedBox(width: 8),
        Text(
          'Upload Questions',
          style: TextStyle(
            fontSize: 13,
            color: Color(0xFF475569),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  // ==========================================
  // STEPPER BAR WIDGET
  // ==========================================
  Widget _buildStepperBar() {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 500),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Step 1 Circle + Label
            Column(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    color: Color(0xFF4F46E5),
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Text(
                      '1',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Paper Details',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF4F46E5),
                  ),
                ),
              ],
            ),

            // Dotted Connecting Line
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 24, left: 12, right: 12),
                child: CustomPaint(
                  size: const Size(double.infinity, 2),
                  painter: DashedLinePainter(color: const Color(0xFFCBD5E1)),
                ),
              ),
            ),

            // Step 2 Circle + Label
            Column(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFFCBD5E1), width: 1.5),
                  ),
                  child: const Center(
                    child: Text(
                      '2',
                      style: TextStyle(
                        color: Color(0xFF64748B),
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Add Questions',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWorkflowModeSelector() {
    final bool isCreate = _workflowMode == 'create';
    final bool isEdit = _workflowMode == 'edit';

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFCBD5E1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () {
                if (!isCreate) {
                  setState(() {
                    _workflowMode = 'create';
                    _selectedEditPaperId = null;
                    _selectedEditPaperRecord = null;
                    _applyExamDefaults(_examName);
                  });
                }
              },
              borderRadius: BorderRadius.circular(9),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                decoration: BoxDecoration(
                  color: isCreate ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                  boxShadow: isCreate
                      ? [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.06),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.add_circle_outline_rounded,
                      size: 18,
                      color: isCreate ? const Color(0xFF4F46E5) : const Color(0xFF64748B),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Create New Paper',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: isCreate ? FontWeight.bold : FontWeight.w600,
                        color: isCreate ? const Color(0xFF1E1B4B) : const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: InkWell(
              onTap: () {
                if (!isEdit) {
                  setState(() {
                    _workflowMode = 'edit';
                  });
                  _loadMatchingEditPapers();
                }
              },
              borderRadius: BorderRadius.circular(9),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                decoration: BoxDecoration(
                  color: isEdit ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                  boxShadow: isEdit
                      ? [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.06),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.edit_document,
                      size: 18,
                      color: isEdit ? const Color(0xFFD97706) : const Color(0xFF64748B),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Edit Existing Paper',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: isEdit ? FontWeight.bold : FontWeight.w600,
                        color: isEdit ? const Color(0xFF92400E) : const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditExistingPaperCard() {
    return _buildCardContainer(
      title: 'Select Existing Paper to Edit',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Choose an existing $_sourceCategory paper for $_examName. Selecting a paper loads its canonical record and questions for in-place editing in Step 2.',
                  style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.refresh_rounded, size: 20, color: Color(0xFF4F46E5)),
                tooltip: 'Refresh paper list',
                onPressed: () => _loadMatchingEditPapers(forceRefresh: true),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Search Box
          TextField(
            controller: _editPaperSearchCtrl,
            onChanged: (_) => _loadMatchingEditPapers(),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search_rounded, size: 20, color: Color(0xFF94A3B8)),
              hintText: 'Search $_sourceCategory $_examName papers by name, year, or code...',
              hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
              suffixIcon: _editPaperSearchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 16, color: Color(0xFF94A3B8)),
                      onPressed: () {
                        _editPaperSearchCtrl.clear();
                        _loadMatchingEditPapers();
                      },
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 14),

          // Papers List
          if (_isLoadingEditPapers)
            Container(
              padding: const EdgeInsets.all(24),
              alignment: Alignment.center,
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF4F46E5))),
                  SizedBox(width: 12),
                  Text('Loading existing papers from Supabase...', style: TextStyle(fontSize: 13, color: Color(0xFF64748B))),
                ],
              ),
            )
          else if (_editPapersError != null)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.error_outline_rounded, size: 20, color: Color(0xFFDC2626)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _editPapersError!,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF991B1B)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: () => _loadMatchingEditPapers(forceRefresh: true),
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Retry'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFDC2626),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            )
          else if (_availableEditPapers.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.info_outline_rounded, size: 20, color: Color(0xFFD97706)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'No existing $_sourceCategory papers found for $_examName matching current filters.',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF92400E)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'You can switch exams or categories above, or create a brand new paper instead.',
                    style: TextStyle(fontSize: 12, color: Color(0xFFB45309)),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() {
                        _workflowMode = 'create';
                        _selectedEditPaperId = null;
                        _selectedEditPaperRecord = null;
                        _applyExamDefaults(_examName);
                      });
                    },
                    icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
                    label: const Text('Switch to Create New Paper'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFB45309),
                      side: const BorderSide(color: Color(0xFFD97706)),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            Text(
              'Select Paper to Edit (${_availableEditPapers.length} available):',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
            ),
            const SizedBox(height: 8),
            Container(
              constraints: const BoxConstraints(maxHeight: 260),
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFFE2E8F0)),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _availableEditPapers.length,
                separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
                itemBuilder: (context, idx) {
                  final paper = _availableEditPapers[idx];
                  final paperId = (paper['id'] ?? paper['paper_id'] ?? '').toString();
                  final title = (paper['paper_name'] ?? paper['title'] ?? 'Unnamed Paper').toString();
                  final count = paper['question_count'] ?? paper['saved_questions_count'] ?? 180;
                  final status = (paper['status'] ?? 'Published').toString();
                  final year = (paper['year'] ?? '').toString();
                  final isSelected = _selectedEditPaperId == paperId;

                  return InkWell(
                    onTap: () => _selectExistingPaperForEdit(paper),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      color: isSelected ? const Color(0xFFEEF2FF) : Colors.white,
                      child: Row(
                        children: [
                          Icon(
                            isSelected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                            size: 18,
                            color: isSelected ? const Color(0xFF4F46E5) : const Color(0xFF94A3B8),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                    color: isSelected ? const Color(0xFF1E1B4B) : const Color(0xFF1E293B),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    if (year.isNotEmpty) ...[
                                      Text(
                                        year,
                                        style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                      ),
                                      const Text(' · ', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                                    ],
                                    Text(
                                      '$count questions',
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF4F46E5)),
                                    ),
                                    const Text(' · ', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                                    Text(
                                      status,
                                      style: const TextStyle(fontSize: 11, color: Color(0xFF16A34A), fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          if (isSelected)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE0E7FF),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Text(
                                'Selected for Edit',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF3730A3)),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],

          if (_selectedEditPaperId != null && _selectedEditPaperRecord != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFA7F3D0)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Editing existing paper — changes will update this paper and its questions.',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF065F46)),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Canonical ID: $_selectedEditPaperId · Question Count: ${_selectedEditPaperRecord?['question_count'] ?? _questionCountCtrl.text} · Status: ${_selectedEditPaperRecord?['status'] ?? 'Published'}',
                          style: const TextStyle(fontSize: 11.5, color: Color(0xFF047857)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ==========================================
  // CARD 1: PAPER / EXAM DETAILS
  // ==========================================
  Widget _buildPaperExamDetailsCard() {
    return _buildCardContainer(
      title: 'Paper / Exam Details',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_workflowMode == 'edit') ...[
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFF59E0B)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.edit_note_rounded, color: Color(0xFFB45309), size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _selectedEditPaperId != null
                          ? 'Editing existing paper: ${_paperNameCtrl.text} (ID: $_selectedEditPaperId). Adjusting details below will update this canonical paper record upon save.'
                          : 'Select an existing paper from the card above to load and edit its metadata.',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF92400E)),
                    ),
                  ),
                ],
              ),
            ),
          ],
          // Row 1 (5 Dropdowns)
          LayoutBuilder(
            builder: (context, constraints) {
              return _buildResponsiveGrid(
                constraints: constraints,
                columns: 5,
                children: [
                  _buildDropdownField(
                    label: 'Source Category *',
                    value: _sourceCategory,
                    items: ['PYQ', 'NTA', 'Questions', 'Test Series'],
                    onChanged: (val) {
                      setState(() {
                        _sourceCategory = val!;
                        if (_workflowMode == 'edit') {
                          _selectedEditPaperId = null;
                          _selectedEditPaperRecord = null;
                          _loadMatchingEditPapers();
                        }
                        if (_sourceCategory == 'Test Series') {
                          if (_availableTestSeriesList.isNotEmpty) {
                            _testSeriesOption = 'existing';
                            _existingTestSeries = _availableTestSeriesList.first;
                            _onExistingTestSeriesSelected(_existingTestSeries);
                          } else {
                            _testSeriesOption = 'new';
                            _onNewTestSeriesOptionSelected();
                          }
                        } else if (_sourceCategory == 'PYQ' && !['NEET', 'JEE Main', 'JEE Advanced', 'AIIMS'].contains(_examName)) {
                          _examName = 'NEET';
                          _applyExamDefaults('NEET');
                        }
                      });
                    },
                  ),
                  _buildDropdownField(
                    label: 'Exam Name *',
                    value: ['NEET', 'JEE Main', 'JEE Advanced', 'AIIMS', 'CUET', 'CBSE 12'].contains(_examName) ? _examName : 'NEET',
                    items: _sourceCategory == 'PYQ'
                        ? ['NEET', 'JEE Main', 'JEE Advanced', 'AIIMS']
                        : ['NEET', 'JEE Main', 'JEE Advanced', 'AIIMS', 'CUET', 'CBSE 12'],
                    onChanged: (val) {
                      if (val != null && val != _examName) {
                        _onExamChanged(val);
                      }
                    },
                  ),
                  _buildDropdownField(
                    label: 'Year *',
                    value: _year,
                    items: availableYears,
                    onChanged: (val) => setState(() => _year = val!),
                  ),
                  _buildDropdownField(
                    label: 'Phase / Session *',
                    value: _phaseSession,
                    items: ['Phase 1', 'Phase 2', 'Session 1', 'Session 2', 'Full Paper'],
                    onChanged: (val) => setState(() => _phaseSession = val!),
                  ),
                  _buildDropdownField(
                    label: 'Paper Type *',
                    value: _paperType,
                    items: ['Medical (UG)', 'Engineering', 'Foundation', 'Board'],
                    onChanged: (val) => setState(() => _paperType = val!),
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.visibility_outlined, size: 18, color: Color(0xFF4F46E5)),
                    SizedBox(width: 8),
                    Text(
                      'Visibility / Available In * (Select all modules where these questions should appear)',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF1E293B)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    FilterChip(
                      label: const Text('Custom Practice'),
                      selected: _visCustomPractice,
                      onSelected: (val) => setState(() => _visCustomPractice = val),
                      selectedColor: const Color(0xFFE0E7FF),
                      checkmarkColor: const Color(0xFF4F46E5),
                    ),
                    FilterChip(
                      label: const Text('Custom Test'),
                      selected: _visCustomTest,
                      onSelected: (val) => setState(() => _visCustomTest = val),
                      selectedColor: const Color(0xFFE0E7FF),
                      checkmarkColor: const Color(0xFF4F46E5),
                    ),
                    FilterChip(
                      label: const Text('PYQ Practice'),
                      selected: _visPyqPractice,
                      onSelected: (val) => setState(() => _visPyqPractice = val),
                      selectedColor: const Color(0xFFE0E7FF),
                      checkmarkColor: const Color(0xFF4F46E5),
                    ),
                    FilterChip(
                      label: const Text('NTA Questions'),
                      selected: _visNtaQuestions,
                      onSelected: (val) => setState(() => _visNtaQuestions = val),
                      selectedColor: const Color(0xFFE0E7FF),
                      checkmarkColor: const Color(0xFF4F46E5),
                    ),
                    FilterChip(
                      label: const Text('Test Series'),
                      selected: _visTestSeries,
                      onSelected: (val) => setState(() => _visTestSeries = val),
                      selectedColor: const Color(0xFFE0E7FF),
                      checkmarkColor: const Color(0xFF4F46E5),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Conditional Test Series Card Block (When Source Category == 'Test Series')
          if (_sourceCategory == 'Test Series') ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFBBF7D0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.auto_awesome_rounded, color: Color(0xFF16A34A), size: 20),
                      SizedBox(width: 8),
                      Text(
                        'Test Series Paper Question Source *',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Select existing PYQ paper, NTA paper, or Question Bank to build this Test Series paper directly, or enter questions manually.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF166534)),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        avatar: const Icon(Icons.history_edu_rounded, size: 16),
                        label: const Text('Existing PYQ Paper'),
                        selected: _uploadMethod == 'pyq',
                        selectedColor: const Color(0xFFDCFCE7),
                        onSelected: (sel) {
                          if (sel) {
                            setState(() {
                              _uploadMethod = 'pyq';
                              _selectedSourceType = 'pyq';
                              _questionSourceMode = 'existing';
                              if (_step1PyqPapersList.isEmpty) _loadStep1PyqPapers();
                            });
                          }
                        },
                      ),
                      ChoiceChip(
                        avatar: const Icon(Icons.menu_book_rounded, size: 16),
                        label: const Text('Existing NTA Question Paper'),
                        selected: _uploadMethod == 'nta',
                        selectedColor: const Color(0xFFDCFCE7),
                        onSelected: (sel) {
                          if (sel) {
                            setState(() {
                              _uploadMethod = 'nta';
                              _selectedSourceType = 'nta';
                              _questionSourceMode = 'existing';
                              if (_step1NtaPapersList.isEmpty) _loadStep1NtaPapers();
                            });
                          }
                        },
                      ),
                      ChoiceChip(
                        avatar: const Icon(Icons.quiz_rounded, size: 16),
                        label: const Text('Question Bank / Question Set'),
                        selected: _uploadMethod == 'qbank',
                        selectedColor: const Color(0xFFDCFCE7),
                        onSelected: (sel) {
                          if (sel) {
                            setState(() {
                              _uploadMethod = 'qbank';
                              _selectedSourceType = 'qbank';
                              _questionSourceMode = 'existing';
                              if (_step1QBankResults.isEmpty) _loadStep1QBankQuestions();
                            });
                          }
                        },
                      ),
                      ChoiceChip(
                        avatar: const Icon(Icons.edit_note_rounded, size: 16),
                        label: const Text('Enter Questions Manually'),
                        selected: _uploadMethod == 'manual',
                        selectedColor: const Color(0xFFDCFCE7),
                        onSelected: (sel) {
                          if (sel) {
                            setState(() {
                              _uploadMethod = 'manual';
                              _questionSourceMode = 'new';
                            });
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFEEF2FF),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFC7D2FE)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Test Series Option *',
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF3730A3)),
                      ),
                      if (_availableTestSeriesList.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: const Color(0xFFE0E7FF), borderRadius: BorderRadius.circular(12)),
                          child: Text(
                            '${_availableTestSeriesList.length} Available in DB',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF3730A3)),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Row(
                        children: [
                          Radio<String>(
                            value: 'existing',
                            groupValue: _testSeriesOption,
                            activeColor: const Color(0xFF4F46E5),
                            onChanged: (val) {
                              if (_availableTestSeriesList.isNotEmpty) {
                                setState(() {
                                  _testSeriesOption = val!;
                                  if (_existingTestSeries.isEmpty || !_availableTestSeriesList.contains(_existingTestSeries)) {
                                    _existingTestSeries = _availableTestSeriesList.first;
                                  }
                                  _onExistingTestSeriesSelected(_existingTestSeries);
                                });
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('No test series created yet. Please select "Create New Test Series".'),
                                    backgroundColor: Color(0xFF4F46E5),
                                  ),
                                );
                              }
                            },
                          ),
                          Text(
                            'Select Existing Test Series (${_availableTestSeriesList.length})',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF1E1B4B)),
                          ),
                        ],
                      ),
                      const SizedBox(width: 24),
                      Row(
                        children: [
                          Radio<String>(
                            value: 'new',
                            groupValue: _testSeriesOption,
                            activeColor: const Color(0xFF4F46E5),
                            onChanged: (val) => _onNewTestSeriesOptionSelected(),
                          ),
                          const Text('Create New Test Series', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF1E1B4B))),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_testSeriesOption == 'existing') ...[
                    if (_availableTestSeriesList.isNotEmpty)
                      _buildDropdownField(
                        label: 'Select Test Series *',
                        value: _availableTestSeriesList.contains(_existingTestSeries)
                            ? _existingTestSeries
                            : _availableTestSeriesList.first,
                        items: _availableTestSeriesList,
                        onChanged: (val) => _onExistingTestSeriesSelected(val!),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(8)),
                        child: const Row(
                          children: [
                            Icon(Icons.info_outline_rounded, color: Color(0xFFD97706), size: 18),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'No test series found in database. Please click "Create New Test Series" above to create your first series.',
                                style: TextStyle(fontSize: 12, color: Color(0xFF92400E), fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ] else ...[
                    _buildTextField(
                      label: 'New Test Series Title *',
                      controller: _newTestSeriesCtrl,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '✓ Standard specifications (Total Marks: ${_totalMarksCtrl.text}, Total Questions: ${_questionCountCtrl.text}, Conducting Body: $_conductingBody) are automatically filled for $_examName.',
                      style: const TextStyle(fontSize: 11, color: Color(0xFF4F46E5), fontWeight: FontWeight.w600),
                    ),
                  ],

                  const SizedBox(height: 12),
                  // Test Series Description
                  _buildTextField(
                    label: 'Test Series Description / Features',
                    controller: _testSeriesDescCtrl,
                  ),

                  const SizedBox(height: 12),
                  // Banner URL & Free toggle
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: _buildTextField(
                          label: 'Banner Image URL',
                          controller: _testSeriesBannerCtrl,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        flex: 2,
                        child: Row(
                          children: [
                            Checkbox(
                              value: _testSeriesIsFree,
                              activeColor: const Color(0xFF4F46E5),
                              onChanged: (v) => setState(() => _testSeriesIsFree = v ?? false),
                            ),
                            const Text('100% Free Series', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E1B4B))),
                          ],
                        ),
                      ),
                    ],
                  ),

                  if (!_testSeriesIsFree) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _buildTextField(
                            label: 'Discounted Price (₹)',
                            controller: _testSeriesPriceCtrl,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildTextField(
                            label: 'Original Price / MRP (₹)',
                            controller: _testSeriesOrigPriceCtrl,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildTextField(
                            label: 'Purchase Link / URL',
                            controller: _testSeriesPurchaseLinkCtrl,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildTextField(
                            label: 'Button Text',
                            controller: _testSeriesButtonTextCtrl,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Card 2: Paper in this Test Series (Select Existing or Create New)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFBBF7D0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Paper in this Test Series *',
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF166534)),
                      ),
                      if (_availablePapersForSelectedSeries.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(12)),
                          child: Text(
                            '${_availablePapersForSelectedSeries.length} Existing Papers',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Row(
                        children: [
                          Radio<String>(
                            value: 'existing',
                            groupValue: _paperOption,
                            activeColor: const Color(0xFF16A34A),
                            onChanged: (val) {
                              if (_availablePapersForSelectedSeries.isNotEmpty) {
                                setState(() {
                                  _paperOption = val!;
                                  if (_existingPaper.isEmpty || !_availablePapersForSelectedSeries.contains(_existingPaper)) {
                                    _existingPaper = _availablePapersForSelectedSeries.first;
                                  }
                                  _onExistingPaperSelected(_existingPaper);
                                });
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('No existing papers in this test series yet. Please select "Create New Paper".'),
                                    backgroundColor: Color(0xFF16A34A),
                                  ),
                                );
                              }
                            },
                          ),
                          Text(
                            'Select Existing Paper (${_availablePapersForSelectedSeries.length})',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF14532D)),
                          ),
                        ],
                      ),
                      const SizedBox(width: 24),
                      Row(
                        children: [
                          Radio<String>(
                            value: 'new',
                            groupValue: _paperOption,
                            activeColor: const Color(0xFF16A34A),
                            onChanged: (val) => _onNewPaperOptionSelected(),
                          ),
                          const Text('Create New Paper', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF14532D))),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_paperOption == 'existing') ...[
                    if (_availablePapersForSelectedSeries.isNotEmpty) ...[
                      _buildDropdownField(
                        label: 'Select Existing Paper *',
                        value: _availablePapersForSelectedSeries.contains(_existingPaper)
                            ? _existingPaper
                            : _availablePapersForSelectedSeries.first,
                        items: _availablePapersForSelectedSeries,
                        onChanged: (val) => _onExistingPaperSelected(val!),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: _selectedPaperPendingQNumbers.isEmpty ? const Color(0xFFDCFCE7) : const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: _selectedPaperPendingQNumbers.isEmpty ? const Color(0xFF86EFAC) : const Color(0xFFFCA5A5)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  _selectedPaperPendingQNumbers.isEmpty ? Icons.check_circle_rounded : Icons.pending_actions_rounded,
                                  color: _selectedPaperPendingQNumbers.isEmpty ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                                  size: 16,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '✓ Auto-fetched parameters for "$_existingPaper": Total Marks: ${_totalMarksCtrl.text} | Questions: ${_questionCountCtrl.text} | Duration: ${_durationCtrl.text}m | Marking: ${_positiveMarksCtrl.text}/${_negativeMarksCtrl.text}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: _selectedPaperPendingQNumbers.isEmpty ? const Color(0xFF15803D) : const Color(0xFF991B1B),
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Text(
                                  _isLoadingPaperPendingStatus
                                      ? 'Checking pending question status...'
                                      : (_selectedPaperPendingQNumbers.isEmpty
                                          ? '✓ Upload Status: All ${_questionCountCtrl.text} questions saved!'
                                          : '⚠️ Upload Status: $_selectedPaperSavedCount / ${_questionCountCtrl.text} Saved | Pending (${_selectedPaperPendingQNumbers.length}):'),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.bold,
                                    color: _selectedPaperPendingQNumbers.isEmpty ? const Color(0xFF15803D) : const Color(0xFFB91C1C),
                                  ),
                                ),
                              ],
                            ),
                            if (!_isLoadingPaperPendingStatus && _selectedPaperPendingQNumbers.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 4,
                                runSpacing: 4,
                                children: [
                                  ..._selectedPaperPendingQNumbers.take(25).map((qNum) {
                                    return Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(color: const Color(0xFFEF4444)),
                                      ),
                                      child: Text(
                                        'Q$qNum',
                                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFFDC2626)),
                                      ),
                                    );
                                  }),
                                  if (_selectedPaperPendingQNumbers.length > 25)
                                    Padding(
                                      padding: const EdgeInsets.only(left: 4, top: 2),
                                      child: Text(
                                        '+${_selectedPaperPendingQNumbers.length - 25} more pending...',
                                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF991B1B)),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFFBFDBFE)),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(Icons.info_outline_rounded, color: Color(0xFF1D4ED8), size: 16),
                                    SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Paper structure created. Click "Proceed to Step 2 (Question Upload)" below to bulk upload or paste the questions.',
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF1E40AF)),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ] else
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(8)),
                        child: Row(
                          children: [
                            const Icon(Icons.info_outline_rounded, color: Color(0xFFD97706), size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'No papers recorded under "$_existingTestSeries" yet. Click "Create New Paper" above to add the first paper.',
                                style: const TextStyle(fontSize: 12, color: Color(0xFF92400E), fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                  const SizedBox(height: 14),
                  _buildTextField(
                    label: _sourceCategory == 'Test Series' ? 'Destination Test Name in Series *' : 'Paper Name *',
                    controller: _paperNameCtrl,
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(6)),
                    child: Row(
                      children: [
                        const Icon(Icons.auto_awesome_rounded, color: Color(0xFF2563EB), size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '✓ Pre-filled standard defaults for $_examName: Total Marks (${_totalMarksCtrl.text}), Total Questions (${_questionCountCtrl.text}), Conducting Body ($_conductingBody). Destination test name is kept distinct from source papers.',
                            style: const TextStyle(fontSize: 11, color: Color(0xFF1D4ED8), fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_selectedSourcePaperName.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFF86EFAC)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.link_rounded, color: Color(0xFF16A34A), size: 20),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Destination Test: ${_paperNameCtrl.text.trim().isNotEmpty ? _paperNameCtrl.text.trim() : "Bio Fst Test 1"}',
                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF14532D)),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Source Paper: $_selectedSourcePaperName  (canonical source preserved)',
                                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF15803D), fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Select Question Subset Mode:',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF166534)),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              ChoiceChip(
                                label: const Text('Biology Only (90 Qs)'),
                                selected: _selectedSourcePaperMode == 'biology',
                                selectedColor: const Color(0xFFBBF7D0),
                                onSelected: (sel) {
                                  if (sel) {
                                    if (_addedSources.isNotEmpty) {
                                      _applyModeToSource(0, 'biology');
                                    } else {
                                      setState(() => _selectedSourcePaperMode = 'biology');
                                    }
                                  }
                                },
                              ),
                              ChoiceChip(
                                label: const Text('Physics Only (45 Qs)'),
                                selected: _selectedSourcePaperMode == 'physics',
                                selectedColor: const Color(0xFFBAE6FD),
                                onSelected: (sel) {
                                  if (sel) {
                                    if (_addedSources.isNotEmpty) {
                                      _applyModeToSource(0, 'physics');
                                    } else {
                                      setState(() => _selectedSourcePaperMode = 'physics');
                                    }
                                  }
                                },
                              ),
                              ChoiceChip(
                                label: const Text('Chemistry Only (45 Qs)'),
                                selected: _selectedSourcePaperMode == 'chemistry',
                                selectedColor: const Color(0xFFFED7AA),
                                onSelected: (sel) {
                                  if (sel) {
                                    if (_addedSources.isNotEmpty) {
                                      _applyModeToSource(0, 'chemistry');
                                    } else {
                                      setState(() => _selectedSourcePaperMode = 'chemistry');
                                    }
                                  }
                                },
                              ),
                              ChoiceChip(
                                label: const Text('Full Paper (180 Qs)'),
                                selected: _selectedSourcePaperMode == 'full',
                                selectedColor: const Color(0xFFDDD6FE),
                                onSelected: (sel) {
                                  if (sel) {
                                    if (_addedSources.isNotEmpty) {
                                      _applyModeToSource(0, 'full');
                                    } else {
                                      setState(() => _selectedSourcePaperMode = 'full');
                                    }
                                  }
                                },
                              ),
                              ChoiceChip(
                                label: const Text('Custom Selection'),
                                selected: _selectedSourcePaperMode == 'custom',
                                selectedColor: const Color(0xFFFDE68A),
                                onSelected: (sel) {
                                  if (sel) {
                                    if (_addedSources.isNotEmpty) {
                                      _openCustomQuestionSelectorModal(0);
                                    } else {
                                      setState(() => _selectedSourcePaperMode = 'custom');
                                    }
                                  }
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '✓ Current Selection: ${_getModeDisplayName(_selectedSourcePaperMode)} • ${_allDeduplicatedQuestions.length} Questions (${_allDeduplicatedQuestions.length * 4} Marks)',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],

          const SizedBox(height: 20),

          // Row 2 (5 Fields)
          LayoutBuilder(
            builder: (context, constraints) {
              return _buildResponsiveGrid(
                constraints: constraints,
                columns: 5,
                children: [
                  if (_sourceCategory == 'Test Series')
                    _buildTextField(
                      label: 'Paper Code (Optional)',
                      controller: _paperCodeCtrl,
                    )
                  else
                    _buildTextField(
                      label: 'Paper Name *',
                      controller: _paperNameCtrl,
                    ),
                  if (_sourceCategory != 'Test Series')
                    _buildTextField(
                      label: 'Paper Code (Optional)',
                      controller: _paperCodeCtrl,
                    ),
                  _buildDropdownField(
                    label: 'Language *',
                    value: _language,
                    items: ['English', 'Hindi', 'Bilingual'],
                    onChanged: (val) => setState(() => _language = val!),
                  ),
                  _buildDropdownField(
                    label: 'Conducting Body *',
                    value: _conductingBody,
                    items: ['NTA', 'CBSE', 'IIT', 'AIIMS', 'State Board', 'neet-jee.in'],
                    onChanged: (val) => setState(() => _conductingBody = val!),
                  ),
                  _buildTextField(
                    label: 'Question Count *',
                    controller: _questionCountCtrl,
                    keyboardType: TextInputType.number,
                  ),
                  if (_sourceCategory == 'Test Series')
                    _buildDropdownField(
                      label: 'Paper Type *',
                      value: _paperType,
                      items: ['Medical (UG)', 'Engineering', 'Foundation', 'Board'],
                      onChanged: (val) => setState(() => _paperType = val!),
                    ),
                ],
              );
            },
          ),

          const SizedBox(height: 20),

          // Row 3 (6 Fields including Test Date & Time)
          LayoutBuilder(
            builder: (context, constraints) {
              return _buildResponsiveGrid(
                constraints: constraints,
                columns: 6,
                children: [
                  _buildTextField(
                    label: 'Total Marks *',
                    controller: _totalMarksCtrl,
                    keyboardType: TextInputType.number,
                  ),
                  _buildTextField(
                    label: 'Duration (Minutes) *',
                    controller: _durationCtrl,
                    keyboardType: TextInputType.number,
                  ),
                  GestureDetector(
                    onTap: _pickTestDateTime,
                    child: AbsorbPointer(
                      child: _buildTextField(
                        label: 'Test Date & Time *',
                        controller: _testDateTimeCtrl,
                      ),
                    ),
                  ),
                  _buildDropdownField(
                    label: 'Negative Marking *',
                    value: _negativeMarking,
                    items: ['Yes', 'No'],
                    onChanged: (val) => setState(() => _negativeMarking = val!),
                  ),
                  _buildTextField(
                    label: 'Negative Marks',
                    controller: _negativeMarksCtrl,
                  ),
                  _buildTextField(
                    label: 'Positive Marks',
                    controller: _positiveMarksCtrl,
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 24),

          // Row 4: Split Subjects Checkboxes + Paper Shift Dropdown
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Left: Subjects Checkboxes
              Expanded(
                flex: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildFieldLabel('Subjects In This Paper (Select all that apply) *'),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        _buildCheckboxItem('Physics', _subjectPhysics, (v) => setState(() => _subjectPhysics = v!)),
                        _buildCheckboxItem('Chemistry', _subjectChemistry, (v) => setState(() => _subjectChemistry = v!)),
                        if (_examName.contains('JEE'))
                          _buildCheckboxItem('Mathematics', _subjectMathematics, (v) => setState(() => _subjectMathematics = v!))
                        else ...[
                          _buildCheckboxItem('Botany', _subjectBotany, (v) => setState(() => _subjectBotany = v!)),
                          _buildCheckboxItem('Zoology', _subjectZoology, (v) => setState(() => _subjectZoology = v!)),
                        ],
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 24),

              // Right: Paper Shift Dropdown
              Expanded(
                flex: 4,
                child: _buildDropdownField(
                  label: 'Paper Shift (If Applicable)',
                  value: _paperShift,
                  hintText: 'Select Shift',
                  items: ['Select Shift', 'Shift 1 (Morning)', 'Shift 2 (Afternoon)', 'N/A'],
                  onChanged: (val) => setState(() => _paperShift = val == 'Select Shift' ? null : val),
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Row 5: Instructions
          _buildFieldLabel('Instructions (Optional)'),
          const SizedBox(height: 8),
          TextField(
            controller: _instructionsCtrl,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: 'Enter paper instructions or notes...',
              hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
              contentPadding: const EdgeInsets.all(12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: const BorderSide(color: Color(0xFF4F46E5), width: 1.5),
              ),
            ),
          ),

          const SizedBox(height: 24),
          _buildQuickOptionsPresetCard(),
        ],
      ),
    );
  }

  Widget _buildQuickOptionsPresetCard() {
    final List<Map<String, String>> presets = [
      {'key': '1_2_3_4', 'badge': '1, 2, 3, 4', 'label': 'Option A=1, B=2, C=3, D=4'},
      {'key': 'A_B_C_D', 'badge': 'A, B, C, D', 'label': 'Option A=A, B=B, C=C, D=D'},
      {'key': '(1)_(2)_(3)_(4)', 'badge': '(1), (2), (3), (4)', 'label': 'Option A=(1), B=(2), C=(3), D=(4)'},
      {'key': '(A)_(B)_(C)_(D)', 'badge': '(A), (B), (C), (D)', 'label': 'Option A=(A), B=(B), C=(C), D=(D)'},
      {'key': 'blank', 'badge': 'Blank', 'label': 'Manual Custom Text'},
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.bolt_rounded, size: 20, color: Color(0xFF2563EB)),
              SizedBox(width: 8),
              Text(
                '⚡ 1-Click Bulk Option Set (Fast Question Upload)',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Select a default option preset for all questions in this paper so option text is pre-filled automatically.',
            style: TextStyle(fontSize: 11.5, color: Color(0xFF1E40AF)),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: presets.map((p) {
              final isSel = (_defaultOptionPreset == p['key']);
              return ChoiceChip(
                label: Text(
                  '${p['badge']}  (${p['label']})',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSel ? FontWeight.bold : FontWeight.w600,
                    color: isSel ? const Color(0xFF1E40AF) : const Color(0xFF334155),
                  ),
                ),
                selected: isSel,
                onSelected: (val) {
                  if (val) setState(() => _defaultOptionPreset = p['key']!);
                },
                selectedColor: const Color(0xFFDBEAFE),
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(
                    color: isSel ? const Color(0xFF2563EB) : const Color(0xFFCBD5E1),
                    width: isSel ? 1.5 : 1.0,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // CARD 2: UPLOAD OPTIONS
  // ==========================================
  Widget _buildUploadOptionsCard() {
    final bool isExistingMode = _questionSourceMode == 'existing' ||
        _uploadMethod == 'pyq' ||
        _uploadMethod == 'nta' ||
        _uploadMethod == 'qbank' ||
        _uploadMethod == 'combine';

    return _buildCardContainer(
      title: 'Upload Options',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Left Column: Upload Method Radio Buttons
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Upload Method / Question Source',
                      style: TextStyle(
                        fontSize: 13,
                        color: Color(0xFF64748B),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildRadioButton(
                      title: 'Enter Questions Manually',
                      value: 'manual',
                      groupValue: _uploadMethod,
                      onChanged: (val) => setState(() {
                        _uploadMethod = val!;
                        _questionSourceMode = 'new';
                      }),
                    ),
                    const SizedBox(height: 8),
                    _buildRadioButton(
                      title: 'Upload from Excel / CSV',
                      value: 'excel',
                      groupValue: _uploadMethod,
                      onChanged: (val) => setState(() {
                        _uploadMethod = val!;
                        _questionSourceMode = 'new';
                      }),
                    ),
                    const SizedBox(height: 8),
                    _buildRadioButton(
                      title: 'Upload from JSON File',
                      value: 'json',
                      groupValue: _uploadMethod,
                      onChanged: (val) => setState(() {
                        _uploadMethod = val!;
                        _questionSourceMode = 'new';
                      }),
                    ),
                    const SizedBox(height: 8),
                    _buildRadioButton(
                      title: 'Copy & Paste',
                      value: 'paste',
                      groupValue: _uploadMethod,
                      onChanged: (val) => setState(() {
                        _uploadMethod = val!;
                        _questionSourceMode = 'new';
                      }),
                    ),
                    const SizedBox(height: 8),
                    _buildRadioButton(
                      title: 'Existing PYQ Paper',
                      value: 'pyq',
                      groupValue: _uploadMethod,
                      onChanged: (val) {
                        setState(() {
                          _uploadMethod = val!;
                          _selectedSourceType = 'pyq';
                          _questionSourceMode = 'existing';
                          if (_step1PyqPapersList.isEmpty) _loadStep1PyqPapers();
                        });
                      },
                    ),
                    const SizedBox(height: 8),
                    _buildRadioButton(
                      title: 'Existing NTA Question Paper',
                      value: 'nta',
                      groupValue: _uploadMethod,
                      onChanged: (val) {
                        setState(() {
                          _uploadMethod = val!;
                          _selectedSourceType = 'nta';
                          _questionSourceMode = 'existing';
                          if (_step1NtaPapersList.isEmpty) _loadStep1NtaPapers();
                        });
                      },
                    ),
                    const SizedBox(height: 8),
                    _buildRadioButton(
                      title: 'Question Bank / Question Set',
                      value: 'qbank',
                      groupValue: _uploadMethod,
                      onChanged: (val) {
                        setState(() {
                          _uploadMethod = val!;
                          _selectedSourceType = 'qbank';
                          _questionSourceMode = 'existing';
                          if (_step1QBankResults.isEmpty) _loadStep1QBankQuestions();
                        });
                      },
                    ),
                    const SizedBox(height: 8),
                    _buildRadioButton(
                      title: 'Combine Multiple Sources',
                      value: 'combine',
                      groupValue: _uploadMethod,
                      onChanged: (val) {
                        setState(() {
                          _uploadMethod = val!;
                          _selectedSourceType = 'combine';
                          _questionSourceMode = 'existing';
                        });
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 24),

              // Right Column: Existing Content, JSON Upload, or Recommended Excel Banner
              Expanded(
                flex: 5,
                child: isExistingMode
                    ? Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0FDF4),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFBBF7D0)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: const Color(0xFFDCFCE7),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: const Color(0xFF86EFAC)),
                              ),
                              child: const Icon(
                                Icons.storage_rounded,
                                color: Color(0xFF16A34A),
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Reuse Existing Content',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF15803D),
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  const Text(
                                    'Reuse existing PYQ, NTA, and Question Bank content without duplicating question records.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF475569),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      )
                    : (_uploadMethod == 'json'
                        ? _buildJsonUploadPanel()
                        : Container(
                            padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5F3FF),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE0E7FF), width: 1),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: const Color(0xFFEEF2FF),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: const Color(0xFFC7D2FE)),
                              ),
                              child: const Icon(
                                Icons.article_outlined,
                                color: Color(0xFF4F46E5),
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Recommended Excel Format',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF4F46E5),
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  const Text(
                                    'Download our sample Excel file and fill your questions.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  OutlinedButton.icon(
                                    onPressed: () {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text('Downloading sample Excel file...'),
                                          duration: Duration(seconds: 2),
                                        ),
                                      );
                                    },
                                    icon: const Icon(Icons.download_rounded, size: 16, color: Color(0xFF4F46E5)),
                                    label: const Text(
                                      'Download Sample File',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF4F46E5),
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      side: const BorderSide(color: Color(0xFF4F46E5), width: 1.2),
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      )),
              ),
            ],
          ),

          // If Existing Content Mode is active, render picker & selected sources summary
          if (isExistingMode) ...[
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFCBD5E1)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'SELECT EXISTING CONTENT',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A), letterSpacing: 0.5),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Select one or multiple existing sources to build this paper.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 16),

                  // Source Type Chips
                  Row(
                    children: [
                      _buildSourceTypeChip('pyq', 'Existing PYQ Paper', Icons.history_edu_rounded),
                      const SizedBox(width: 8),
                      _buildSourceTypeChip('nta', 'Existing NTA Question Paper', Icons.collections_bookmark_rounded),
                      const SizedBox(width: 8),
                      _buildSourceTypeChip('qbank', 'Question Bank', Icons.storage_rounded),
                      const SizedBox(width: 8),
                      _buildSourceTypeChip('qset', 'Question Set', Icons.auto_stories_rounded),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // Active Tab Content View
                  if (_selectedSourceType == 'pyq') _buildStep1PyqPicker(),
                  if (_selectedSourceType == 'nta') _buildStep1NtaPicker(),
                  if (_selectedSourceType == 'qbank') _buildStep1QBankPicker(),
                  if (_selectedSourceType == 'qset') _buildStep1QSetPicker(),

                  const SizedBox(height: 24),

                  // Added Sources Summary List
                  if (_addedSources.isNotEmpty) ...[
                    const Divider(),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'SELECTED SOURCES & CONTENT SUMMARY',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                        ),
                        OutlinedButton.icon(
                          onPressed: () {
                            setState(() => _selectedSourceType = 'pyq');
                          },
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: const Text('+ Add Another Source'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF4F46E5),
                            side: const BorderSide(color: Color(0xFF4F46E5)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Column(
                      children: List.generate(_addedSources.length, (idx) {
                        final src = _addedSources[idx];
                        final breakdown = _getSourceSubjectBreakdown(src);
                        final currentMode = src['selectionMode']?.toString() ?? 'full';
                        final customSelectedIds = (src['customSelectedIds'] as Set<String>?) ?? <String>{};
                        final bool isJee = breakdown['isJee'] == true;
                        final int rawTotal = breakdown['total'] as int? ?? 0;
                        final int selectedCount = src['count'] as int? ?? 0;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFCBD5E1)),
                            boxShadow: const [
                              BoxShadow(color: Color.fromRGBO(0, 0, 0, 0.02), blurRadius: 4, offset: Offset(0, 2)),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEEF2FF),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      src['type'].toString().toUpperCase(),
                                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF4F46E5)),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          src['name'].toString(),
                                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                                        ),
                                        const SizedBox(height: 2),
                                        Row(
                                          children: [
                                            Text(
                                              'Source contains $rawTotal total questions',
                                              style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                            ),
                                            if (rawTotal < 180 && !isJee) ...[
                                              const SizedBox(width: 6),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                                decoration: BoxDecoration(color: const Color(0xFFFEF2F2), borderRadius: BorderRadius.circular(4)),
                                                child: const Text('⚠️ Incomplete Source Paper', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFFDC2626))),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF1F5F9),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      '$selectedCount questions selected',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  IconButton(
                                    tooltip: 'Remove source paper',
                                    icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 20),
                                    onPressed: () {
                                      setState(() {
                                        _addedSources.removeAt(idx);
                                        _questionCountCtrl.text = _allDeduplicatedQuestions.length.toString();
                                      });
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              const Divider(height: 1, color: Color(0xFFE2E8F0)),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  const Icon(Icons.tune_rounded, size: 14, color: Color(0xFF64748B)),
                                  const SizedBox(width: 6),
                                  const Text(
                                    'QUESTION SELECTION',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF64748B), letterSpacing: 0.5),
                                  ),
                                  if (breakdown['unknown'] > 0) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(4)),
                                      child: Text(
                                        '⚠️ ${breakdown['unknown']} unclassified',
                                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFFB45309)),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  _buildSelectionModeChip(
                                    label: 'Full Paper — $rawTotal Qs',
                                    isSelected: currentMode == 'full',
                                    onTap: () => _setSourceSelectionMode(idx, 'full'),
                                    color: const Color(0xFF4F46E5),
                                  ),
                                  if (breakdown['physics'] > 0 || !isJee)
                                    _buildSelectionModeChip(
                                      label: 'Physics — ${breakdown['physics']} Qs',
                                      isSelected: currentMode == 'physics',
                                      onTap: () => _setSourceSelectionMode(idx, 'physics'),
                                      color: const Color(0xFF0284C7),
                                    ),
                                  if (breakdown['chemistry'] > 0 || !isJee)
                                    _buildSelectionModeChip(
                                      label: 'Chemistry — ${breakdown['chemistry']} Qs',
                                      isSelected: currentMode == 'chemistry',
                                      onTap: () => _setSourceSelectionMode(idx, 'chemistry'),
                                      color: const Color(0xFFD97706),
                                    ),
                                  if (!isJee)
                                    _buildSelectionModeChip(
                                      label: 'Biology — ${breakdown['biology']} Qs',
                                      tooltip: (breakdown['botany'] > 0 || breakdown['zoology'] > 0)
                                          ? 'Botany: ${breakdown['botany']} Qs, Zoology: ${breakdown['zoology']} Qs'
                                          : null,
                                      isSelected: currentMode == 'biology',
                                      onTap: () => _setSourceSelectionMode(idx, 'biology'),
                                      color: const Color(0xFF059669),
                                    )
                                  else if (breakdown['mathematics'] > 0 || isJee)
                                    _buildSelectionModeChip(
                                      label: 'Mathematics — ${breakdown['mathematics']} Qs',
                                      isSelected: currentMode == 'mathematics',
                                      onTap: () => _setSourceSelectionMode(idx, 'mathematics'),
                                      color: const Color(0xFF7C3AED),
                                    ),
                                  _buildSelectionModeChip(
                                    label: currentMode == 'custom' && customSelectedIds.isNotEmpty
                                        ? 'Custom (${customSelectedIds.length} Selected)'
                                        : 'Custom Questions Selector',
                                    icon: Icons.checklist_rounded,
                                    isSelected: currentMode == 'custom',
                                    onTap: () => _setSourceSelectionMode(idx, 'custom'),
                                    color: const Color(0xFF2563EB),
                                  ),
                                  if (currentMode == 'custom')
                                    OutlinedButton.icon(
                                      onPressed: () => _openCustomQuestionSelectorModal(idx),
                                      icon: const Icon(Icons.edit_note_rounded, size: 14),
                                      label: const Text('Edit Custom Selection', style: TextStyle(fontSize: 11)),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: const Color(0xFF2563EB),
                                        side: const BorderSide(color: Color(0xFF93C5FD)),
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        minimumSize: Size.zero,
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 16),

                    // Deduplication & Live Summary Box
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.cleaning_services_rounded, color: Color(0xFF2563EB), size: 20),
                              const SizedBox(width: 8),
                              const Text(
                                'Question Source Summary',
                                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF1E40AF)),
                              ),
                              const Spacer(),
                              ElevatedButton.icon(
                                onPressed: _showStep1DeduplicatedPreviewDialog,
                                icon: const Icon(Icons.preview_rounded, size: 16),
                                label: const Text('View Selected Questions'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF2563EB),
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              _buildSummaryStatCard('Total Selected', '$_rawTotalSelectedCount Qs', const Color(0xFF3B82F6)),
                              const SizedBox(width: 12),
                              _buildSummaryStatCard('Duplicates Removed', '${_rawTotalSelectedCount - _allDeduplicatedQuestions.length}', const Color(0xFFEF4444)),
                              const SizedBox(width: 12),
                              _buildSummaryStatCard('Final Unique Questions', '${_allDeduplicatedQuestions.length}', const Color(0xFF16A34A)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ==========================================
  // CARD 3: OTHER SETTINGS & ACTIONS
  // ==========================================
  Widget _buildOtherSettingsCard() {
    return _buildCardContainer(
      title: 'Other Settings',
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Col 1: Difficulty Distribution
              Expanded(
                child: _buildDropdownField(
                  label: 'Difficulty Distribution (Optional)',
                  value: _difficultyDistribution,
                  hintText: 'Select Difficulty Distribution',
                  items: [
                    'Select Difficulty Distribution',
                    'Standard (30% Easy, 50% Medium, 20% Hard)',
                    'Balanced (33% Each)',
                    'Custom'
                  ],
                  onChanged: (val) => setState(() => _difficultyDistribution = val == 'Select Difficulty Distribution' ? null : val),
                ),
              ),

              const SizedBox(width: 20),

              // Col 2: Question Ordering
              Expanded(
                child: _buildDropdownField(
                  label: 'Question Ordering',
                  value: _questionOrdering,
                  items: ['Subject-wise', 'Randomized', 'Sequential'],
                  onChanged: (val) => setState(() => _questionOrdering = val!),
                ),
              ),

              const SizedBox(width: 20),

              // Col 3: Show Section / Subject Breaks
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildFieldLabel('Show Section / Subject Breaks'),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Transform.scale(
                          scale: 0.85,
                          child: Switch(
                            value: _showSectionBreaks,
                            activeColor: Colors.white,
                            activeTrackColor: const Color(0xFF4F46E5),
                            inactiveTrackColor: const Color(0xFFCBD5E1),
                            onChanged: (val) => setState(() => _showSectionBreaks = val),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _showSectionBreaks ? 'Yes' : 'No',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF334155),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 28),

          // Bottom Action Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Left: Cancel Button
              OutlinedButton(
                onPressed: widget.onBack ?? () => Navigator.of(context).maybePop(),
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                ),
                child: const Text(
                  'Cancel',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF334155),
                  ),
                ),
              ),

              // Right: Action Button
              Builder(
                builder: (context) {
                  final bool isEditWorkflow = _workflowMode == 'edit';
                  final bool isExisting = !isEditWorkflow && (_uploadMethod == 'pyq' ||
                      _uploadMethod == 'nta' ||
                      _uploadMethod == 'qbank' ||
                      _uploadMethod == 'combine');

                  final String buttonText = isEditWorkflow
                      ? 'Proceed to Step 2: Edit Questions (${_questionCountCtrl.text.trim().isNotEmpty ? _questionCountCtrl.text.trim() : '0'} Qs)'
                      : (isExisting ? 'Create & Build Paper From Existing Content' : 'Proceed to Add Questions');

                  final IconData buttonIcon = isEditWorkflow
                      ? Icons.edit_note_rounded
                      : (isExisting ? Icons.check_circle_rounded : Icons.arrow_forward_rounded);

                  final Color buttonBg = isEditWorkflow
                      ? const Color(0xFF2563EB)
                      : (isExisting ? const Color(0xFF16A34A) : const Color(0xFF4F46E5));

                  return ElevatedButton.icon(
                    onPressed: _handleProceed,
                    icon: Text(
                      buttonText,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    label: Icon(
                      buttonIcon,
                      size: 18,
                      color: Colors.white,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: buttonBg,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _pickJsonFileInStep1() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.single;
      if (file.bytes == null) {
        setState(() {
          _jsonErrorMsg = 'Could not read file bytes for "${file.name}".';
        });
        return;
      }

      final rawJson = utf8.decode(file.bytes!);
      final String defaultSubj = _subjectPhysics
          ? 'Physics'
          : (_subjectChemistry
              ? 'Chemistry'
              : (_subjectBotany
                  ? 'Botany'
                  : (_subjectZoology ? 'Zoology' : 'Mathematics')));
      final parsed = JsonQuestionParser.parseQuestions(
        rawJson,
        defaultSubject: defaultSubj,
        defaultPositiveMarks: _positiveMarksCtrl.text.trim().isNotEmpty ? _positiveMarksCtrl.text.trim() : '4',
        defaultNegativeMarks: _negativeMarksCtrl.text.trim().isNotEmpty ? _negativeMarksCtrl.text.trim() : '-1',
      );

      setState(() {
        _jsonUploadedQuestions = parsed;
        _jsonFileName = file.name;
        _jsonErrorMsg = null;
        _questionCountCtrl.text = parsed.length.toString();
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Loaded ${parsed.length} questions from ${file.name}'),
            backgroundColor: const Color(0xFF16A34A),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _jsonUploadedQuestions = [];
        _jsonFileName = null;
        _jsonErrorMsg = e.toString().replaceFirst('FormatException: ', '');
      });
    }
  }

  void _showSampleJsonDialog() {
    final sample = JsonQuestionParser.sampleJsonTemplate();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sample JSON Question Format'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: SelectableText(
              sample,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: sample));
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Sample JSON copied to clipboard!')),
              );
            },
            child: const Text('Copy JSON'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildJsonUploadPanel() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F3FF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE0E7FF), width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFFEEF2FF),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFC7D2FE)),
            ),
            child: const Icon(
              Icons.data_object_rounded,
              color: Color(0xFF4F46E5),
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Upload Questions via JSON File',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF4F46E5),
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  'Select a .json file containing a "questions" array (or root array). Questions will load in Step 2.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: _pickJsonFileInStep1,
                      icon: const Icon(Icons.upload_file_rounded, size: 16),
                      label: Text(_jsonFileName != null ? 'Change JSON File' : 'Select JSON File (.json)'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF4F46E5),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: _showSampleJsonDialog,
                      icon: const Icon(Icons.code_rounded, size: 16, color: Color(0xFF4F46E5)),
                      label: const Text(
                        'View / Copy Sample JSON',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF4F46E5)),
                      ),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: Color(0xFF4F46E5), width: 1.2),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                      ),
                    ),
                  ],
                ),
                if (_jsonFileName != null && _jsonUploadedQuestions.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFF86EFAC)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '$_jsonFileName • ${_jsonUploadedQuestions.length} questions ready for Step 2',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF15803D)),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Clear JSON file',
                          icon: const Icon(Icons.close, size: 16, color: Color(0xFF15803D)),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () => setState(() {
                            _jsonUploadedQuestions = [];
                            _jsonFileName = null;
                          }),
                        ),
                      ],
                    ),
                  ),
                ],
                if (_jsonErrorMsg != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Invalid JSON: $_jsonErrorMsg',
                    style: const TextStyle(fontSize: 12, color: Color(0xFFDC2626), fontWeight: FontWeight.w600),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // TIP CARD WIDGET
  // ==========================================
  Widget _buildTipCard() {
    final bool isExisting = _uploadMethod == 'pyq' ||
        _uploadMethod == 'nta' ||
        _uploadMethod == 'qbank' ||
        _uploadMethod == 'combine';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: isExisting ? const Color(0xFFF0FDF4) : const Color(0xFFF8F7FF),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: isExisting ? const Color(0xFFBBF7D0) : const Color(0xFFE0E7FF)),
      ),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: isExisting ? const Color(0xFFDCFCE7) : const Color(0xFFEEF2FF),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: isExisting ? const Color(0xFF86EFAC) : const Color(0xFFC7D2FE)),
            ),
            child: Icon(
              isExisting ? Icons.auto_awesome_rounded : Icons.error_outline_rounded,
              color: isExisting ? const Color(0xFF16A34A) : const Color(0xFF4F46E5),
              size: 16,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              isExisting
                  ? 'Tip: Existing Content Selected — Clicking "Create & Build Paper From Existing Content" will create your paper directly from existing questions. No Step 2 manual entry required.'
                  : (_uploadMethod == 'json'
                      ? 'Tip: JSON Upload Selected — Pick a .json file above to pre-load questions, then click "Proceed to Add Questions" to review, map chapters, and save in Step 2.'
                      : 'Tip: Manual Upload Selected — After clicking "Proceed to Add Questions", you will enter and edit questions in Step 2.'),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isExisting ? const Color(0xFF15803D) : const Color(0xFF4338CA),
              ),
            ),
          ),
        ],
      ),
    );
  }



  Widget _buildSourceTypeChip(String typeKey, String label, IconData icon) {
    final bool selected = _selectedSourceType == typeKey;
    return ChoiceChip(
      avatar: Icon(icon, size: 16, color: selected ? Colors.white : const Color(0xFF4F46E5)),
      label: Text(label),
      selected: selected,
      selectedColor: const Color(0xFF4F46E5),
      labelStyle: TextStyle(
        color: selected ? Colors.white : const Color(0xFF1E293B),
        fontWeight: selected ? FontWeight.bold : FontWeight.w500,
        fontSize: 12,
      ),
      onSelected: (val) {
        if (val) {
          setState(() {
            _selectedSourceType = typeKey;
            if (typeKey == 'pyq' && _step1PyqPapersList.isEmpty) _loadStep1PyqPapers();
            if (typeKey == 'nta' && _step1NtaPapersList.isEmpty) _loadStep1NtaPapers();
            if (typeKey == 'qbank' && _step1QBankResults.isEmpty) _loadStep1QBankQuestions();
            if (typeKey == 'qset' && _step1QuestionSetsList.isEmpty) _loadStep1QuestionSets();
          });
        }
      },
    );
  }

  Widget _buildSummaryStatCard(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B), fontWeight: FontWeight.w500)),
            const SizedBox(height: 2),
            Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectionModeChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    required Color color,
    IconData? icon,
    String? tooltip,
  }) {
    final chip = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.12) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? color : const Color(0xFFCBD5E1),
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: isSelected ? color : const Color(0xFF64748B)),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? color : const Color(0xFF334155),
              ),
            ),
            if (isSelected) ...[
              const SizedBox(width: 6),
              Icon(Icons.check_circle_rounded, size: 14, color: color),
            ],
          ],
        ),
      ),
    );

    if (tooltip != null) {
      return Tooltip(message: tooltip, child: chip);
    }
    return chip;
  }

  Widget _buildStep1PyqPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _step1PyqSearchCtrl,
                onChanged: (_) => _loadStep1PyqPapers(),
                decoration: InputDecoration(
                  hintText: 'Search PYQ papers by name, year, exam...',
                  prefixIcon: const Icon(Icons.search, size: 18),
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 140,
              child: _buildDropdownField(
                label: '',
                value: _step1PyqExamFilter,
                items: ['All', 'NEET', 'JEE Main', 'JEE Advanced'],
                onChanged: (val) {
                  _step1PyqExamFilter = val!;
                  _loadStep1PyqPapers();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_isLoadingStep1Content)
          const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
        else if (_step1PyqPapersList.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(8)),
            child: const Row(
              children: [
                Icon(Icons.info_outline, color: Color(0xFF64748B)),
                SizedBox(width: 8),
                Text('No PYQ papers found matching filters.', style: TextStyle(color: Color(0xFF64748B))),
              ],
            ),
          )
        else
          SizedBox(
            height: 220,
            child: ListView.builder(
              itemCount: _step1PyqPapersList.length,
              itemBuilder: (ctx, idx) {
                final p = _step1PyqPapersList[idx];
                final pName = p['paper_name'] ?? p['paperName'] ?? 'PYQ Paper';
                final qCount = p['question_count'] ?? p['questions'] ?? 180;
                final yr = p['year'] ?? '';
                final ex = p['exam'] ?? 'NEET';

                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const Icon(Icons.history_edu, color: Color(0xFF4F46E5)),
                    title: Text(pName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    subtitle: Text('$ex $yr • $qCount Questions', style: const TextStyle(fontSize: 11)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        OutlinedButton(
                          onPressed: () => _showStep1PaperPreviewDialog(p),
                          child: const Text('Preview', style: TextStyle(fontSize: 11)),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: () => _addPaperSourceToStep1(p, 'Existing PYQ Paper'),
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4F46E5), foregroundColor: Colors.white),
                          child: const Text('Select Paper', style: TextStyle(fontSize: 11)),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildStep1NtaPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _step1NtaSearchCtrl,
                onChanged: (_) => _loadStep1NtaPapers(),
                decoration: InputDecoration(
                  hintText: 'Search NTA question papers...',
                  prefixIcon: const Icon(Icons.search, size: 18),
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 140,
              child: _buildDropdownField(
                label: '',
                value: _step1NtaExamFilter,
                items: ['All', 'NEET', 'JEE Main'],
                onChanged: (val) {
                  _step1NtaExamFilter = val!;
                  _loadStep1NtaPapers();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_isLoadingStep1Content)
          const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
        else if (_step1NtaPapersList.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(8)),
            child: const Row(
              children: [
                Icon(Icons.info_outline, color: Color(0xFF64748B)),
                SizedBox(width: 8),
                Text('No NTA papers found matching filters.', style: TextStyle(color: Color(0xFF64748B))),
              ],
            ),
          )
        else
          SizedBox(
            height: 220,
            child: ListView.builder(
              itemCount: _step1NtaPapersList.length,
              itemBuilder: (ctx, idx) {
                final p = _step1NtaPapersList[idx];
                final pName = p['paper_name'] ?? p['paperName'] ?? 'NTA Paper';
                final qCount = p['question_count'] ?? p['questions'] ?? 180;
                final yr = p['year'] ?? '';

                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const Icon(Icons.collections_bookmark, color: Color(0xFF059669)),
                    title: Text(pName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    subtitle: Text('NTA $yr • $qCount Questions', style: const TextStyle(fontSize: 11)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        OutlinedButton(
                          onPressed: () => _showStep1PaperPreviewDialog(p),
                          child: const Text('Preview', style: TextStyle(fontSize: 11)),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: () => _addPaperSourceToStep1(p, 'Existing NTA Paper'),
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
                          child: const Text('Select Paper', style: TextStyle(fontSize: 11)),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildStep1QBankPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _step1QBankSearchCtrl,
                onChanged: (_) => _loadStep1QBankQuestions(),
                decoration: InputDecoration(
                  hintText: 'Search questions in Question Bank...',
                  prefixIcon: const Icon(Icons.search, size: 18),
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 130,
              child: _buildDropdownField(
                label: '',
                value: _step1QBankSubjectFilter,
                items: ['Physics', 'Chemistry', 'Botany', 'Zoology'],
                onChanged: (val) {
                  _step1QBankSubjectFilter = val!;
                  _loadStep1QBankQuestions();
                },
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 110,
              child: _buildDropdownField(
                label: '',
                value: _step1QBankDifficultyFilter,
                items: ['All', 'easy', 'medium', 'hard'],
                onChanged: (val) {
                  _step1QBankDifficultyFilter = val!;
                  _loadStep1QBankQuestions();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Selected: ${_selectedQBankIdsInStep1.length} / ${_step1QBankResults.length} Results',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF4F46E5)),
            ),
            Row(
              children: [
                TextButton(
                  onPressed: () {
                    setState(() {
                      for (var q in _step1QBankResults) {
                        final id = q['id']?.toString() ?? '';
                        if (id.isNotEmpty) _selectedQBankIdsInStep1.add(id);
                      }
                    });
                  },
                  child: const Text('Select All Results', style: TextStyle(fontSize: 11)),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: _selectedQBankIdsInStep1.isEmpty ? null : _addSelectedQBankQuestionsToStep1,
                  icon: const Icon(Icons.add, size: 16),
                  label: Text('Add Selected (${_selectedQBankIdsInStep1.length})'),
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4F46E5), foregroundColor: Colors.white),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_isLoadingStep1Content)
          const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
        else if (_step1QBankResults.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(8)),
            child: const Row(
              children: [
                Icon(Icons.info_outline, color: Color(0xFF64748B)),
                SizedBox(width: 8),
                Text('No questions found in Question Bank.', style: TextStyle(color: Color(0xFF64748B))),
              ],
            ),
          )
        else
          SizedBox(
            height: 220,
            child: ListView.builder(
              itemCount: _step1QBankResults.length,
              itemBuilder: (ctx, idx) {
                final q = _step1QBankResults[idx];
                final qId = q['id']?.toString() ?? '';
                final text = q['question_text'] ?? q['questionText'] ?? 'Question Text';
                final isSel = _selectedQBankIdsInStep1.contains(qId);

                return CheckboxListTile(
                  value: isSel,
                  onChanged: (val) {
                    setState(() {
                      if (val == true) {
                        _selectedQBankIdsInStep1.add(qId);
                      } else {
                        _selectedQBankIdsInStep1.remove(qId);
                      }
                    });
                  },
                  dense: true,
                  title: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  subtitle: Text('${q['subject'] ?? 'Physics'} • ${q['chapter'] ?? 'General'} • Difficulty: ${q['difficulty'] ?? 'Medium'}', style: const TextStyle(fontSize: 10)),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildStep1QSetPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _step1QSetSearchCtrl,
          onChanged: (_) => _loadStep1QuestionSets(),
          decoration: InputDecoration(
            hintText: 'Search question sets...',
            prefixIcon: const Icon(Icons.search, size: 18),
            isDense: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
        const SizedBox(height: 12),
        if (_isLoadingStep1Content)
          const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
        else if (_step1QuestionSetsList.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(8)),
            child: const Row(
              children: [
                Icon(Icons.info_outline, color: Color(0xFF64748B)),
                SizedBox(width: 8),
                Text('No Question Sets found.', style: TextStyle(color: Color(0xFF64748B))),
              ],
            ),
          )
        else
          SizedBox(
            height: 220,
            child: ListView.builder(
              itemCount: _step1QuestionSetsList.length,
              itemBuilder: (ctx, idx) {
                final s = _step1QuestionSetsList[idx];
                final sName = s['paper_name'] ?? s['name'] ?? s['title'] ?? 'Question Set';
                final qCount = s['question_count'] ?? s['questions'] ?? 50;

                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const Icon(Icons.auto_stories, color: Color(0xFFD97706)),
                    title: Text(sName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    subtitle: Text('$qCount Questions', style: const TextStyle(fontSize: 11)),
                    trailing: ElevatedButton(
                      onPressed: () => _addPaperSourceToStep1(s, 'Question Set'),
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFD97706), foregroundColor: Colors.white),
                      child: const Text('Select Set', style: TextStyle(fontSize: 11)),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Future<void> _showStep1PaperPreviewDialog(Map<String, dynamic> paperMap) async {
    final String paperId = paperMap['id']?.toString() ?? '';
    final String pName = paperMap['paper_name'] ?? paperMap['paperName'] ?? 'Paper Preview';
    final qList = await SupabaseService.fetchQuestionsForPaper(paperId, paperName: pName, forceRefresh: true);

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.preview, color: Color(0xFF4F46E5)),
              const SizedBox(width: 8),
              Expanded(child: Text('Preview: $pName', style: const TextStyle(fontSize: 16))),
            ],
          ),
          content: SizedBox(
            width: 600,
            height: 400,
            child: qList.isEmpty
                ? const Center(child: Text('No question text preview stored for this paper.'))
                : ListView.builder(
                    itemCount: qList.length,
                    itemBuilder: (c, i) {
                      final q = qList[i];
                      return ListTile(
                        leading: CircleAvatar(radius: 12, child: Text('${i + 1}', style: const TextStyle(fontSize: 10))),
                        title: Text(q['question_text'] ?? q['questionText'] ?? 'Q${i + 1}', style: const TextStyle(fontSize: 12)),
                        subtitle: Text('${q['subject'] ?? 'Physics'} • Difficulty: ${q['difficulty'] ?? 'Medium'}', style: const TextStyle(fontSize: 10)),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                _addPaperSourceToStep1(paperMap, 'Selected Paper');
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4F46E5), foregroundColor: Colors.white),
              child: const Text('Use Entire Paper'),
            ),
          ],
        );
      },
    );
  }

  void _showStep1DeduplicatedPreviewDialog() {
    final deduplicated = _allDeduplicatedQuestions;
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.cleaning_services, color: Color(0xFF16A34A)),
              const SizedBox(width: 8),
              Text('Deduplicated Questions (${deduplicated.length} Unique)', style: const TextStyle(fontSize: 16)),
            ],
          ),
          content: SizedBox(
            width: 700,
            height: 450,
            child: deduplicated.isEmpty
                ? const Center(child: Text('No sources added yet.'))
                : ListView.builder(
                    itemCount: deduplicated.length,
                    itemBuilder: (c, i) {
                      final q = deduplicated[i];
                      final rawNum = q['question_number'] ?? q['questionNumber'] ?? q['sequence_order'];
                      final int? qNum = rawNum is num ? rawNum.toInt() : int.tryParse(rawNum?.toString() ?? '');
                      return ListTile(
                        leading: CircleAvatar(radius: 12, backgroundColor: const Color(0xFFDCFCE7), child: Text('${i + 1}', style: const TextStyle(fontSize: 10, color: Color(0xFF15803D)))),
                        title: Text(q['question_text'] ?? q['questionText'] ?? 'Q${qNum ?? i + 1}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        subtitle: Text('${qNum != null ? 'Source Q#$qNum • ' : ''}${q['subject'] ?? 'Physics'} • ${q['chapter'] ?? 'General'} • Canonical ID: ${q['id'] ?? q['question_id'] ?? 'N/A'}', style: const TextStyle(fontSize: 10)),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          ],
        );
      },
    );
  }

  // ==========================================
  // HELPER REUSABLE WIDGETS
  // ==========================================
  Widget _buildCardContainer({required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.02),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 20),
          child,
        ],
      ),
    );
  }

  Widget _buildFieldLabel(String label) {
    final bool isRequired = label.contains('*');
    if (!isRequired) {
      return Text(
        label,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Color(0xFF334155),
        ),
      );
    }

    final String textWithoutAsterisk = label.replaceAll('*', '').trim();
    return RichText(
      text: TextSpan(
        children: [
          TextSpan(
            text: textWithoutAsterisk,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF334155),
            ),
          ),
          const TextSpan(
            text: ' *',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: Color(0xFFEF4444),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel(label),
        const SizedBox(height: 6),
        SizedBox(
          height: 42,
          child: TextField(
            controller: controller,
            keyboardType: keyboardType,
            style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A), fontWeight: FontWeight.w500),
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: const BorderSide(color: Color(0xFF4F46E5), width: 1.5),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdownField({
    required String label,
    required String? value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    String? hintText,
  }) {
    final String displayValue = value ?? hintText ?? items.first;
    final bool isHintSelected = (value == null && hintText != null) || displayValue == hintText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel(label),
        const SizedBox(height: 6),
        SizedBox(
          height: 42,
          child: DropdownButtonFormField<String>(
            value: items.contains(displayValue) ? displayValue : items.first,
            menuMaxHeight: 320,
            icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF64748B), size: 20),
            style: TextStyle(
              fontSize: 13,
              color: isHintSelected ? const Color(0xFF94A3B8) : const Color(0xFF0F172A),
              fontWeight: isHintSelected ? FontWeight.normal : FontWeight.w500,
            ),
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: const BorderSide(color: Color(0xFF4F46E5), width: 1.5),
              ),
            ),
            items: items.map((item) {
              return DropdownMenuItem<String>(
                value: item,
                child: Text(
                  item,
                  style: TextStyle(
                    color: (item == hintText) ? const Color(0xFF94A3B8) : const Color(0xFF0F172A),
                  ),
                ),
              );
            }).toList(),
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  Widget _buildCheckboxItem(String title, bool value, ValueChanged<bool?> onChanged) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 20,
          height: 20,
          child: Checkbox(
            value: value,
            activeColor: const Color(0xFF4F46E5),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
            onChanged: onChanged,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1E293B),
          ),
        ),
      ],
    );
  }

  Widget _buildRadioButton({
    required String title,
    required String value,
    required String groupValue,
    required ValueChanged<String?> onChanged,
  }) {
    final bool selected = value == groupValue;
    return InkWell(
      onTap: () => onChanged(value),
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Radio<String>(
              value: value,
              groupValue: groupValue,
              activeColor: const Color(0xFF4F46E5),
              onChanged: onChanged,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                color: selected ? const Color(0xFF0F172A) : const Color(0xFF475569),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResponsiveGrid({
    required BoxConstraints constraints,
    required int columns,
    required List<Widget> children,
  }) {
    if (constraints.maxWidth > 900) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children.map((w) => Expanded(child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: w,
        ))).toList(),
      );
    } else {
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: children.map((w) => SizedBox(width: (constraints.maxWidth - 24) / 2, child: w)).toList(),
      );
    }
  }
}

// Custom Painter for Stepper Dashed Line
class DashedLinePainter extends CustomPainter {
  final Color color;
  DashedLinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    double dashWidth = 4, dashSpace = 4, startX = 0;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    while (startX < size.width) {
      canvas.drawLine(Offset(startX, 0), Offset(startX + dashWidth, 0), paint);
      startX += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}
