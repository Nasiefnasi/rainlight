enum SplashPhase { splash, welcome, ready }

class WelcomePage {
  final String title, description, arabicTitle, arabicDescription;
  const WelcomePage(
    this.title,
    this.description,
    this.arabicTitle,
    this.arabicDescription,
  );
}

const welcomePages = [
  WelcomePage(
    'Meet Rainlight',
    'We bring events to life, from the first concept to the final installation.',
    'تعرّف على رين لايت',
    'نحوّل الفعاليات إلى واقع، من الفكرة الأولى إلى التركيب النهائي.',
  ),
  WelcomePage(
    'From 3D to branding',
    'Our 3D team shapes the space. Once the design is approved, graphic designers adapt the branding for every surface.',
    'من التصميم إلى الهوية البصرية',
    'يصمّم فريقنا المساحة ثلاثية الأبعاد، ثم يطبّق مصممو الجرافيك الهوية على كل سطح بعد اعتماد التصميم.',
  ),
  WelcomePage(
    'Your part in the event',
    'Your workspace shows the decisions, tasks and handoffs that belong to your role.',
    'دورك في الفعالية',
    'تعرض مساحة عملك القرارات والمهام وعمليات التسليم الخاصة بدورك.',
  ),
];
