import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../../config/app_theme.dart';
import '../../models/user_model.dart';
import '../../services/api_service.dart';
import '../features/attendance_screen.dart';
import '../features/evaluation_details_screen.dart';
import '../features/grade_entry_screen.dart';
import '../features/messages_screen.dart';
import '../../widgets/discipline_report_bottom_sheet.dart';

class TeacherDashboard extends StatefulWidget {
  final UserModel user;
  const TeacherDashboard({super.key, required this.user});

  @override
  State<TeacherDashboard> createState() => _TeacherDashboardState();
}

class _TeacherDashboardState extends State<TeacherDashboard> {
  bool _isLoading = false;
  Timer? _syncTimer;

  String _academicYear = '2025-2026';
  String _activePeriod = 'Trimestre actif';
  String _todayDayLabel = 'Aujourd\'hui';
  String _speciality = 'Enseignement général';
  String _cycle = '';
  String _matricule = '';

  int _classesCount = 0;
  int _subjectsCount = 0;
  int _coursesCount = 0;
  int _totalStudents = 0;
  String _weeklyHours = '0h00';
  int _evaluationsCount = 0;
  int _todayAttendancesCount = 0;
  int _todayAbsentsCount = 0;
  int _todayLatesCount = 0;

  bool _showAllWeekCourses = false;

  List<Map<String, dynamic>> _todayCourses = [];
  List<Map<String, dynamic>> _allSchedules = [];
  List<Map<String, dynamic>> _assignedClasses = [];
  List<Map<String, dynamic>> _recentEvaluations = [];

