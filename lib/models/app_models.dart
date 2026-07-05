// lib/models/app_models.dart
import '../config/exam_policy.dart';
import '../config/grade_scale.dart';
import '../config/institution_config.dart';
import '../config/passing_threshold.dart';
import '../utils/time_utils.dart';

enum UserRole { student, teacher }

// ─────────────────────────────────────────────────────────────────────────────
// Email-based role detection
// Student: name.branchYY@bmsce.ac.in  (local part ends with 2 digits)
// Teacher: name.branch@bmsce.ac.in    (local part has no trailing 2 digits)
// ─────────────────────────────────────────────────────────────────────────────
UserRole? detectRoleFromEmail(String email) {
  final parts = email.trim().toLowerCase().split('@');
  if (parts.length != 2) return null;
  
  final local = parts[0];
  final domain = parts[1];
  
  if (domain != InstitutionConfig.allowedEmailDomain) {
    return null;
  }

  final match = InstitutionConfig.studentLocalPartPattern.firstMatch(local);
  if (match != null) {
    return UserRole.student;
  }

  // Otherwise, fallback to teacher for other valid college emails
  return UserRole.teacher;
}

// ─────────────────────────────────────────────────────────────────────────────
// USER
// ─────────────────────────────────────────────────────────────────────────────
class AppUser {
  final String  id;
  final String  fullName;
  final String  email;
  final String? usn;
  final UserRole role;
  final String? course;
  final String? semester;
  final String? section;
  final String? phone;
  final String? avatarUrl;

  const AppUser({
    required this.id,
    required this.fullName,
    required this.email,
    this.usn,
    required this.role,
    this.course,
    this.semester,
    this.section,
    this.phone,
    this.avatarUrl,
  });

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
    id:        j['id']        as String,
    fullName:  (j['full_name'] as String? ?? '').trim(),
    email:     (j['email']    as String? ?? '').trim(),
    usn:       j['usn']       as String?,
    role:      j['role'] == 'teacher' ? UserRole.teacher : UserRole.student,
    course:    j['course']    as String?,
    semester:  j['semester']  as String?,
    section:   j['section']   as String?,
    phone:     j['phone']     as String?,
    avatarUrl: j['avatar_url'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id':        id,
    'full_name': fullName,
    'email':     email,
    'role':      role == UserRole.teacher ? 'teacher' : 'student',
    if (usn       != null) 'usn':        usn,
    if (course    != null) 'course':     course,
    if (semester  != null) 'semester':   semester,
    if (section   != null) 'section':    section,
    if (phone     != null) 'phone':      phone,
    if (avatarUrl != null) 'avatar_url': avatarUrl,
  };

