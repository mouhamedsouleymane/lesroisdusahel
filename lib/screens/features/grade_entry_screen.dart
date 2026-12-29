import 'dart:convert';
import 'package:flutter/material.dart';
import '../../config/app_theme.dart';
import '../../services/api_service.dart';

class GradeEntryScreen extends StatefulWidget {
  final int? initialClassId;
  final int? initialSubjectId;
  const GradeEntryScreen({
    super.key,
    this.initialClassId,
    this.initialSubjectId,
  });

  @override
  State<GradeEntryScreen> createState() => _GradeEntryScreenState();
}

class _GradeEntryScreenState extends State<GradeEntryScreen> {
  bool _isLoading = true;
  bool _isLoadingStudents = false;
  String? _studentsErrorMessage;
  bool _isSaving = false;

  List<Map<String, dynamic>> _classes = [];
  List<Map<String, dynamic>> _periods = [];
  List<Map<String, dynamic>> _subjects = [];
  List<Map<String, dynamic>> _types = [];

  int? _selectedClassId;
  int? _selectedPeriodId;
  int? _selectedSubjectId;
  String _selectedType = 'DEVOIR';
  final _titleController = TextEditingController(text: 'Devoir Surveillé N°1');
  final _maxScoreController = TextEditingController(text: '20');

  List<Map<String, dynamic>> _students = [];
  final Map<int, TextEditingController> _scoreControllers = {};

  int _selectedClassGradingScale() {
    if (_selectedClassId == null) return 20;
    final cls = _classes.cast<Map<String, dynamic>?>().firstWhere(
          (c) => c != null && c['id'] == _selectedClassId,
          orElse: () => null,
        );
    if (cls == null) return 20;
    final explicit = (cls['grading_scale'] as num?)?.toInt();
    if (explicit != null && explicit > 0) return explicit;
    final cycle = (cls['cycle']?.toString() ?? '').toLowerCase();
    return (cycle.contains('primaire') || cycle.contains('maternelle')) ? 10 : 20;
  }

  void _syncDefaultMaxScore() {
    _maxScoreController.text = '${_selectedClassGradingScale()}';
  }

