import '../../features/authentication/models/auth_user.dart';
import '../../features/class_details/models/class_detail.dart';
import '../../features/class_details/models/enrolled_student.dart';
import '../../features/teacher_classes/models/class_summary.dart';

/// Shared in-memory store backing mock repositories so changes across features stay consistent
/// until Firebase Auth and Cloud Firestore implementations are plugged in.
class MockClassTrackStore {
  final Map<String, StoredAccount> accountsByEmail =
      <String, StoredAccount>{};
  final List<ClassSummary> classes = <ClassSummary>[];
  final Map<String, List<EnrolledStudent>> rosterByClassId =
      <String, List<EnrolledStudent>>{};

  AuthUser? currentUser;

  MockClassTrackStore({bool seedInitialData = true}) {
    if (seedInitialData) {
      _seed();
    }
  }

  void _seed() {
    const AuthUser student = AuthUser(
      uid: 'student_20231408',
      fullName: 'Tariq Mansour',
      role: UserRole.student,
      academicId: '20231408',
      email: 'tariq.mansour@nctu.edu.eg',
    );
    const AuthUser teacher = AuthUser(
      uid: 'teacher_fac_1042',
      fullName: 'Dr. Karim El-Sayed',
      role: UserRole.teacher,
      academicId: 'FAC-1042',
      email: 'karim.elsayed@nctu.edu.eg',
    );

    accountsByEmail[student.email] = const StoredAccount(
      user: student,
      password: null,
    );
    accountsByEmail[teacher.email] = const StoredAccount(
      user: teacher,
      password: null,
    );

    classes.addAll(<ClassSummary>[
      const ClassSummary(
        id: 'class_cs402',
        courseCode: 'CS402',
        courseName: 'Mobile Programming II',
        section: 'Section A',
        joinCode: 'CT-8492',
        enrolledCount: 34,
        hasActiveSession: true,
        activeSessionRemaining: Duration(minutes: 1, seconds: 18),
        teacherId: 'teacher_fac_1042',
        teacherName: 'Dr. Karim El-Sayed',
        teacherAcademicId: 'FAC-1042',
      ),
      const ClassSummary(
        id: 'class_it310',
        courseCode: 'IT310',
        courseName: 'Embedded Systems',
        section: 'Section B',
        joinCode: 'CT-5120',
        enrolledCount: 28,
        hasActiveSession: false,
        teacherId: 'teacher_fac_1042',
        teacherName: 'Dr. Karim El-Sayed',
        teacherAcademicId: 'FAC-1042',
      ),
      const ClassSummary(
        id: 'class_se204',
        courseCode: 'SE204',
        courseName: 'Software Engineering',
        section: 'Section A',
        joinCode: 'CT-3914',
        enrolledCount: 41,
        hasActiveSession: false,
        teacherId: 'teacher_fac_1042',
        teacherName: 'Dr. Karim El-Sayed',
        teacherAcademicId: 'FAC-1042',
      ),
    ]);

    rosterByClassId['class_cs402'] = const <EnrolledStudent>[
      EnrolledStudent(
        id: 'student_20231408',
        classId: 'class_cs402',
        fullName: 'Tariq Mansour',
        studentId: '20231408',
        attendancePercent: 92,
      ),
      EnrolledStudent(
        id: 'student_20231192',
        classId: 'class_cs402',
        fullName: 'Nourhan Adel',
        studentId: '20231192',
        attendancePercent: 100,
      ),
      EnrolledStudent(
        id: 'student_20231654',
        classId: 'class_cs402',
        fullName: 'Youssef Ibrahim',
        studentId: '20231654',
        attendancePercent: 85,
      ),
      EnrolledStudent(
        id: 'student_20231088',
        classId: 'class_cs402',
        fullName: 'Salma Hassan',
        studentId: '20231088',
        attendancePercent: 92,
      ),
    ];
    rosterByClassId['class_it310'] = const <EnrolledStudent>[
      EnrolledStudent(
        id: 'student_20231408',
        classId: 'class_it310',
        fullName: 'Tariq Mansour',
        studentId: '20231408',
        attendancePercent: 92,
      ),
    ];
  }

  StoredAccount? findAccount(String email) {
    return accountsByEmail[email.trim().toLowerCase()];
  }

  void registerAccount(AuthUser user, String password) {
    accountsByEmail[user.email.trim().toLowerCase()] = StoredAccount(
      user: user,
      password: password,
    );
    currentUser = user;
  }

  ClassDetail? findClassDetail(String classId) {
    final int index = classes.indexWhere((ClassSummary c) => c.id == classId);
    if (index == -1) return null;
    final ClassSummary summary = classes[index];
    return ClassDetail(
      summary: summary,
      enrolledStudents:
          rosterByClassId[summary.id] ?? const <EnrolledStudent>[],
    );
  }

  String generateNextJoinCode() {
    int candidate = 1000 + ((classes.length * 1379 + 2451) % 8999);
    while (classes.any(
      (ClassSummary item) => item.joinCode == 'CT-$candidate',
    )) {
      candidate = 1000 + ((candidate + 73) % 8999);
    }
    return 'CT-$candidate';
  }
}

class StoredAccount {
  final AuthUser user;

  /// Null indicates a pre-seeded demo account that accepts any valid-length password in demo mode.
  final String? password;

  const StoredAccount({
    required this.user,
    required this.password,
  });

  bool matchesPassword(String input) {
    if (password == null) return input.length >= 6;
    return password == input;
  }
}
