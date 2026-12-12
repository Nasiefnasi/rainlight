import '../../../models/domain.dart';

enum EntryPage { role, language, form }

const introSeenKey = 'access.intro.completed.v1';
const createIntentKey = 'access.entry.create.v1';
const lastVerifiedRoleKey = 'access.lastVerifiedRole.v1';

const accessMessagesAr = <String, String>{
  'This test account is ready. Choose Sign in.':
      'الحساب التجريبي جاهز. اختر تسجيل الدخول.',
  'Account created. Sign in to continue.':
      'تم إنشاء الحساب. سجّل الدخول للمتابعة.',
  'Check your username or email and password.':
      'تحقق من اسم المستخدم أو البريد الإلكتروني وكلمة المرور.',
  'Choose your assigned section, or contact your administrator.':
      'اختر الدور المخصص لك أو تواصل مع المسؤول.',
  'Your company administrator must assign this section to your email.':
      'يجب أن يربط المسؤول هذا الدور ببريدك الإلكتروني.',
  'This username is already in use. Sign in or choose another.':
      'اسم المستخدم مستخدم بالفعل. سجّل الدخول أو اختر اسمًا آخر.',
  'Your account already exists. Choose Sign in.':
      'لديك حساب بالفعل. اختر تسجيل الدخول.',
  'Wait one minute before requesting another code.':
      'انتظر دقيقة قبل طلب رمز آخر.',
  'Incorrect verification code.': 'رمز التحقق غير صحيح.',
  'Code expired. Start sign-in again.':
      'انتهت صلاحية الرمز. سجّل الدخول مجددًا.',
  'Verification expired. Start sign-in again.':
      'انتهت صلاحية التحقق. سجّل الدخول مجددًا.',
  'A newer code was requested. Start sign-in again.':
      'تم طلب رمز أحدث. سجّل الدخول مجددًا.',
  'Start sign-in again.': 'سجّل الدخول مجددًا.',
  'Start sign-in again to request a new code.':
      'سجّل الدخول مجددًا لطلب رمز جديد.',
  'Choose your profile photo.': 'اختر صورتك الشخصية.',
  'Enter your email address to reset your password.':
      'أدخل بريدك الإلكتروني لإعادة تعيين كلمة المرور.',
  'A new code was sent.': 'أُرسل رمز جديد.',
  'If this email has an account, use the password reset email.':
      'إذا كان لهذا البريد حساب فستصلك رسالة لإعادة تعيين كلمة المرور.',
  'Use the password reset link in the local Firebase Auth emulator output.':
      'استخدم رابط إعادة تعيين كلمة المرور في محاكي Firebase المحلي.',
  'No active access matches these details. Contact your manager.':
      'لا توجد صلاحية سارية لهذه البيانات. تواصل مع مديرك.',
  'Check the mobile number or SMS code and try again.':
      'تحقق من رقم الجوال أو رمز الرسالة وحاول مجددًا.',
  'Verify this mobile number again.': 'تحقق من رقم الجوال مجددًا.',
  'Too many requests. Please try again later.':
      'طلبات كثيرة. حاول مرة أخرى لاحقًا.',
  'Choose a photo under 8 MB.': 'اختر صورة بحجم أقل من ٨ ميغابايت.',
  'Choose a smaller photo.': 'اختر صورة أصغر.',
  'Choose a readable JPEG, PNG or WebP photo.':
      'اختر صورة صالحة بصيغة JPEG أو PNG أو WebP.',
  'This username is taken. Choose another.':
      'اسم المستخدم مستخدم. اختر اسمًا آخر.',
  'Cannot reach the Rainlight account service. Check the connection and try again.':
      'تعذر الاتصال بخدمة حسابات رين لايت. تحقق من اتصالك وحاول مجددًا.',
};

// Shared credentials for the isolated demo-rainlight fixture.
const localTestUsername = 'abcd';
const localTestEmail = 'abcd@gmail.com';
const localTestPassword = '12345678';
const localTestCode = '0000';

const signupRoles = <Role, Label>{
  Role.superAdmin: Label(
    'Organization controls, approvals and access',
    'إدارة المؤسسة والموافقات والصلاحيات',
  ),
  Role.admin: Label(
    'Review requests and monitor project stages',
    'مراجعة الطلبات ومتابعة مراحل المشاريع',
  ),
  Role.manager: Label(
    'Run shows, milestones and project delivery',
    'إدارة الفعاليات ومراحل تسليم المشاريع',
  ),
  Role.teamLeader: Label(
    'Crew assignments and site readiness',
    'توزيع مهام الفريق وتجهيز الموقع',
  ),
  Role.employee: Label(
    'Your shift, tasks and daily work reports',
    'وردياتك ومهامك وتقارير عملك اليومية',
  ),
  Role.client: Label(
    'Shared projects and artwork approvals',
    'المشاريع المشتركة واعتماد التصاميم',
  ),
  Role.designer3d: Label(
    'Space models, renders and 3D approvals',
    'نماذج المساحات والإخراج واعتماد التصاميم ثلاثية الأبعاد',
  ),
  Role.graphicDesigner: Label(
    'Branding, artwork and print production',
    'الهوية البصرية والتصاميم وإنتاج المطبوعات',
  ),
  Role.sales: Label(
    'Opportunities, proposals and follow-ups',
    'الفرص وعروض الأسعار والمتابعات',
  ),
  Role.hr: Label(
    'Attendance, leave requests and people records',
    'الحضور وطلبات الإجازة وسجلات الموظفين',
  ),
  Role.outsideEmployee: Label(
    'Temporary event assignments from your manager',
    'مهام مؤقتة في الفعاليات يحددها مديرك',
  ),
};
