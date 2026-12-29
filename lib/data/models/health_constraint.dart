enum ConstraintCategory { allergy, medical, dietary }

class HealthConstraint {
  final String id;
  final String code;
  final String name;
  final ConstraintCategory category;

  const HealthConstraint({
    required this.id,
    required this.code,
    required this.name,
    required this.category,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'code': code,
        'name': name,
        'category': category.name,
      };

  factory HealthConstraint.fromMap(Map<String, dynamic> map) =>
      HealthConstraint(
        id: map['id'] as String,
        code: map['code'] as String,
        name: map['name'] as String,
        category: ConstraintCategory.values.byName(map['category'] as String),
      );
}
