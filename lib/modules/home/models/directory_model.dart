import '../../../models/domain.dart';

enum ContactDepartment {
  design(Label('Design', 'التصميم')),
  sales(Label('Sales', 'المبيعات')),
  operations(Label('Event operations', 'عمليات الفعاليات')),
  production(Label('Production', 'الإنتاج')),
  people(Label('People & HR', 'الأفراد والموارد البشرية')),
  other(Label('Other', 'أخرى'));

  final Label title;
  const ContactDepartment(this.title);

  static ContactDepartment forMember(Member member) {
    final name = member.department.toLowerCase();
    if (name.contains('design') ||
        name.contains('branding') ||
        name.contains('studio')) {
      return design;
    }
    if (name.contains('sales')) return sales;
    if (name.contains('production') || name.contains('print')) {
      return production;
    }
    if (name == 'hr' ||
        name.contains('human resources') ||
        name.contains('people')) {
      return people;
    }
    if (name.contains('operations') ||
        name.contains('project') ||
        name.contains('crew')) {
      return operations;
    }
    return switch (member.role) {
      Role.designer3d || Role.graphicDesigner => design,
      Role.sales => sales,
      Role.hr => people,
      Role.manager || Role.teamLeader || Role.outsideEmployee => operations,
      _ => other,
    };
  }
}

class DirectoryContact {
  final String id, name, rank, email, phone;
  final Label job;
  final ContactDepartment department;
  final ({bool strip, int column, int row})? portrait;
  final Member? member;
  final Uri? link, photoLink;

  const DirectoryContact({
    required this.id,
    required this.name,
    required this.department,
    required this.job,
    this.rank = '',
    this.email = '',
    this.phone = '',
    this.portrait,
    this.member,
    this.link,
    this.photoLink,
  });

  factory DirectoryContact.workspace(Member member, Entry? record) {
    String field(String key) => record?.fields[key]?.toString().trim() ?? '';
    Uri? httpsLink(String key) {
      final uri = Uri.tryParse(field(key));
      return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
          ? uri
          : null;
    }

    return DirectoryContact(
      id: member.uid,
      name: member.name,
      job: member.role.label,
      department: ContactDepartment.forMember(member),
      rank: field('rank'),
      phone: field('phone'),
      email: member.email,
      member: member,
      link: httpsLink('contactLink'),
      photoLink: httpsLink('photoLink'),
    );
  }
}

List<DirectoryContact> sampleDirectory(List<Member> team) {
  final members = {for (final member in team) member.uid: member};
  return [
    for (final (id, name, department, job, rank, strip, column, row) in const [
      (
        'raya',
        'Raya Saleh',
        ContactDepartment.design,
        Label('3D Designer', 'مصمم ثلاثي الأبعاد'),
        'Lead',
        false,
        0,
        0,
      ),
      (
        'designer3d',
        'Rayan',
        ContactDepartment.design,
        Label('3D Designer', 'مصمم ثلاثي الأبعاد'),
        'Associate',
        false,
        1,
        0,
      ),
      (
        'graphicDesigner',
        'Lina Mansour',
        ContactDepartment.design,
        Label('Graphic Designer · Branding', 'مصممة الهوية البصرية'),
        'Lead',
        true,
        0,
        0,
      ),
      (
        'sara-malik',
        'Sara Malik',
        ContactDepartment.sales,
        Label('Account Executive', 'مسؤولة حسابات'),
        'Senior',
        true,
        2,
        0,
      ),
      (
        'adam-saleh',
        'Adam Saleh',
        ContactDepartment.sales,
        Label('Sales Executive', 'مسؤول مبيعات'),
        'Associate',
        false,
        2,
        0,
      ),
      (
        'noor-faris',
        'Noor Faris',
        ContactDepartment.sales,
        Label('Sales Executive', 'مسؤول مبيعات'),
        'Associate',
        false,
        3,
        0,
      ),
      (
        'omar-nasser',
        'Omar Nasser',
        ContactDepartment.operations,
        Label('Site Team Leader', 'قائد فريق الموقع'),
        'Lead',
        true,
        1,
        0,
      ),
      (
        'samira-ali',
        'Samira Ali',
        ContactDepartment.operations,
        Label('Project Manager', 'مديرة مشاريع'),
        'Manager',
        false,
        0,
        1,
      ),
      (
        'amir-khan',
        'Amir Khan',
        ContactDepartment.production,
        Label('Print Production Lead', 'قائد إنتاج المطبوعات'),
        'Lead',
        false,
        1,
        1,
      ),
      (
        'nadia-rahman',
        'Nadia Rahman',
        ContactDepartment.people,
        Label('HR Coordinator', 'منسقة الموارد البشرية'),
        'Associate',
        false,
        2,
        1,
      ),
    ])
      DirectoryContact(
        id: id,
        name: members[id]?.name ?? name,
        department: department,
        job: job,
        rank: rank,
        portrait: (strip: strip, column: column, row: row),
        member: members[id],
      ),
  ];
}