  @override
  void initState() {
    super.initState();
    _fetchTeacherData(isInitial: true);
    _syncTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) _fetchTeacherData(isInitial: false);
    });
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    super.dispose();
  }

  Future<void> _fetchTeacherData({bool isInitial = false}) async {
    if (isInitial) setState(() => _isLoading = true);
    try {
      final response = await ApiService.get('/dashboard');
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          final teacher = data['teacher'];
          final stats = data['stats'];
          final todayCoursesList = data['today_courses'] as List<dynamic>?;
          final schedulesList = data['schedules'] as List<dynamic>?;
          final classesList = data['assigned_classes'] as List<dynamic>?;
          final evalsList = data['recent_evaluations'] as List<dynamic>?;

          if (mounted) {
            setState(() {
              _academicYear =
                  data['academic_year']?.toString() ?? _academicYear;
              _activePeriod =
                  data['active_period']?.toString() ?? _activePeriod;
              _todayDayLabel =
                  data['today_day_label']?.toString() ?? _todayDayLabel;

              if (teacher != null) {
                _speciality = teacher['speciality']?.toString() ?? _speciality;
                _matricule = teacher['matricule']?.toString() ?? _matricule;
                _cycle = teacher['cycle']?.toString() ?? _cycle;
              }

              if (stats != null) {
                _classesCount =
                    (stats['classes_count'] as num?)?.toInt() ?? _classesCount;
                _subjectsCount =
                    (stats['subjects_count'] as num?)?.toInt() ??
                    _subjectsCount;
                _coursesCount =
                    (stats['courses_count'] as num?)?.toInt() ?? _coursesCount;
                _totalStudents =
                    (stats['total_students'] as num?)?.toInt() ??
                    _totalStudents;
                _weeklyHours =
                    stats['weekly_hours']?.toString() ?? _weeklyHours;
                _evaluationsCount =
                    (stats['evaluations_count'] as num?)?.toInt() ??
                    _evaluationsCount;
                _todayAttendancesCount =
                    (stats['today_attendances_count'] as num?)?.toInt() ?? 0;
                _todayAbsentsCount =
                    (stats['today_absents_count'] as num?)?.toInt() ?? 0;
                _todayLatesCount =
                    (stats['today_lates_count'] as num?)?.toInt() ?? 0;
              }

              if (schedulesList != null) {
                _allSchedules = schedulesList
                    .map((s) => Map<String, dynamic>.from(s as Map))
                    .toList();
              }

              if (todayCoursesList != null) {
                _todayCourses = todayCoursesList
                    .map((s) => Map<String, dynamic>.from(s as Map))
                    .toList();
              } else {
                _todayCourses = _allSchedules;
              }

              if (classesList != null) {
                _assignedClasses = classesList
                    .map((c) => Map<String, dynamic>.from(c as Map))
                    .toList();
              }

              if (evalsList != null) {
                _recentEvaluations = evalsList
                    .map((e) => Map<String, dynamic>.from(e as Map))
                    .toList();
              }
            });
          }
        }
      }
    } catch (_) {
      // Données indisponibles
    } finally {
      if (isInitial && mounted) setState(() => _isLoading = false);
    }
  }

  void _openClassStudentsSheet(Map<String, dynamic> schoolClass) {
    final int? classId = schoolClass['id'] as int?;
    final String className = schoolClass['name']?.toString() ?? 'Classe';
    final String cycleName = schoolClass['cycle']?.toString() ?? '';
    if (classId == null) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _ClassStudentsBottomSheet(
        classId: classId,
        className: className,
        cycleName: cycleName,
        assignedClasses: _assignedClasses,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final displayedCourses = (_todayCourses.isNotEmpty && !_showAllWeekCourses)
        ? _todayCourses
        : _allSchedules;

    return RefreshIndicator(
      color: AppTheme.primaryPurple,
      onRefresh: () => _fetchTeacherData(isInitial: false),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
        children: [
          // ─────────────────────────────────────────────────────────────
          // 1. BANNIÈRE INSTITUTIONNELLE ENSEIGNANT (STYLE ROYAL PURPLE/OR)
          // ─────────────────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  Color(0xFF26023F),
                  AppTheme.primaryPurple,
                  Color(0xFF31105A),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: AppTheme.accentGold.withValues(alpha: 0.45),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primaryPurple.withValues(alpha: 0.25),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Ligne supérieure : Badge Espace Enseignant + Année / Période
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.accentGold.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppTheme.accentGold.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.school_rounded,
                            size: 13,
                            color: AppTheme.accentGoldLight,
                          ),
                          const SizedBox(width: 5),
                          const Text(
                            'PORTAIL PÉDAGOGIQUE',
                            style: TextStyle(
                              color: AppTheme.accentGoldLight,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '$_academicYear • $_activePeriod',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // Identité de l'enseignant
                Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppTheme.accentGold, Color(0xFFD97706)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.person_pin_rounded,
                          color: AppTheme.primaryPurple,
                          size: 30,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.user.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  'Spécialité : $_speciality',
                                  style: const TextStyle(
                                    color: AppTheme.accentGoldLight,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (_cycle.isNotEmpty) ...[
                                const Text(
                                  ' • ',
                                  style: TextStyle(color: Colors.white54),
                                ),
                                Text(
                                  _cycle,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Matricule : ${(widget.user.matricule ?? _matricule).isNotEmpty ? (widget.user.matricule ?? _matricule) : "ENS-OFFICIEL"}',
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // Bandeau synthèse d'assiduité du jour
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.1),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _HeroMiniStat(
                        icon: Icons.today_rounded,
                        label: 'Cours ce jour',
                        value: '${_todayCourses.length}',
                        color: AppTheme.accentGoldLight,
                      ),
                      Container(
                        width: 1,
                        height: 24,
                        color: Colors.white.withValues(alpha: 0.15),
                      ),
                      _HeroMiniStat(
                        icon: Icons.how_to_reg_rounded,
                        label: 'Appels pointés',
                        value: '$_todayAttendancesCount',
                        color: const Color(0xFF34D399),
                      ),
                      Container(
                        width: 1,
                        height: 24,
                        color: Colors.white.withValues(alpha: 0.15),
                      ),
                      _HeroMiniStat(
                        icon: Icons.person_off_rounded,
                        label: 'Absents / Ret.',
                        value: '$_todayAbsentsCount / $_todayLatesCount',
                        color: const Color(0xFFFCA5A5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ─────────────────────────────────────────────────────────────
          // 2. GRILLE DES 4 INDICATEURS CLÉS (KPIs PÉDAGOGIQUES)
          // ─────────────────────────────────────────────────────────────
          Row(
            children: [
              Expanded(
                child: _KpiCard(
                  icon: Icons.meeting_room_rounded,
                  title: 'Classes Assignées',
                  value: '$_classesCount',
                  subtitle:
                      '${_subjectsCount > 0 ? _subjectsCount : 1} matière(s) dispensée(s)',
                  accentColor: AppTheme.primaryPurple,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _KpiCard(
                  icon: Icons.groups_rounded,
                  title: 'Élèves Encadrés',
                  value: '$_totalStudents',
                  subtitle: 'Effectif total suivi',
                  accentColor: const Color(0xFF2563EB),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _KpiCard(
                  icon: Icons.schedule_rounded,
                  title: 'Charge Horaire',
                  value: _weeklyHours,
                  subtitle: '$_coursesCount créneau(x) / sem.',
                  accentColor: AppTheme.accentGoldDark,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _KpiCard(
                  icon: Icons.assignment_turned_in_rounded,
                  title: 'Évaluations',
                  value: '$_evaluationsCount',
                  subtitle: 'Devoirs & compositions',
                  accentColor: const Color(0xFF059669),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // ─────────────────────────────────────────────────────────────
          // 3. ACTIONS PÉDAGOGIQUES RAPIDES
          // ─────────────────────────────────────────────────────────────
          const Row(
            children: [
              Icon(
                Icons.bolt_rounded,
                color: AppTheme.accentGoldDark,
                size: 20,
              ),
              SizedBox(width: 6),
              Text(
                'Actions Pédagogiques Rapides',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w900,
                  color: AppTheme.textDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          Row(
            children: [
              Expanded(
                child: _QuickActionTile(
                  icon: Icons.checklist_rtl_rounded,
                  title: 'Faire l\'appel',
                  subtitle: 'Présences & alertes parents',
                  color: AppTheme.primaryPurple,
                  badgeColor: AppTheme.accentGold,
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AttendanceScreen(),
                      ),
                    );
                    _fetchTeacherData(isInitial: false);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickActionTile(
                  icon: Icons.edit_note_rounded,
                  title: 'Saisir des notes',
                  subtitle: 'Devoirs & compositions',
                  color: const Color(0xFFB45309),
                  badgeColor: const Color(0xFFFEF3C7),
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const GradeEntryScreen(),
                      ),
                    );
                    _fetchTeacherData(isInitial: false);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _QuickActionTile(
                  icon: Icons.people_alt_rounded,
                  title: 'Listes d\'élèves',
                  subtitle: 'Effectifs par classe',
                  color: const Color(0xFF1D4ED8),
                  badgeColor: const Color(0xFFDBEAFE),
                  onTap: () {
                    if (_assignedClasses.isNotEmpty) {
                      _openClassStudentsSheet(_assignedClasses.first);
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Aucune classe ne vous est affectée pour le moment.',
                          ),
                        ),
                      );
                    }
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickActionTile(
                  icon: Icons.forum_rounded,
                  title: 'Messagerie',
                  subtitle: 'Direction & parents',
                  color: const Color(0xFF059669),
                  badgeColor: const Color(0xFFD1FAE5),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const MessagesScreen()),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 22),

          // ─────────────────────────────────────────────────────────────
          // 4. PROGRAMME DU JOUR & ACCÈS DIRECT À L'APPEL PAR COURS
          // ─────────────────────────────────────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Icon(
                      Icons.access_time_filled_rounded,
                      color: AppTheme.primaryPurple,
                      size: 19,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        _showAllWeekCourses
                            ? 'Tous mes cours de la semaine'
                            : 'Cours du jour ($_todayDayLabel)',
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.textDark,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              if (_allSchedules.isNotEmpty)
                TextButton.icon(
                  onPressed: () {
                    setState(() => _showAllWeekCourses = !_showAllWeekCourses);
                  },
                  icon: Icon(
                    _showAllWeekCourses
                        ? Icons.today_rounded
                        : Icons.calendar_view_week_rounded,
                    size: 15,
                    color: AppTheme.primaryPurple,
                  ),
                  label: Text(
                    _showAllWeekCourses ? 'Ce jour' : 'Toute la semaine',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.primaryPurple,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),

          if (_isLoading && displayedCourses.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(color: AppTheme.primaryPurple),
              ),
            )
          else if (displayedCourses.isNotEmpty)
            ...displayedCourses.map(
              (c) => _TeacherCourseCard(
                day: c['day']?.toString() ?? '',
                time: c['time']?.toString() ?? '08:00 - 10:00',
                subject: c['subject']?.toString() ?? 'Matière',
                schoolClass: c['class']?.toString() ?? 'Classe',
                isCurrent:
                    c['is_current'] == true || c['time_status'] == 'current',
                timeStatus: c['time_status']?.toString() ?? 'upcoming',
                showDayBadge: _showAllWeekCourses || _todayCourses.isEmpty,
                onTakeAttendance: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AttendanceScreen(
                        initialClassId: c['class_id'] as int?,
                        initialSubjectId: c['subject_id'] as int?,
                      ),
                    ),
                  );
                  _fetchTeacherData(isInitial: false);
                },
                onEnterGrades: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => GradeEntryScreen(
                        initialClassId: c['class_id'] as int?,
                        initialSubjectId: c['subject_id'] as int?,
                      ),
                    ),
                  );
                  _fetchTeacherData(isInitial: false);
                },
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(22),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.event_available_rounded,
                    size: 44,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Aucun cours programmé ce jour ($_todayDayLabel)',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textDark,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Consultez l\'onglet "Emplois" en bas de l\'écran pour parcourir votre planning hebdomadaire.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 22),

          // ─────────────────────────────────────────────────────────────
          // 5. MES CLASSES & MATIÈRES PRISES EN CHARGE
          // ─────────────────────────────────────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.class_rounded,
                    color: AppTheme.primaryPurple,
                    size: 19,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'Mes Classes & Matières',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.textDark,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.primaryPurple.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${_assignedClasses.length} classe(s)',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.primaryPurple,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          if (_assignedClasses.isNotEmpty)
            ..._assignedClasses.map(
              (cls) => _AssignedClassCard(
                schoolClass: cls,
                onViewStudents: () => _openClassStudentsSheet(cls),
                onTakeAttendance: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          AttendanceScreen(initialClassId: cls['id'] as int?),
                    ),
                  );
                  _fetchTeacherData(isInitial: false);
                },
                onEnterGrades: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          GradeEntryScreen(initialClassId: cls['id'] as int?),
                    ),
                  );
                  _fetchTeacherData(isInitial: false);
                },
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: const Center(
                child: Text(
                  'Aucune classe assignée pour l\'année scolaire active.',
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),

          const SizedBox(height: 22),

          // ─────────────────────────────────────────────────────────────
          // 6. DERNIÈRES ÉVALUATIONS & MOYENNES DE CLASSE
          // ─────────────────────────────────────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.fact_check_rounded,
                    color: AppTheme.primaryPurple,
                    size: 19,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'Dernières Évaluations Saisies',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.textDark,
                    ),
                  ),
                ],
              ),
              TextButton.icon(
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const GradeEntryScreen()),
                  );
                  _fetchTeacherData(isInitial: false);
                },
                icon: const Icon(
                  Icons.add_circle_outline_rounded,
                  size: 15,
                  color: AppTheme.primaryPurple,
                ),
                label: const Text(
                  'Nouvelle',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.primaryPurple,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          if (_recentEvaluations.isNotEmpty)
            ..._recentEvaluations.map(
              (ev) => _RecentEvaluationTile(
                evaluation: ev,
                onTap: () async {
                  final evId = ev['id'] as int?;
                  if (evId != null) {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => EvaluationDetailsScreen(
                          evaluationId: evId,
                          initialTitle: ev['title']?.toString(),
                          initialType: ev['type']?.toString(),
                          initialClassName: ev['class']?.toString(),
                          initialSubjectName: ev['subject']?.toString(),
                        ),
                      ),
                    );
                  } else {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => GradeEntryScreen(
                          initialClassId: ev['class_id'] as int?,
                          initialSubjectId: ev['subject_id'] as int?,
                        ),
                      ),
                    );
                  }
                  _fetchTeacherData(isInitial: false);
                },
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Column(
                children: [
                  const Text(
                    'Aucune évaluation saisie récemment.',
                    style: TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const GradeEntryScreen(),
                        ),
                      );
                      _fetchTeacherData(isInitial: false);
                    },
                    icon: const Icon(Icons.edit_note_rounded, size: 18),
                    label: const Text('Saisir une première évaluation'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _HeroMiniStat extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _HeroMiniStat({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 6),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w900,
                fontSize: 13,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _KpiCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final String subtitle;
  final Color accentColor;

  const _KpiCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textMuted,
                    letterSpacing: 0.3,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: accentColor, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w900,
              color: accentColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppTheme.textMuted,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final Color badgeColor;
  final VoidCallback onTap;

  const _QuickActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.badgeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.22)),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 12.5,
                      color: color,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textMuted,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TeacherCourseCard extends StatelessWidget {
  final String day;
  final String time;
  final String subject;
  final String schoolClass;
  final bool isCurrent;
  final String timeStatus;
  final bool showDayBadge;
  final VoidCallback onTakeAttendance;
  final VoidCallback onEnterGrades;

  const _TeacherCourseCard({
    required this.day,
    required this.time,
    required this.subject,
    required this.schoolClass,
    required this.isCurrent,
    required this.timeStatus,
    required this.showDayBadge,
    required this.onTakeAttendance,
    required this.onEnterGrades,
  });

  @override
  Widget build(BuildContext context) {
    final bool isPast = timeStatus == 'past';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isCurrent
            ? const Color(0xFFFEFCE8)
            : (isPast ? Colors.white.withValues(alpha: 0.85) : Colors.white),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isCurrent ? AppTheme.accentGold : AppTheme.borderLight,
          width: isCurrent ? 1.8 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isCurrent
                          ? AppTheme.accentGold
                          : AppTheme.primaryPurple,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      time,
                      style: TextStyle(
                        color: isCurrent
                            ? AppTheme.primaryPurple
                            : Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  if (showDayBadge && day.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryPurple.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        day,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primaryPurple,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isCurrent
                      ? const Color(0xFFFEF3C7)
                      : (isPast
                            ? Colors.grey.shade100
                            : const Color(0xFFEEF2FF)),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isCurrent ? '● En cours' : (isPast ? 'Terminé' : 'À venir'),
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                    color: isCurrent
                        ? const Color(0xFFB45309)
                        : (isPast
                              ? AppTheme.textMuted
                              : const Color(0xFF4338CA)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      subject,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                        color: AppTheme.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.school_outlined,
                          size: 14,
                          color: AppTheme.primaryPurple,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          schoolClass,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.primaryPurple,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onTakeAttendance,
                  icon: const Icon(
                    Icons.checklist_rtl_rounded,
                    size: 16,
                    color: AppTheme.accentGoldLight,
                  ),
                  label: const Text(
                    'Faire l\'appel',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryPurple,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    elevation: 0,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onEnterGrades,
                  icon: const Icon(
                    Icons.edit_note_rounded,
                    size: 16,
                    color: AppTheme.primaryPurple,
                  ),
                  label: const Text(
                    'Saisir notes',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.primaryPurple,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    side: BorderSide(
                      color: AppTheme.primaryPurple.withValues(alpha: 0.35),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AssignedClassCard extends StatelessWidget {
  final Map<String, dynamic> schoolClass;
  final VoidCallback onViewStudents;
  final VoidCallback onTakeAttendance;
  final VoidCallback onEnterGrades;

  const _AssignedClassCard({
    required this.schoolClass,
    required this.onViewStudents,
    required this.onTakeAttendance,
    required this.onEnterGrades,
  });

  @override
  Widget build(BuildContext context) {
    final String name = schoolClass['name']?.toString() ?? 'Classe';
    final String cycle = schoolClass['cycle']?.toString() ?? 'Cycle';
    final String level = schoolClass['level']?.toString() ?? '';
    final int studentsCount =
        (schoolClass['students_count'] as num?)?.toInt() ?? 0;
    final List<dynamic> subjects =
        (schoolClass['subjects'] as List<dynamic>?) ?? [];

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryPurple.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      cycle.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.primaryPurple,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.textDark,
                    ),
                  ),
                  Text(
                    level.isNotEmpty ? 'Niveau : $level' : cycle,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.borderLight),
                ),
                child: Column(
                  children: [
                    Text(
                      '$studentsCount',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.primaryPurple,
                      ),
                    ),
                    const Text(
                      'élèves',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (subjects.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: subjects.map((sub) {
                final subMap = sub is Map ? sub : {};
                final subName = subMap['name']?.toString() ?? sub.toString();
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.menu_book_rounded,
                        size: 12,
                        color: Color(0xFF92400E),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        subName,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF92400E),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],

          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 10),

          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: onViewStudents,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFBFDBFE)),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.people_alt_rounded,
                          size: 15,
                          color: Color(0xFF1D4ED8),
                        ),
                        SizedBox(width: 5),
                        Text(
                          'Élèves',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1D4ED8),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: InkWell(
                  onTap: onTakeAttendance,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3E8FF),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFD8B4FE)),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.checklist_rtl_rounded,
                          size: 15,
                          color: AppTheme.primaryPurple,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'Appel',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.primaryPurple,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: InkWell(
                  onTap: onEnterGrades,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.edit_note_rounded,
                          size: 15,
                          color: Color(0xFF92400E),
                        ),
                        SizedBox(width: 5),
                        Text(
                          'Notes',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF92400E),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RecentEvaluationTile extends StatelessWidget {
  final Map<String, dynamic> evaluation;
  final VoidCallback onTap;

  const _RecentEvaluationTile({required this.evaluation, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final String title = evaluation['title']?.toString() ?? 'Évaluation';
    final String type = evaluation['type']?.toString() ?? 'DEVOIR';
    final String subject = evaluation['subject']?.toString() ?? 'Matière';
    final String schoolClass = evaluation['class']?.toString() ?? 'Classe';
    final String date = evaluation['date']?.toString() ?? '';
    final int gradesCount = (evaluation['grades_count'] as num?)?.toInt() ?? 0;
    final double? classAvg = (evaluation['class_average'] as num?)?.toDouble();

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.borderLight),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: type == 'COMPOSITION'
                    ? const Color(0xFFFEF3C7)
                    : const Color(0xFFF3E8FF),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                type == 'COMPOSITION' ? 'COMPO' : type,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w900,
                  color: type == 'COMPOSITION'
                      ? const Color(0xFF92400E)
                      : AppTheme.primaryPurple,
                ),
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
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      color: AppTheme.textDark,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$schoolClass • $subject • $date',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (classAvg != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD1FAE5),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Moy. ${classAvg.toStringAsFixed(1)}/${(evaluation['max_score'] as num?)?.toInt() ?? 20}',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF065F46),
                      ),
                    ),
                  ),
                const SizedBox(height: 3),
                Text(
                  '$gradesCount note(s)',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textMuted,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ClassStudentsBottomSheet extends StatefulWidget {
  final int classId;
  final String className;
  final String cycleName;
  final List<Map<String, dynamic>>? assignedClasses;

  const _ClassStudentsBottomSheet({
    required this.classId,
    required this.className,
    required this.cycleName,
    this.assignedClasses,
  });

  @override
  State<_ClassStudentsBottomSheet> createState() =>
      _ClassStudentsBottomSheetState();
}

class _ClassStudentsBottomSheetState extends State<_ClassStudentsBottomSheet> {
  late int _currentClassId;
  late String _currentClassName;
  late String _currentCycleName;
  bool _isLoading = true;
  List<Map<String, dynamic>> _students = [];
  String _search = '';

  @override
  void initState() {
    super.initState();
    _currentClassId = widget.classId;
    _currentClassName = widget.className;
    _currentCycleName = widget.cycleName;
    _loadStudents(_currentClassId);
  }

  Future<void> _loadStudents(int classId) async {
    setState(() => _isLoading = true);
    try {
      final res = await ApiService.get('/classes/$classId/students');
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data['success'] == true && data['students'] != null) {
          final list = List<Map<String, dynamic>>.from(data['students']);
          // Tri alphabétique strict
          list.sort((a, b) {
            final nameA = (a['last_name'] ?? a['name'] ?? '').toString();
            final nameB = (b['last_name'] ?? b['name'] ?? '').toString();
            final cmp = nameA.toLowerCase().compareTo(nameB.toLowerCase());
            if (cmp != 0) return cmp;
            final firstA = (a['first_name'] ?? '').toString();
            final firstB = (b['first_name'] ?? '').toString();
            return firstA.toLowerCase().compareTo(firstB.toLowerCase());
          });
          if (mounted) {
            setState(() {
              _students = list;
            });
          }
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _search.trim().isEmpty
        ? _students
        : _students.where((s) {
            final q = _search.toLowerCase();
            final name = (s['name']?.toString() ?? '').toLowerCase();
            final mat = (s['matricule']?.toString() ?? '').toLowerCase();
            return name.contains(q) || mat.contains(q);
          }).toList();

    return Container(
      height: MediaQuery.of(context).size.height * 0.78,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 16, 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Liste Nominative — $_currentClassName',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.primaryPurple,
                      ),
                    ),
                    Text(
                      '${_students.length} élève(s) inscrit(s) • $_currentCycleName',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          if (widget.assignedClasses != null &&
              widget.assignedClasses!.length > 1)
            Container(
              height: 38,
              margin: const EdgeInsets.only(bottom: 6),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: widget.assignedClasses!.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (ctx, idx) {
                  final c = widget.assignedClasses![idx];
                  final isSelected = c['id'] == _currentClassId;
                  return ChoiceChip(
                    label: Text(
                      c['name']?.toString() ?? '',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: isSelected
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: isSelected
                            ? Colors.white
                            : AppTheme.primaryPurple,
                      ),
                    ),
                    selected: isSelected,
                    selectedColor: AppTheme.primaryPurple,
                    backgroundColor: AppTheme.surfaceLight,
                    showCheckmark: false,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(
                        color: isSelected
                            ? AppTheme.primaryPurple
                            : AppTheme.borderLight,
                      ),
                    ),
                    onSelected: (selected) {
                      if (selected && c['id'] != _currentClassId) {
                        setState(() {
                          _currentClassId = c['id'] as int;
                          _currentClassName = c['name']?.toString() ?? '';
                          _currentCycleName = c['cycle']?.toString() ?? '';
                        });
                        _loadStudents(_currentClassId);
                      }
                    },
                  );
                },
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: InputDecoration(
                hintText: 'Rechercher un élève par nom ou matricule...',
                hintStyle: const TextStyle(fontSize: 12.5),
                prefixIcon: const Icon(Icons.search_rounded, size: 18),
                isDense: true,
                filled: true,
                fillColor: AppTheme.surfaceLight,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const Divider(height: 16),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: AppTheme.primaryPurple,
                    ),
                  )
                : filtered.isEmpty
                ? const Center(
                    child: Text(
                      'Aucun élève trouvé dans cette classe.',
                      style: TextStyle(color: AppTheme.textMuted),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (ctx, i) {
                      final s = filtered[i];
                      final gender = s['gender']?.toString() ?? '';
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        leading: CircleAvatar(
                          backgroundColor: AppTheme.primaryPurple.withValues(
                            alpha: 0.1,
                          ),
                          radius: 18,
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 12,
                              color: AppTheme.primaryPurple,
                            ),
                          ),
                        ),
                        title: Text(
                          s['name']?.toString() ?? 'Élève',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                            color: AppTheme.textDark,
                          ),
                        ),
                        subtitle: Text(
                          'Matricule : ${s['matricule'] ?? "N/A"}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.textMuted,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (gender.isNotEmpty) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: gender == 'F'
                                      ? Colors.pink.withValues(alpha: 0.1)
                                      : Colors.blue.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  gender == 'F' ? 'Fille' : 'Garçon',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: gender == 'F'
                                        ? Colors.pink.shade700
                                        : Colors.blue.shade700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            InkWell(
                              onTap: () => _openDisciplineSheet(context, s),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.amber.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: Colors.amber.shade300,
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.warning_amber_rounded,
                                      size: 14,
                                      color: Colors.amber.shade900,
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      'Signaler',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.amber.shade900,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  void _openDisciplineSheet(
    BuildContext context,
    Map<String, dynamic> student,
  ) {
    DisciplineReportBottomSheet.show(
      context: context,
      student: student,
      classId: _currentClassId,
      className: _currentClassName,
    );
  }
}