  /// [clearCourse], [clearSemester], etc. allow explicitly setting a field to null.
  AppUser copyWith({
    String? fullName, String? course, String? semester,
    String? section,  String? phone,  String? avatarUrl,
    bool clearCourse   = false,
    bool clearSemester = false,
    bool clearSection  = false,
    bool clearPhone    = false,
  }) => AppUser(
    id: id, email: email, usn: usn, role: role,
    fullName:  fullName  ?? this.fullName,
    course:    clearCourse   ? null : (course    ?? this.course),
    semester:  clearSemester ? null : (semester  ?? this.semester),
    section:   clearSection  ? null : (section   ?? this.section),
    phone:     clearPhone    ? null : (phone     ?? this.phone),
    avatarUrl: avatarUrl ?? this.avatarUrl,
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// EXAM
// ─────────────────────────────────────────────────────────────────────────────
class Exam {
  final String  id;
  final String  title;
  final String  course;
  final int     durationMinutes;
  final int     totalQuestions;
  final int     passingMarks;
  final String? instructions;
  final String  examCode;
  // Special password students use to join (optional — if set, student enters this)
  final String? examPassword;
  final String  createdBy;
  final DateTime? scheduledAt;
  final bool    isActive;
  final String  questionType;
  final DateTime? createdAt;
  final DateTime? startAt;
  final DateTime? endAt;
  /// If true, the exam requires a password to join. 
  /// The plaintext password should not be sent to students.
  final bool    hasPassword;

  const Exam({
    required this.id,
    required this.title,
    required this.course,
    required this.durationMinutes,
    required this.totalQuestions,
    required this.passingMarks,
    this.instructions,
    required this.examCode,
    this.examPassword,
    required this.createdBy,
    this.scheduledAt,
    this.isActive = false,
    this.questionType = 'mcq',
    this.createdAt,
    this.startAt,
    this.endAt,
    this.hasPassword = false,
  });

  factory Exam.fromJson(Map<String, dynamic> j) {
    // If the server provides 'has_password' (from the new view), use it.
    // Otherwise, infer from 'exam_password' being non-null.
    final bool pPresence = j['has_password'] as bool? ?? (j['exam_password'] != null);
    
    return Exam(
      id:              j['id']             as String,
      title:           j['title']          as String,
      course:          j['course']         as String,
      durationMinutes: (j['duration_minutes'] as num? ?? ExamPolicy.defaultDurationMinutes).toInt(),
      totalQuestions:  (j['total_questions']  as num? ?? ExamPolicy.defaultTotalQuestions).toInt(),
      passingMarks:    PassingThreshold.resolveFromJson(j),
      instructions:    j['instructions']   as String?,
      examCode:        j['exam_code']      as String? ?? '',
      examPassword:    j['exam_password']  as String?,
      createdBy:       j['created_by']     as String? ?? '',
      scheduledAt:     j['scheduled_at'] != null
          ? DateTime.tryParse(j['scheduled_at'] as String) : null,
      isActive:        j['is_active']      as bool? ?? false,
      questionType:    j['question_type']  as String? ?? 'mcq',
      createdAt:       j['created_at'] != null
          ? DateTime.tryParse(j['created_at'] as String) : null,
      startAt:         j['start_at'] != null
          ? DateTime.tryParse(j['start_at'] as String) : null,
      endAt:           j['end_at'] != null
          ? DateTime.tryParse(j['end_at'] as String) : null,
      hasPassword:     pPresence,
    );
  }

  Map<String, dynamic> toJson() => {
    'id':              id,
    'title':           title,
    'course':          course,
    'duration_minutes': durationMinutes,
    'total_questions': totalQuestions,
    'passing_marks':   passingMarks,
    'exam_code':       examCode,
    'created_by':      createdBy,
    'is_active':       isActive,
    'question_type':   questionType,
    'has_password':    hasPassword,
    if (instructions  != null) 'instructions':  instructions,
    if (examPassword  != null) 'exam_password': examPassword,
    if (scheduledAt   != null) 'scheduled_at':  scheduledAt?.toIso8601String(),
    if (startAt       != null) 'start_at':      startAt?.toIso8601String(),
    if (endAt         != null) 'end_at':        endAt?.toIso8601String(),
  };
}

// ─────────────────────────────────────────────────────────────────────────────
// QUESTION
// ─────────────────────────────────────────────────────────────────────────────
class Question {
  final String       id;
  final String       examId;
  final String       questionText;
  final List<String> options;
  final int          correctOption;
  final String?      correctAnswer;
  final String?      imageUrl;
  final String       type;
  final int          marks;
  final int          orderIndex;

  const Question({
    required this.id,
    required this.examId,
    required this.questionText,
    required this.options,
    required this.correctOption,
    this.correctAnswer,
    this.imageUrl,
    this.type       = 'mcq',
    this.marks      = 1,
    this.orderIndex = 0,
  });

  factory Question.fromJson(Map<String, dynamic> j) => Question(
    id:            j['id']            as String,
    examId:        j['exam_id']       as String,
    questionText:  j['question_text'] as String,
    options:       List<String>.from(j['options'] as List? ?? []),
    correctOption: (j['correct_option'] as num? ?? 0).toInt(),
    correctAnswer: j['correct_answer'] as String?,
    imageUrl:      j['image_url']      as String?,
    type:          j['type']           as String? ?? 'mcq',
    marks:         (j['marks']         as num? ?? 1).toInt(),
    orderIndex:    (j['order_index']   as num? ?? 0).toInt(),
  );

  Map<String, dynamic> toJson() => {
    'id':             id,
    'exam_id':        examId,
    'question_text':  questionText,
    'options':        options,
    'correct_option': correctOption,
    if (correctAnswer != null) 'correct_answer': correctAnswer,
    'image_url':      imageUrl,
    'type':           type,
    'marks':          marks,
    'order_index':    orderIndex,
  };
}

// ─────────────────────────────────────────────────────────────────────────────
// EXAM SESSION
// ─────────────────────────────────────────────────────────────────────────────
class ExamSession {
  final String    id;
  final String    examId;
  final String    userId;
  final DateTime  startedAt;
  final int       tabSwitchCount;
  final bool      isCompleted;
  final List<Map<String, dynamic>> answers;
  final DateTime? serverNow;

  const ExamSession({
    required this.id,
    required this.examId,
    required this.userId,
    required this.startedAt,
    this.tabSwitchCount = 0,
    this.isCompleted    = false,
    required this.answers,
    this.serverNow,
  });

  factory ExamSession.fromJson(Map<String, dynamic> j) => ExamSession(
    id:             j['id']      as String,
    examId:         j['exam_id'] as String,
    userId:         j['user_id'] as String,
    startedAt:      DateTime.parse(j['started_at'] as String),
    tabSwitchCount: (j['tab_switch_count'] as num? ?? 0).toInt(),
    isCompleted:    j['is_completed']      as bool? ?? false,
    answers:        j['answers'] != null
        ? List<Map<String, dynamic>>.from(
            (j['answers'] as List).map((e) => Map<String, dynamic>.from(e as Map)))
        : [],
    serverNow:      j['server_now'] != null ? DateTime.parse(j['server_now'] as String) : null,
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// STUDENT ANSWER
// ─────────────────────────────────────────────────────────────────────────────
class StudentAnswer {
  final String  id;
  final String  resultId;
  final String  questionId;
  final int?    selectedOption;
  final String? selectedAnswer;
  final bool    isCorrect;

  const StudentAnswer({
    required this.id,
    required this.resultId,
    required this.questionId,
    this.selectedOption,
    this.selectedAnswer,
    required this.isCorrect,
  });

  factory StudentAnswer.fromJson(Map<String, dynamic> j) => StudentAnswer(
    id:             j['id']          as String,
    resultId:       j['result_id']   as String,
    questionId:     j['question_id'] as String,
    selectedOption: j['selected_option'] != null ? (j['selected_option'] as num).toInt() : null,
    selectedAnswer: j['selected_answer'] as String?,
    isCorrect:      j['is_correct']      as bool? ?? false,
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// EXAM RESULT
// ─────────────────────────────────────────────────────────────────────────────
class ExamResult {
  final String   id;
  final String   examId;
  final String   userId;
  final String   examTitle;
  final int      totalQuestions;
  final int      correctAnswers;
  final int      wrongAnswers;
  final int      skippedAnswers;
  final int      score;
  final double   accuracy;
  final int      timeTakenSeconds;
  final DateTime submittedAt;
  final String?  userName;
  final String?  usn;
  /// Per-exam passing % from Supabase (`exams.passing_marks`).
  final int      passingMarks;

  const ExamResult({
    required this.id,
    required this.examId,
    required this.userId,
    required this.examTitle,
    required this.totalQuestions,
    required this.correctAnswers,
    required this.wrongAnswers,
    this.skippedAnswers  = 0,
    required this.score,
    required this.accuracy,
    required this.timeTakenSeconds,
    required this.submittedAt,
    this.userName,
    this.usn,
    this.passingMarks = ExamPolicy.defaultPassingMarks,
  });

  factory ExamResult.fromJson(Map<String, dynamic> j) => ExamResult(
    id:               j['id']              as String,
    examId:           j['exam_id']         as String,
    userId:           j['user_id']         as String,
    examTitle:        j['exam_title']      as String? ?? '',
    totalQuestions:   (j['total_questions']  as num? ?? 0).toInt(),
    correctAnswers:   (j['correct_answers']  as num? ?? 0).toInt(),
    wrongAnswers:     (j['wrong_answers']    as num? ?? 0).toInt(),
    skippedAnswers:   (j['skipped_answers']  as num? ?? 0).toInt(),
    score:            (j['score']           as num? ?? 0).toInt(),
    accuracy:         (j['accuracy']        as num? ?? 0.0).toDouble(),
    timeTakenSeconds: (j['time_taken_seconds'] as num? ?? 0).toInt(),
    submittedAt:      DateTime.tryParse(j['submitted_at'] as String? ?? '') ?? DateTime.now(),
    userName:         j['user_name']       as String?,
    usn:              j['usn']             as String?,
    passingMarks:     PassingThreshold.resolveFromJson(j),
  );

  bool get passed => PassingThreshold.isPassing(score, passingMarks);

  String get formattedTime => formatMmSs(timeTakenSeconds);

  String get grade => GradeScale.letterFor(score, passingMarks: passingMarks);

  /// Canonical display percent (score and accuracy should match from server).
  double get scorePercent => score.toDouble();
}

// ─────────────────────────────────────────────────────────────────────────────
// LEADERBOARD ENTRY
// ─────────────────────────────────────────────────────────────────────────────
class LeaderboardEntry {
  final int     rank;
  final String  userId;
  final String  userName;
  final String? usn;
  final double  score;
  final String? avatarUrl;

  const LeaderboardEntry({
    required this.rank,
    required this.userId,
    required this.userName,
    this.usn,
    required this.score,
    this.avatarUrl,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// NOTIFICATION
// ─────────────────────────────────────────────────────────────────────────────
class AppNotification {
  final String  id;
  final String  userId;
  final String  title;
  final String  body;
  final String  type;
  final bool    isRead;
  final DateTime createdAt;
  final Map<String, dynamic>? metadata;

  const AppNotification({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.type,
    this.isRead = false,
    required this.createdAt,
    this.metadata,
  });

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
    id:        j['id']         as String,
    userId:    j['user_id']    as String,
    title:     j['title']      as String,
    body:      j['body']       as String,
    type:      j['type']       as String? ?? 'system',
    isRead:    j['is_read']    as bool? ?? false,
    createdAt: DateTime.parse(j['created_at'] as String),
    metadata:  j['metadata']   as Map<String, dynamic>?,
  );
}
