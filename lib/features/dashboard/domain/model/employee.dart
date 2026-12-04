class Employee {
  final String id;
  final String name;
  final String department;

  const Employee({required this.id, required this.name, required this.department});

  factory Employee.fromJson(Map<String, dynamic> json) {
    return Employee(
      id: json['id'] as String,
      name: json['name'] as String,
      department: json['department'] as String,
    );
  }
}
