import 'dart:convert';
import 'package:flutter/material.dart';
import '../../config/app_theme.dart';
import '../../services/api_service.dart';
import '../../widgets/app_toast.dart';

class EvaluationDetailsScreen extends StatefulWidget {
  final int evaluationId;
  final String? initialTitle;
  final String? initialType;
  final String? initialClassName;
  final String? initialSubjectName;

  const EvaluationDetailsScreen({
    super.key,
    required this.evaluationId,
    this.initialTitle,
    this.initialType,
    this.initialClassName,
    this.initialSubjectName,
  });

  @override
  State<EvaluationDetailsScreen> createState() =>
      _EvaluationDetailsScreenState();
}

class _EvaluationDetailsScreenState extends State<EvaluationDetailsScreen> {
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isEditMode = false;

  Map<String, dynamic>? _evaluation;
  List<Map<String, dynamic>> _students = [];
  final Map<int, TextEditingController> _scoreControllers = {};
  final Map<int, bool> _absentMap = {};
  final Map<int, TextEditingController> _commentControllers = {};

  String _searchQuery = '';
  String _filter = 'ALL'; // 'ALL', 'GRADED', 'ABSENT'

  @override
  void initState() {
    super.initState();
    _fetchDetails();
  }

  @override
  void dispose() {
    for (var c in _scoreControllers.values) {
      c.dispose();
    }
    for (var c in _commentControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _fetchDetails() async {
    setState(() => _isLoading = true);
    try {
      final res = await ApiService.get('/evaluations/${widget.evaluationId}');
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data['success'] == true && data['evaluation'] != null) {
          final ev = Map<String, dynamic>.from(data['evaluation']);
          final studentsList = List<Map<String, dynamic>>.from(
            ev['students'] ?? [],
          );

          _initControllers(studentsList);

          if (mounted) {
            setState(() {
              _evaluation = ev;
              _students = studentsList;
              _isLoading = false;
            });
          }
          return;
        }
      }
    } catch (_) {}

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  void _initControllers(List<Map<String, dynamic>> list) {
    for (var c in _scoreControllers.values) {
      c.dispose();
    }
    for (var c in _commentControllers.values) {
      c.dispose();
    }
    _scoreControllers.clear();
    _commentControllers.clear();
    _absentMap.clear();

    for (var s in list) {
      final int sId = s['student_id'] as int;
      _scoreControllers[sId] = TextEditingController(
        text: s['score'] != null ? s['score'].toString() : '',
      );
      _commentControllers[sId] = TextEditingController(
        text: s['comment']?.toString() ?? '',
      );
      _absentMap[sId] = s['is_absent'] == true;
    }
  }

  Future<void> _saveChanges() async {
    setState(() => _isSaving = true);
    try {
      final payload = {
        'grades': _students.map((s) {
          final int sId = s['student_id'] as int;
          final bool isAbsent = _absentMap[sId] == true;
          final String scoreText =
              _scoreControllers[sId]?.text.trim().replaceAll(',', '.') ?? '';
          final num? parsedScore = !isAbsent && scoreText.isNotEmpty
              ? num.tryParse(scoreText)
              : null;

          return {
            'student_id': sId,
            'score': parsedScore,
            'is_absent': isAbsent,
            'comment': _commentControllers[sId]?.text.trim() ?? '',
          };
        }).toList(),
      };

      final res = await ApiService.post(
        '/evaluations/${widget.evaluationId}/grades',
        payload,
      );
      if (res.statusCode == 200) {
        if (mounted) {
          AppToast.showSuccess(context, 'Notes mises à jour avec succès.');
          setState(() {
            _isEditMode = false;
          });
          await _fetchDetails();
        }
        return;
      }
    } catch (_) {}

    if (mounted) {
      setState(() => _isSaving = false);
      AppToast.showError(
        context,
        'Erreur lors de l\'enregistrement des notes.',
      );
    }
  }

  List<Map<String, dynamic>> get _filteredStudents {
    return _students.where((s) {
      final name = (s['name'] ?? '').toString().toLowerCase();
      final matricule = (s['matricule'] ?? '').toString().toLowerCase();
      final query = _searchQuery.toLowerCase();

      final matchesQuery =
          query.isEmpty || name.contains(query) || matricule.contains(query);
      if (!matchesQuery) return false;

      final bool isAbsent = _isEditMode
          ? (_absentMap[s['student_id']] == true)
          : (s['is_absent'] == true);
      final hasScore = _isEditMode
          ? (_scoreControllers[s['student_id']]?.text.trim().isNotEmpty ??
                false)
          : (s['score'] != null);

      if (_filter == 'GRADED') return hasScore && !isAbsent;
      if (_filter == 'ABSENT') return isAbsent;
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final title = _evaluation?['title'] ?? widget.initialTitle ?? 'Évaluation';
    final type = _evaluation?['type'] ?? widget.initialType ?? 'DEVOIR';
    final className =
        _evaluation?['class_name'] ?? widget.initialClassName ?? 'Classe';
    final subjectName =
        _evaluation?['subject_name'] ?? widget.initialSubjectName ?? 'Matière';
    final periodName = _evaluation?['period_name'] ?? 'Période';
    final date = _evaluation?['date'] ?? '';
    final maxScore = (_evaluation?['max_score'] as num?)?.toDouble() ?? 20.0;
    final stats = _evaluation?['stats'] as Map<String, dynamic>?;

    final double? classAvg = (stats?['class_average'] as num?)?.toDouble();
    final int gradedCount = (stats?['graded_count'] as num?)?.toInt() ?? 0;
    final int totalStudents =
        (stats?['total_students'] as num?)?.toInt() ?? _students.length;
    final int absentCount = (stats?['absent_count'] as num?)?.toInt() ?? 0;
    final double? minScore = (stats?['min_score'] as num?)?.toDouble();
    final double? maxScoreObtained = (stats?['max_score'] as num?)?.toDouble();

    return Scaffold(
      backgroundColor: AppTheme.surfaceLight,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _isEditMode ? 'Modifier les notes' : 'Détail de l\'évaluation',
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 16,
                color: AppTheme.primaryPurple,
              ),
            ),
            Text(
              '$className • $subjectName',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppTheme.primaryPurple,
              ),
            ),
          ],
        ),
        backgroundColor: AppTheme.accentGold,
        foregroundColor: AppTheme.primaryPurple,
        elevation: 1,
        actions: [
          if (!_isLoading)
            IconButton(
              tooltip: _isEditMode ? 'Annuler' : 'Modifier les notes',
              icon: Icon(
                _isEditMode ? Icons.close_rounded : Icons.edit_note_rounded,
              ),
              onPressed: () {
                setState(() {
                  _isEditMode = !_isEditMode;
                  if (!_isEditMode) {
                    _initControllers(_students);
                  }
                });
              },
            ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.primaryPurple),
            )
          : RefreshIndicator(
              color: AppTheme.primaryPurple,
              onRefresh: _fetchDetails,
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                children: [
                  // 1. CARTE EN-TÊTE ÉVALUATION
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppTheme.borderLight),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: type == 'COMPOSITION'
                                    ? const Color(0xFFFEF3C7)
                                    : const Color(0xFFF3E8FF),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                type == 'COMPOSITION' ? 'COMPOSITION' : type,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                  color: type == 'COMPOSITION'
                                      ? const Color(0xFF92400E)
                                      : AppTheme.primaryPurple,
                                ),
                              ),
                            ),
                            const Spacer(),
                            if (date.isNotEmpty)
                              Row(
                                children: [
                                  const Icon(
                                    Icons.calendar_today_rounded,
                                    size: 13,
                                    color: AppTheme.textMuted,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    date,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color: AppTheme.textDark,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$className • $subjectName • $periodName',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textMuted,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Divider(height: 1, color: AppTheme.borderLight),
                        const SizedBox(height: 12),

                        // KPIs STATISTIQUES
                        Row(
                          children: [
                            Expanded(
                              child: _buildKpiBox(
                                label: 'Moy. Classe',
                                value: classAvg != null
                                    ? '${classAvg.toStringAsFixed(1)}/${maxScore.toInt()}'
                                    : '-/${maxScore.toInt()}',
                                color: classAvg != null && classAvg >= (maxScore / 2)
                                    ? const Color(0xFF059669)
                                    : const Color(0xFFD97706),
                                bgColor: classAvg != null && classAvg >= (maxScore / 2)
                                    ? const Color(0xFFD1FAE5)
                                    : const Color(0xFFFEF3C7),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _buildKpiBox(
                                label: 'Notés',
                                value: '$gradedCount / $totalStudents',
                                color: AppTheme.primaryPurple,
                                bgColor: const Color(0xFFF3E8FF),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _buildKpiBox(
                                label: 'Max / Min',
                                value:
                                    maxScoreObtained != null && minScore != null
                                    ? '${maxScoreObtained.toStringAsFixed(1)} / ${minScore.toStringAsFixed(1)}'
                                    : '- / -',
                                color: const Color(0xFF2563EB),
                                bgColor: const Color(0xFFDBEAFE),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _buildKpiBox(
                                label: 'Absents',
                                value: '$absentCount',
                                color: absentCount > 0
                                    ? const Color(0xFFDC2626)
                                    : AppTheme.textMuted,
                                bgColor: absentCount > 0
                                    ? const Color(0xFFFEE2E2)
                                    : const Color(0xFFF1F5F9),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // 2. BARRE DE RECHERCHE ET FILTRES
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          onChanged: (val) =>
                              setState(() => _searchQuery = val),
                          decoration: InputDecoration(
                            hintText: 'Rechercher un élève...',
                            hintStyle: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted,
                            ),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              size: 18,
                              color: AppTheme.primaryPurple,
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppTheme.borderLight,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppTheme.borderLight,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // FILTRE RAPIDE
                  Row(
                    children: [
                      _buildFilterChip('ALL', 'Tous ($totalStudents)'),
                      const SizedBox(width: 6),
                      _buildFilterChip('GRADED', 'Notés ($gradedCount)'),
                      const SizedBox(width: 6),
                      _buildFilterChip('ABSENT', 'Absents ($absentCount)'),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // BANDEAU D'INFORMATION DU MODE ÉDITION
                  if (_isEditMode)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFFCD34D)),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 18,
                            color: Color(0xFFB45309),
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Mode modification actif : saisissez ou corrigez les notes, puis cliquez sur "Enregistrer les modifications".',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF92400E),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // 3. LISTE NOMINATIVE DES ÉLÈVES (ORDRE ALPHABÉTIQUE STRICT)
                  if (_filteredStudents.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(28),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppTheme.borderLight),
                      ),
                      child: const Text(
                        'Aucun élève ne correspond au filtre.',
                        style: TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  else
                    ..._filteredStudents.asMap().entries.map((entry) {
                      final int index = entry.key + 1;
                      final s = entry.value;
                      final int sId = s['student_id'] as int;

                      return _buildStudentTile(index, s, sId, maxScore);
                    }),

                  const SizedBox(height: 80),
                ],
              ),
            ),
      bottomNavigationBar: _isEditMode
          ? SafeArea(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: const Border(
                    top: BorderSide(color: AppTheme.borderLight),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, -3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isSaving
                            ? null
                            : () {
                                setState(() {
                                  _isEditMode = false;
                                  _initControllers(_students);
                                });
                              },
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Annuler',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        onPressed: _isSaving ? null : _saveChanges,
                        icon: _isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.check_rounded, size: 18),
                        label: Text(
                          _isSaving
                              ? 'Enregistrement...'
                              : 'Enregistrer les notes',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 14,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryPurple,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildKpiBox({
    required String label,
    required String value,
    required Color color,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
              color: color,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.textMuted,
            ),
            maxLines: 1,
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String key, String label) {
    final bool isSelected = _filter == key;
    return InkWell(
      onTap: () => setState(() => _filter = key),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primaryPurple : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppTheme.primaryPurple : AppTheme.borderLight,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: isSelected ? Colors.white : AppTheme.textDark,
          ),
        ),
      ),
    );
  }

  Widget _buildStudentTile(
    int index,
    Map<String, dynamic> s,
    int sId,
    double maxScore,
  ) {
    final String name = s['name']?.toString() ?? 'Élève';
    final String matricule = s['matricule']?.toString() ?? '';
    final String gender = s['gender']?.toString() ?? '';
    final double? score = (s['score'] as num?)?.toDouble();
    final bool isAbsent = _isEditMode
        ? (_absentMap[sId] == true)
        : (s['is_absent'] == true);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Row(
        children: [
          // Index & Avatar
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: gender == 'F'
                  ? const Color(0xFFFCE7F3)
                  : const Color(0xFFE0E7FF),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$index',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 12,
                color: gender == 'F'
                    ? const Color(0xFFBE185D)
                    : const Color(0xFF3730A3),
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Informations élève
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13.5,
                    color: AppTheme.textDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  matricule,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textMuted,
                  ),
                ),
                if (!_isEditMode &&
                    s['comment'] != null &&
                    s['comment'].toString().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    '« ${s['comment']} »',
                    style: const TextStyle(
                      fontSize: 11,
                      fontStyle: FontStyle.italic,
                      color: Color(0xFF0369A1),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(width: 8),

          // Note ou champ d'édition
          if (!_isEditMode) ...[
            if (isAbsent)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'ABSENT',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFFDC2626),
                  ),
                ),
              )
            else if (score != null)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: score >= (maxScore / 2)
                      ? const Color(0xFFD1FAE5)
                      : const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${score.toStringAsFixed(score.truncateToDouble() == score ? 1 : 2)} / ${maxScore.toInt()}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: score >= (maxScore / 2)
                        ? const Color(0xFF065F46)
                        : const Color(0xFF92400E),
                  ),
                ),
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '- / ${maxScore.toInt()}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textMuted,
                  ),
                ),
              ),
          ] else ...[
            // Mode Édition
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: isAbsent ? 'Marquer présent' : 'Marquer absent',
                  icon: Icon(
                    isAbsent
                        ? Icons.event_busy_rounded
                        : Icons.person_off_outlined,
                    size: 20,
                    color: isAbsent
                        ? const Color(0xFFDC2626)
                        : AppTheme.textMuted,
                  ),
                  onPressed: () {
                    setState(() {
                      _absentMap[sId] = !isAbsent;
                      if (!isAbsent) {
                        _scoreControllers[sId]?.clear();
                      }
                    });
                  },
                ),
                SizedBox(
                  width: 65,
                  child: TextField(
                    controller: _scoreControllers[sId],
                    enabled: !isAbsent,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 13.5,
                      color: isAbsent
                          ? AppTheme.textMuted
                          : AppTheme.primaryPurple,
                    ),
                    decoration: InputDecoration(
                      hintText: isAbsent ? 'ABS' : 'Note',
                      filled: true,
                      fillColor: isAbsent
                          ? const Color(0xFFF1F5F9)
                          : Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 8,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(
                          color: isAbsent
                              ? Colors.transparent
                              : AppTheme.borderLight,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
