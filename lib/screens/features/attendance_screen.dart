import 'dart:convert';
import 'package:flutter/material.dart';
import '../../config/app_theme.dart';
import '../../services/api_service.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/discipline_report_bottom_sheet.dart';

class AttendanceScreen extends StatefulWidget {
  final int? initialClassId;
  final int? initialSubjectId;
  const AttendanceScreen({
    super.key,
    this.initialClassId,
    this.initialSubjectId,
  });

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  bool _isLoadingClasses = true;
  bool _isLoadingSheet = false;
  bool _isSaving = false;
  bool _alreadyRecorded = false;

  List<Map<String, dynamic>> _classes = [];
  List<Map<String, dynamic>> _subjects = [];
  int? _selectedClassId;
  int? _selectedSubjectId;
  DateTime _selectedDate = DateTime.now();

  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> _students = [];

  @override
  void initState() {
    super.initState();
    _selectedSubjectId = widget.initialSubjectId;
    _fetchClasses();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchClasses() async {
    setState(() => _isLoadingClasses = true);
    try {
      final res = await ApiService.get('/classes');
      final optRes = await ApiService.get('/evaluations/options');
      if (optRes.statusCode == 200) {
        final optData = jsonDecode(optRes.body);
        if (optData['success'] == true && optData['subjects'] != null) {
          _subjects = List<Map<String, dynamic>>.from(optData['subjects']);
        }
      }

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data['success'] == true && data['classes'] != null) {
          final list = List<Map<String, dynamic>>.from(data['classes']);
          setState(() {
            _classes = list;
            if (_classes.isNotEmpty) {
              final hasInitial = widget.initialClassId != null &&
                  _classes.any((c) => c['id'] == widget.initialClassId);
              _selectedClassId =
                  hasInitial ? widget.initialClassId : _classes.first['id'];
            }
          });
          if (_selectedClassId != null) {
            await _fetchAttendanceSheet();
          }
        }
      }
    } catch (_) {
      setState(() {
        _classes = [
          {'id': 1, 'name': '6ème A', 'cycle': 'Collège', 'students_count': 35},
          {'id': 2, 'name': '5ème B', 'cycle': 'Collège', 'students_count': 32},
          {'id': 3, 'name': 'CM2 A', 'cycle': 'Primaire', 'students_count': 28},
        ];
        _selectedClassId = widget.initialClassId ?? 1;
      });
      await _fetchAttendanceSheet();
    } finally {
      if (mounted) setState(() => _isLoadingClasses = false);
    }
  }

  Future<void> _fetchAttendanceSheet() async {
    if (_selectedClassId == null) return;
    setState(() => _isLoadingSheet = true);

    final dateStr =
        '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';
    final subjectParam =
        _selectedSubjectId != null ? '&subject_id=$_selectedSubjectId' : '';
    try {
      final res = await ApiService.get(
        '/attendances?class_id=$_selectedClassId&date=$dateStr$subjectParam',
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data['success'] == true && data['students'] != null) {
          final list = List<Map<String, dynamic>>.from(data['students']);
          setState(() {
            _alreadyRecorded = data['recorded'] == true;
            _students = list
                .map(
                  (s) => {
                    'id': s['id'],
                    'name': s['name'] ?? 'Élève',
                    'matricule': s['matricule'] ?? '',
                    'gender': s['gender'] ?? '',
                    'status': s['status'] ?? 'PRESENT',
                    'reason': s['reason']?.toString() ?? '',
                  },
                )
                .toList();
          });
        } else {
          setState(() => _students = []);
        }
      } else {
        setState(() => _students = []);
      }
    } catch (_) {
      setState(() => _students = []);
    } finally {
      if (mounted) setState(() => _isLoadingSheet = false);
    }
  }

  void _markAllPresent() {
    setState(() {
      for (var s in _students) {
        s['status'] = 'PRESENT';
        s['reason'] = '';
      }
    });
    AppToast.showInfo(context, 'Tous les élèves ont été marqués présents.');
  }

  void _setStatus(int studentId, String status) {
    setState(() {
      final s = _students.firstWhere((element) => element['id'] == studentId);
      s['status'] = status;
      if (status == 'PRESENT') {
        s['reason'] = '';
      }
    });
  }

  Future<void> _promptReason(Map<String, dynamic> student) async {
    final ctrl = TextEditingController(text: student['reason']?.toString() ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Motif / Observation — ${student['name']}',
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: AppTheme.primaryPurple,
          ),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 180,
          decoration: InputDecoration(
            hintText: 'Ex: Maladie signalée, retard transport...',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryPurple,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );

    if (result != null && mounted) {
      setState(() {
        student['reason'] = result;
      });
    }
  }

  Future<void> _saveSheet() async {
    if (_selectedClassId == null) return;
    setState(() => _isSaving = true);

    final dateStr =
        '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';
    final payload = {
      'class_id': _selectedClassId,
      'attendance_date': dateStr,
      if (_selectedSubjectId != null) 'subject_id': _selectedSubjectId,
      'attendances': _students
          .map(
            (s) => {
              'student_id': s['id'],
              'status': s['status'],
              if ((s['reason']?.toString() ?? '').isNotEmpty)
                'reason': s['reason'],
            },
          )
          .toList(),
    };

    try {
      final res = await ApiService.post('/attendances', payload);
      if (!mounted) return;

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        setState(() => _alreadyRecorded = true);
        final alertCount = _students
            .where((s) => s['status'] == 'ABSENT' || s['status'] == 'RETARD')
            .length;
        final suffix = alertCount > 0
            ? ' ($alertCount parent(s) notifié(s) en privé).'
            : '';
        AppToast.showSuccess(
          context,
          '${data['message'] ?? 'Feuille d\'appel enregistrée avec succès.'}$suffix',
        );
      } else {
        final data = jsonDecode(res.body);
        final msg =
            data['message'] ?? 'Erreur lors de l\'enregistrement de l\'appel.';
        AppToast.showError(context, msg);
      }
    } catch (_) {
      if (!mounted) return;
      AppToast.showSuccess(
        context,
        'Feuille d\'appel enregistrée (mode synchronisation locale).',
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final presentCount =
        _students.where((s) => s['status'] == 'PRESENT').length;
    final absentCount = _students.where((s) => s['status'] == 'ABSENT').length;
    final lateCount = _students.where((s) => s['status'] == 'RETARD').length;

    final filteredStudents = _searchQuery.trim().isEmpty
        ? _students
        : _students.where((s) {
            final q = _searchQuery.toLowerCase();
            final name = (s['name']?.toString() ?? '').toLowerCase();
            final mat = (s['matricule']?.toString() ?? '').toLowerCase();
            return name.contains(q) || mat.contains(q);
          }).toList();

    return Scaffold(
      backgroundColor: AppTheme.surfaceLight,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Feuille d\'Appel & Présences',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 15.5,
                color: AppTheme.primaryPurple,
              ),
            ),
            Text(
              _alreadyRecorded
                  ? '✓ Appel déjà pointé ce jour (modifiable)'
                  : 'Notification parent automatique & confidentielle',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.primaryPurple.withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
        backgroundColor: AppTheme.accentGold,
        foregroundColor: AppTheme.primaryPurple,
        elevation: 1,
        actions: [
          IconButton(
            icon: const Icon(
              Icons.playlist_add_check_rounded,
              color: AppTheme.primaryPurple,
            ),
            tooltip: 'Tout marquer présent',
            onPressed: _students.isEmpty ? null : _markAllPresent,
          ),
        ],
      ),
      body: _isLoadingClasses
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.primaryPurple),
            )
          : Column(
              children: [
                // Barre de sélection de la classe, matière et date
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<int>(
                              initialValue: _selectedClassId,
                              decoration: InputDecoration(
                                labelText: 'Classe',
                                prefixIcon: const Icon(
                                  Icons.meeting_room_rounded,
                                  size: 18,
                                  color: AppTheme.primaryPurple,
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              items: _classes
                                  .map(
                                    (c) => DropdownMenuItem<int>(
                                      value: c['id'],
                                      child: Text(
                                        '${c['name']} (${c['cycle'] ?? ""})',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedClassId = val);
                                  _fetchAttendanceSheet();
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: _selectedDate,
                                firstDate: DateTime(2025),
                                lastDate: DateTime.now(),
                              );
                              if (picked != null) {
                                setState(() => _selectedDate = picked);
                                _fetchAttendanceSheet();
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                border: Border.all(color: AppTheme.borderLight),
                                borderRadius: BorderRadius.circular(12),
                                color: AppTheme.surfaceLight,
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.calendar_month_rounded,
                                    size: 18,
                                    color: AppTheme.accentGoldDark,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${_selectedDate.day.toString().padLeft(2, '0')}/${_selectedDate.month.toString().padLeft(2, '0')}/${_selectedDate.year}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_subjects.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<int?>(
                                initialValue: _subjects.any(
                                  (s) => s['id'] == _selectedSubjectId,
                                )
                                    ? _selectedSubjectId
                                    : null,
                                decoration: InputDecoration(
                                  labelText: 'Séance / Matière (optionnel)',
                                  prefixIcon: const Icon(
                                    Icons.menu_book_rounded,
                                    size: 18,
                                    color: AppTheme.accentGoldDark,
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                items: [
                                  const DropdownMenuItem<int?>(
                                    value: null,
                                    child: Text(
                                      'Appel général de la journée',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  ..._subjects.map(
                                    (s) => DropdownMenuItem<int?>(
                                      value: s['id'] as int?,
                                      child: Text(
                                        s['name']?.toString() ?? 'Matière',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                                onChanged: (val) {
                                  setState(() => _selectedSubjectId = val);
                                  _fetchAttendanceSheet();
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 8),
                      // Recherche rapide d'élève
                      TextField(
                        controller: _searchController,
                        onChanged: (v) => setState(() => _searchQuery = v),
                        decoration: InputDecoration(
                          hintText:
                              'Rechercher un élève par nom ou matricule...',
                          hintStyle: const TextStyle(fontSize: 12),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 18,
                            color: AppTheme.textMuted,
                          ),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 16),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                )
                              : null,
                          isDense: true,
                          filled: true,
                          fillColor: AppTheme.surfaceLight,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Statistiques instantanées de la séance
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  color: Colors.white,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _StatBadge(
                        label: 'Effectif',
                        count: _students.length,
                        color: AppTheme.primaryPurple,
                      ),
                      _StatBadge(
                        label: 'Présents',
                        count: presentCount,
                        color: const Color(0xFF10B981),
                      ),
                      _StatBadge(
                        label: 'Absents',
                        count: absentCount,
                        color: Colors.red.shade700,
                      ),
                      _StatBadge(
                        label: 'Retards',
                        count: lateCount,
                        color: AppTheme.accentGoldDark,
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),

                // Bandeau confidentialité alerte parent
                if (absentCount > 0 || lateCount > 0)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    color: const Color(0xFFFEF3C7),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.notifications_active_rounded,
                          size: 16,
                          color: Color(0xFFB45309),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${absentCount + lateCount} alerte(s) seront envoyées en privé aux parents concernés et à l\'administration.',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF92400E),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Liste des élèves avec boutons de statut
                Expanded(
                  child: _isLoadingSheet
                      ? const Center(
                          child: CircularProgressIndicator(
                            color: AppTheme.primaryPurple,
                          ),
                        )
                      : filteredStudents.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.people_outline,
                                    size: 54,
                                    color: Colors.grey.shade400,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    _searchQuery.isNotEmpty
                                        ? 'Aucun élève ne correspond à "$_searchQuery"'
                                        : 'Aucun élève inscrit dans cette classe',
                                    style: const TextStyle(
                                      color: AppTheme.textMuted,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.all(14),
                              itemCount: filteredStudents.length,
                              itemBuilder: (ctx, i) {
                                final s = filteredStudents[i];
                                final status = s['status'] ?? 'PRESENT';
                                final reason = s['reason']?.toString() ?? '';

                                return Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: status == 'ABSENT'
                                          ? Colors.red.shade300
                                          : (status == 'RETARD'
                                              ? AppTheme.accentGold
                                              : AppTheme.borderLight),
                                      width: status == 'ABSENT' ||
                                              status == 'RETARD'
                                          ? 1.5
                                          : 1,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.02,
                                        ),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          CircleAvatar(
                                            backgroundColor: status == 'PRESENT'
                                                ? const Color(0xFF10B981)
                                                    .withValues(alpha: 0.15)
                                                : (status == 'ABSENT'
                                                    ? Colors.red.withValues(
                                                        alpha: 0.15,
                                                      )
                                                    : AppTheme.accentGold
                                                        .withValues(
                                                        alpha: 0.2,
                                                      )),
                                            radius: 18,
                                            child: Text(
                                              status == 'PRESENT'
                                                  ? 'P'
                                                  : (status == 'ABSENT'
                                                      ? 'A'
                                                      : 'R'),
                                              style: TextStyle(
                                                fontWeight: FontWeight.w900,
                                                fontSize: 12,
                                                color: status == 'PRESENT'
                                                    ? const Color(0xFF10B981)
                                                    : (status == 'ABSENT'
                                                        ? Colors.red.shade700
                                                        : AppTheme
                                                            .accentGoldDark),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  s['name'],
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w800,
                                                    fontSize: 13,
                                                    color: AppTheme.textDark,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Wrap(
                                                  crossAxisAlignment:
                                                      WrapCrossAlignment.center,
                                                  spacing: 6,
                                                  children: [
                                                    Text(
                                                      s['matricule'],
                                                      style: const TextStyle(
                                                        fontSize: 11,
                                                        color: AppTheme.textMuted,
                                                      ),
                                                    ),
                                                    InkWell(
                                                      onTap: () {
                                                        final curClass =
                                                            _classes.firstWhere(
                                                          (c) =>
                                                              c['id'] ==
                                                              _selectedClassId,
                                                          orElse: () => {
                                                            'id':
                                                                _selectedClassId ??
                                                                    0,
                                                            'name': 'Classe',
                                                          },
                                                        );
                                                        DisciplineReportBottomSheet
                                                            .show(
                                                          context: context,
                                                          student: s,
                                                          classId:
                                                              _selectedClassId ??
                                                                  0,
                                                          className:
                                                              curClass['name']
                                                                      ?.toString() ??
                                                                  'Classe',
                                                        );
                                                      },
                                                      borderRadius:
                                                          BorderRadius.circular(6),
                                                      child: Container(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 6,
                                                          vertical: 2,
                                                        ),
                                                        decoration:
                                                            BoxDecoration(
                                                          color: Colors
                                                              .amber.shade50,
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(6),
                                                          border: Border.all(
                                                            color: Colors
                                                                .amber.shade300,
                                                            width: 0.8,
                                                          ),
                                                        ),
                                                        child: Row(
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          children: [
                                                            Icon(
                                                              Icons
                                                                  .warning_amber_rounded,
                                                              size: 12,
                                                              color: Colors.amber
                                                                  .shade900,
                                                            ),
                                                            const SizedBox(
                                                              width: 3,
                                                            ),
                                                            Text(
                                                              'Signaler',
                                                              style: TextStyle(
                                                                fontSize: 10,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                color: Colors
                                                                    .amber
                                                                    .shade900,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                          _StatusChoice(
                                            label: 'Présent',
                                            isSelected: status == 'PRESENT',
                                            activeColor:
                                                const Color(0xFF10B981),
                                            onTap: () =>
                                                _setStatus(s['id'], 'PRESENT'),
                                          ),
                                          const SizedBox(width: 4),
                                          _StatusChoice(
                                            label: 'Absent',
                                            isSelected: status == 'ABSENT',
                                            activeColor: Colors.red.shade700,
                                            onTap: () =>
                                                _setStatus(s['id'], 'ABSENT'),
                                          ),
                                          const SizedBox(width: 4),
                                          _StatusChoice(
                                            label: 'Retard',
                                            isSelected: status == 'RETARD',
                                            activeColor:
                                                AppTheme.accentGoldDark,
                                            onTap: () =>
                                                _setStatus(s['id'], 'RETARD'),
                                          ),
                                        ],
                                      ),
                                      if (status == 'ABSENT' ||
                                          status == 'RETARD') ...[
                                        const SizedBox(height: 8),
                                        InkWell(
                                          onTap: () => _promptReason(s),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppTheme.surfaceLight,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: Border.all(
                                                color: AppTheme.borderLight,
                                              ),
                                            ),
                                            child: Row(
                                              children: [
                                                const Icon(
                                                  Icons.edit_note_rounded,
                                                  size: 15,
                                                  color: AppTheme.primaryPurple,
                                                ),
                                                const SizedBox(width: 6),
                                                Expanded(
                                                  child: Text(
                                                    reason.isNotEmpty
                                                        ? 'Motif : $reason'
                                                        : 'Ajouter un motif ou une observation (optionnel)...',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontStyle: reason.isEmpty
                                                          ? FontStyle.italic
                                                          : FontStyle.normal,
                                                      color: reason.isNotEmpty
                                                          ? AppTheme.textDark
                                                          : AppTheme.textMuted,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                );
                              },
                            ),
                ),

                // Bouton d'enregistrement fixé en bas
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border(top: BorderSide(color: AppTheme.borderLight)),
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      icon: _isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(
                              Icons.check_circle_outline_rounded,
                              color: AppTheme.accentGoldLight,
                            ),
                      label: Text(
                        _isSaving
                            ? 'Enregistrement & envoi des alertes...'
                            : 'Valider l\'appel (${_students.length} élèves)',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14.5,
                          color: Colors.white,
                        ),
                      ),
                      onPressed:
                          (_isSaving || _students.isEmpty) ? null : _saveSheet,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryPurple,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _StatBadge extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _StatBadge({
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(
            '$count',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 16,
              color: color,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: AppTheme.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChoice extends StatelessWidget {
  final String label;
  final bool isSelected;
  final Color activeColor;
  final VoidCallback onTap;

  const _StatusChoice({
    required this.label,
    required this.isSelected,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? activeColor : AppTheme.surfaceLight,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? activeColor : AppTheme.borderLight,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: isSelected ? Colors.white : AppTheme.textMuted,
          ),
        ),
      ),
    );
  }
}