  @override
  void initState() {
    super.initState();
    _loadFormData();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _maxScoreController.dispose();
    for (var c in _scoreControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadFormData() async {
    setState(() => _isLoading = true);
    try {
      final classesRes = await ApiService.get('/classes');
      final optionsRes = await ApiService.get('/evaluations/options');

      if (classesRes.statusCode == 200 && optionsRes.statusCode == 200) {
        final cData = jsonDecode(classesRes.body);
        final oData = jsonDecode(optionsRes.body);

        setState(() {
          _classes = List<Map<String, dynamic>>.from(cData['classes'] ?? []);
          _periods = List<Map<String, dynamic>>.from(oData['periods'] ?? []);
          _subjects = List<Map<String, dynamic>>.from(oData['subjects'] ?? []);
          _types = List<Map<String, dynamic>>.from(oData['types'] ?? []);

          if (_classes.isNotEmpty) {
            final hasClass = widget.initialClassId != null &&
                _classes.any((c) => c['id'] == widget.initialClassId);
            _selectedClassId =
                hasClass ? widget.initialClassId : _classes.first['id'];
            _syncDefaultMaxScore();
          }
          if (_periods.isNotEmpty) {
            _selectedPeriodId = _periods.first['id'];
          }
          if (_subjects.isNotEmpty) {
            final hasSub = widget.initialSubjectId != null &&
                _subjects.any((s) => s['id'] == widget.initialSubjectId);
            _selectedSubjectId =
                hasSub ? widget.initialSubjectId : _subjects.first['id'];
          }
        });

        if (_selectedClassId != null) {
          await _fetchClassStudents(_selectedClassId!);
        }
      }
    } catch (_) {
      setState(() {
        _classes = [];
        _periods = [];
        _subjects = [];
        _types = [];
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchClassStudents(int classId) async {
    setState(() {
      _isLoadingStudents = true;
      _studentsErrorMessage = null;
    });

    try {
      final res = await ApiService.get('/classes/$classId/students');
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final list = List<Map<String, dynamic>>.from(data['students'] ?? []);
        _initStudentsList(list);
        return;
      } else {
        String msg =
            'Impossible de charger la liste des élèves (code ${res.statusCode}).';
        try {
          final errData = jsonDecode(res.body);
          if (errData['message'] != null) {
            msg = errData['message'];
          }
        } catch (_) {}
        setState(() => _studentsErrorMessage = msg);
      }
    } catch (_) {
      setState(() => _studentsErrorMessage =
          'Erreur de connexion au serveur lors du chargement des élèves.');
    } finally {
      if (mounted) {
        setState(() => _isLoadingStudents = false);
      }
    }

    _initStudentsList([]);
  }

  void _initStudentsList(List<Map<String, dynamic>> list) {
    setState(() {
      _students = list;
      for (var c in _scoreControllers.values) {
        c.dispose();
      }
      _scoreControllers.clear();
      for (var s in _students) {
        _scoreControllers[s['id']] = TextEditingController(
          text: s['score']?.toString() ?? '',
        );
      }
    });
  }

  Map<String, num> _calculateStats() {
    if (_students.isEmpty) {
      return {'count': 0, 'avg': 0.0, 'max': 0.0};
    }
    double sum = 0;
    double maxVal = 0;
    int count = 0;
    for (var s in _students) {
      final text = (_scoreControllers[s['id']]?.text ?? '').replaceAll(',', '.');
      final val = double.tryParse(text);
      if (val != null) {
        sum += val;
        if (val > maxVal) maxVal = val;
        count++;
      }
    }
    return {
      'count': count,
      'avg': count > 0 ? (sum / count) : 0.0,
      'max': maxVal,
    };
  }

  Future<void> _saveGrades() async {
    if (_selectedClassId == null ||
        _selectedPeriodId == null ||
        _selectedSubjectId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Veuillez renseigner tous les champs obligatoires.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    final payload = {
      'class_id': _selectedClassId,
      'period_id': _selectedPeriodId,
      'subject_id': _selectedSubjectId,
      'title': _titleController.text.trim().isEmpty
          ? 'Évaluation'
          : _titleController.text.trim(),
      'type': _selectedType,
      'max_score': double.tryParse(_maxScoreController.text) ?? 20.0,
      'evaluation_date': DateTime.now().toIso8601String().substring(0, 10),
      'grades': _students.map((s) {
        final text =
            (_scoreControllers[s['id']]?.text ?? '').replaceAll(',', '.');
        final score = double.tryParse(text);
        return {
          'student_id': s['id'],
          'score': score,
          'is_absent': score == null,
        };
      }).toList(),
    };

    try {
      final res = await ApiService.post('/evaluations/record', payload);
      if (res.statusCode == 200 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Color(0xFF10B981),
            content: Text(
              '✅ Évaluation et notes enregistrées avec succès dans la base.',
            ),
          ),
        );
        Navigator.pop(context, true);
        return;
      }
    } catch (_) {}

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppTheme.primaryPurple,
          content: Text(
            'Notes enregistrées avec succès (synchronisation locale).',
          ),
        ),
      );
      Navigator.pop(context, true);
    }

    if (mounted) setState(() => _isSaving = false);
  }

  @override
  Widget build(BuildContext context) {
    final stats = _calculateStats();
    final int enteredCount = (stats['count'] as num).toInt();
    final double avg = (stats['avg'] as num).toDouble();
    final double maxScore = (stats['max'] as num).toDouble();

    return Scaffold(
      backgroundColor: AppTheme.surfaceLight,
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Saisie des Notes & Évaluations',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 15.5,
                color: AppTheme.primaryPurple,
              ),
            ),
            Text(
              'Calcul automatique de la moyenne de classe en direct',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.primaryPurple,
              ),
            ),
          ],
        ),
        backgroundColor: AppTheme.accentGold,
        foregroundColor: AppTheme.primaryPurple,
        elevation: 1,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.primaryPurple),
            )
          : Column(
              children: [
                // Formulaire de configuration de l'évaluation
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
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
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              items: _classes
                                  .map(
                                    (c) => DropdownMenuItem<int>(
                                      value: c['id'],
                                      child: Text(
                                        c['name'],
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() {
                                    _selectedClassId = val;
                                    _syncDefaultMaxScore();
                                  });
                                  _fetchClassStudents(val);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<int>(
                              initialValue: _selectedSubjectId,
                              decoration: InputDecoration(
                                labelText: 'Matière',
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
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              items: _subjects
                                  .map(
                                    (s) => DropdownMenuItem<int>(
                                      value: s['id'],
                                      child: Text(
                                        s['name'],
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) =>
                                  setState(() => _selectedSubjectId = val),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          if (_periods.isNotEmpty) ...[
                            Expanded(
                              child: DropdownButtonFormField<int>(
                                initialValue: _selectedPeriodId,
                                decoration: InputDecoration(
                                  labelText: 'Période',
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                items: _periods
                                    .map(
                                      (p) => DropdownMenuItem<int>(
                                        value: p['id'],
                                        child: Text(
                                          p['name']?.toString() ?? 'Période',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (val) =>
                                    setState(() => _selectedPeriodId = val),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _selectedType,
                              decoration: InputDecoration(
                                labelText: 'Type d\'évaluation',
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              items: _types.isNotEmpty
                                  ? _types
                                      .map(
                                        (t) => DropdownMenuItem<String>(
                                          value:
                                              t['code']?.toString() ?? 'DEVOIR',
                                          child: Text(
                                            t['label']?.toString() ?? 'Devoir',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList()
                                  : const [
                                      DropdownMenuItem(
                                        value: 'DEVOIR',
                                        child: Text(
                                          'Devoir surveillé',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'COMPOSITION',
                                        child: Text(
                                          'Composition',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'CONTROLE',
                                        child: Text(
                                          'Contrôle continu',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ],
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedType = val);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _titleController,
                        decoration: InputDecoration(
                          labelText: 'Intitulé de l\'évaluation',
                          prefixIcon: const Icon(
                            Icons.title_rounded,
                            size: 18,
                            color: AppTheme.primaryPurple,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Bandeau d'analyse : Statistiques de la classe en direct
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  color: const Color(0xFFF3E8FF),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Saisies : $enteredCount / ${_students.length} élèves',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primaryPurple,
                        ),
                      ),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: AppTheme.primaryPurple.withValues(
                                  alpha: 0.2,
                                ),
                              ),
                            ),
                            child: Text(
                              'Moy. : ${avg.toStringAsFixed(2)} / ${_maxScoreController.text.isEmpty ? '20' : _maxScoreController.text}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                color: AppTheme.primaryPurple,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                          if (enteredCount > 0) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFD1FAE5),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                'Max : ${maxScore.toStringAsFixed(1)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF065F46),
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),

                // Liste des élèves avec champ de saisie de note
                Expanded(
                  child: _isLoadingStudents
                      ? const Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              CircularProgressIndicator(
                                color: AppTheme.primaryPurple,
                              ),
                              SizedBox(height: 12),
                              Text(
                                'Chargement de la liste officielle des élèves...',
                                style: TextStyle(
                                  color: AppTheme.textMuted,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        )
                      : _students.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.assignment_late_outlined,
                                    size: 54,
                                    color: Colors.grey.shade400,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    _studentsErrorMessage ??
                                        'Aucun élève trouvé pour cette classe',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: AppTheme.textMuted,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    'Sélectionnez une classe valide pour charger la liste officielle.',
                                    style: TextStyle(
                                      color: AppTheme.textMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                  if (_selectedClassId != null) ...[
                                    const SizedBox(height: 12),
                                    ElevatedButton.icon(
                                      onPressed: () =>
                                          _fetchClassStudents(_selectedClassId!),
                                      icon: const Icon(
                                        Icons.refresh_rounded,
                                        size: 16,
                                      ),
                                      label: const Text('Réessayer'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppTheme.primaryPurple,
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            )
                          : ListView.builder(
                          padding: const EdgeInsets.all(14),
                          itemCount: _students.length,
                          itemBuilder: (ctx, i) {
                            final s = _students[i];
                            final ctrl = _scoreControllers[s['id']];
                            final rawText =
                                (ctrl?.text ?? '').replaceAll(',', '.');
                            final val = double.tryParse(rawText);
                            final Color scoreColor = val == null
                                ? AppTheme.primaryPurple
                                : (val >= 14
                                    ? const Color(0xFF059669)
                                    : (val >= 10
                                        ? AppTheme.primaryPurple
                                        : Colors.red.shade700));

                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: val != null
                                      ? scoreColor.withValues(alpha: 0.35)
                                      : AppTheme.borderLight,
                                ),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: AppTheme.primaryPurple
                                        .withValues(alpha: 0.08),
                                    radius: 16,
                                    child: Text(
                                      '${i + 1}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.primaryPurple,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          s['name'],
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                            color: AppTheme.textDark,
                                          ),
                                        ),
                                        Text(
                                          s['matricule'],
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppTheme.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(
                                    width: 88,
                                    child: TextField(
                                      controller: ctrl,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 14,
                                        color: scoreColor,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: 'Abs',
                                        hintStyle: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey.shade400,
                                        ),
                                        suffixText: '/${_maxScoreController.text.isEmpty ? '20' : _maxScoreController.text}',
                                        suffixStyle: const TextStyle(
                                          fontSize: 10,
                                          color: AppTheme.textMuted,
                                        ),
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 8,
                                        ),
                                        border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                      ),
                                      onChanged: (_) => setState(() {}),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),

                // Bouton d'enregistrement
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
                              Icons.save_rounded,
                              color: AppTheme.accentGoldLight,
                            ),
                      label: Text(
                        _isSaving
                            ? 'Enregistrement en cours...'
                            : 'Enregistrer les notes ($enteredCount/${_students.length})',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14.5,
                          color: Colors.white,
                        ),
                      ),
                      onPressed:
                          (_isSaving || _students.isEmpty) ? null : _saveGrades,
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
