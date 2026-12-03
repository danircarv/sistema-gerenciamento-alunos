module Web.Routes where
import IHP.RouterPrelude
import Generated.Types
import Web.Types

[routes|StaticController
GET /    WelcomeAction
|]

[routes|PrivacyController
GET /Privacidade PrivacyAction
|]

[routes|AuditEventsController
GET /Auditoria AuditEventsAction
|]

[routes|SessionsController
GET /NewSession NewSessionAction
POST /CreateSession CreateSessionAction
DELETE /DeleteSession DeleteSessionAction
|]

[routes|UsersController
GET /Users UsersAction
GET /NewUser NewUserAction
POST /CreateUser CreateUserAction
GET /EditUser?userId EditUserAction
POST /UpdateUser?userId UpdateUserAction
DELETE /DeleteUser?userId DeleteUserAction
|]

[routes|StudentsController
GET /Students StudentsAction
GET /NewStudent NewStudentAction
POST /CreateStudent CreateStudentAction
GET /ShowStudent?studentId ShowStudentAction
GET /EditStudent?studentId EditStudentAction
POST /UpdateStudent?studentId UpdateStudentAction
DELETE /DeleteStudent?studentId DeleteStudentAction
GET /ExportStudent?studentId ExportStudentAction
DELETE /AnonymizeStudent?studentId AnonymizeStudentAction
|]

[routes|CoursesController
GET /Courses CoursesAction
GET /NewCourse NewCourseAction
POST /CreateCourse CreateCourseAction
GET /ShowCourse?courseId ShowCourseAction
GET /EditCourse?courseId EditCourseAction
POST /UpdateCourse?courseId UpdateCourseAction
DELETE /DeleteCourse?courseId DeleteCourseAction
|]

[routes|EnrollmentsController
GET /Enrollments EnrollmentsAction
GET /NewEnrollment NewEnrollmentAction
POST /CreateEnrollment CreateEnrollmentAction
GET /ShowEnrollment?enrollmentId ShowEnrollmentAction
GET /NewTransfer?enrollmentId NewTransferAction
POST /CreateTransfer?enrollmentId CreateTransferAction
DELETE /DeleteEnrollment?enrollmentId DeleteEnrollmentAction
|]

[routes|GradesController
GET /Grades GradesAction
GET /NewGrade NewGradeAction
POST /CreateGrade CreateGradeAction
GET /ShowGrade?gradeId ShowGradeAction
GET /EditGrade?gradeId EditGradeAction
POST /UpdateGrade?gradeId UpdateGradeAction
DELETE /DeleteGrade?gradeId DeleteGradeAction
|]

