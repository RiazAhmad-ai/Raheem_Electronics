class Customer {
  const Customer({
    this.id,
    required this.name,
    this.phone = '',
    this.address = '',
    required this.createdAt,
  });

  final int? id;
  final String name;
  final String phone;
  final String address;
  final DateTime createdAt;

  Customer copyWith({
    int? id,
    String? name,
    String? phone,
    String? address,
    DateTime? createdAt,
  }) {
    return Customer(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
