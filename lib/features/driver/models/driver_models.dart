typedef JsonMap = Map<String, dynamic>;

class BranchSummary {
  const BranchSummary({required this.id, required this.name});

  final int id;
  final String name;

  factory BranchSummary.fromJson(JsonMap json) {
    return BranchSummary(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? '',
    );
  }
}

class UserAccount {
  const UserAccount({
    required this.id,
    required this.name,
    required this.email,
    required this.isActive,
    required this.branches,
  });

  final int id;
  final String name;
  final String email;
  final bool isActive;
  final List<BranchSummary> branches;

  factory UserAccount.fromJson(JsonMap json) {
    return UserAccount(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      isActive: json['is_active'] == true,
      branches: _asMapList(json['branches'])
          .map(BranchSummary.fromJson)
          .toList(growable: false),
    );
  }
}

class DriverProfile {
  const DriverProfile({
    required this.id,
    required this.userId,
    required this.name,
    required this.email,
    required this.type,
    required this.phone,
    required this.isActive,
    required this.availabilityStatus,
    required this.branches,
  });

  final int id;
  final int userId;
  final String name;
  final String email;
  final String type;
  final String? phone;
  final bool isActive;
  final String availabilityStatus;
  final List<BranchSummary> branches;

  String? get branchName => branches.isEmpty ? null : branches.first.name;

  factory DriverProfile.fromJson(JsonMap json) {
    return DriverProfile(
      id: _asInt(json['id']),
      userId: _asInt(json['user_id']),
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      type: json['type']?.toString() ?? '',
      phone: json['phone']?.toString(),
      isActive: json['is_active'] == true,
      availabilityStatus: json['availability_status']?.toString() ?? '',
      branches: _asMapList(json['branches'])
          .map(BranchSummary.fromJson)
          .toList(growable: false),
    );
  }
}

class DeliveryItem {
  const DeliveryItem({
    required this.name,
    required this.quantity,
    required this.modifiers,
  });

  final String name;
  final String quantity;
  final String modifiers;

  factory DeliveryItem.fromJson(JsonMap json) {
    final rawModifiers = json['modifiers'];
    return DeliveryItem(
      name: json['name']?.toString() ?? '',
      quantity: json['quantity']?.toString() ?? '1',
      modifiers: rawModifiers == null || rawModifiers == ''
          ? ''
          : rawModifiers is List
          ? rawModifiers.map((item) => item.toString()).join(' • ')
          : rawModifiers is Map
          ? rawModifiers.values.map((item) => item.toString()).join(' • ')
          : rawModifiers.toString(),
    );
  }
}

class DriverDelivery {
  const DriverDelivery({
    required this.id,
    required this.orderId,
    required this.orderNumber,
    required this.status,
    required this.customerName,
    required this.customerPhone,
    required this.address,
    required this.notes,
    required this.items,
    required this.createdAt,
  });

  final int id;
  final int orderId;
  final String? orderNumber;
  final String status;
  final String customerName;
  final String? customerPhone;
  final String address;
  final String? notes;
  final List<DeliveryItem> items;
  final DateTime? createdAt;

  factory DriverDelivery.fromJson(JsonMap json) {
    final customer = _asMap(json['customer']);
    return DriverDelivery(
      id: _asInt(json['id']),
      orderId: _asInt(json['order_id']),
      orderNumber: json['order_number']?.toString(),
      status: json['status']?.toString() ?? '',
      customerName: customer['name']?.toString() ?? '',
      customerPhone: customer['phone']?.toString(),
      address: customer['address']?.toString() ?? '',
      notes: customer['notes']?.toString(),
      items: _asMapList(json['order_items'])
          .map(DeliveryItem.fromJson)
          .toList(growable: false),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
    );
  }
}

class TripStop {
  const TripStop({
    required this.id,
    required this.deliveryId,
    required this.sequence,
    required this.completedAt,
    required this.removedAt,
    required this.delivery,
  });

  final int id;
  final int deliveryId;
  final int sequence;
  final DateTime? completedAt;
  final DateTime? removedAt;
  final DriverDelivery? delivery;

  bool get isCompleted => completedAt != null;
  bool get isRemoved => removedAt != null;

  factory TripStop.fromJson(JsonMap json) {
    final deliveryJson = _asMapOrNull(json['delivery']);
    return TripStop(
      id: _asInt(json['id']),
      deliveryId: _asInt(json['delivery_id']),
      sequence: _asInt(json['sequence']),
      completedAt: DateTime.tryParse(json['completed_at']?.toString() ?? ''),
      removedAt: DateTime.tryParse(json['removed_at']?.toString() ?? ''),
      delivery: deliveryJson == null
          ? null
          : DriverDelivery.fromJson(deliveryJson),
    );
  }
}

class DeliveryTrip {
  const DeliveryTrip({
    required this.id,
    required this.branchId,
    required this.status,
    required this.notes,
    required this.startedAt,
    required this.completedAt,
    required this.stops,
  });

  final int id;
  final int branchId;
  final String status;
  final String? notes;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final List<TripStop> stops;

  List<TripStop> get activeStops {
    final result = stops.where((stop) => !stop.isRemoved).toList()
      ..sort((first, second) => first.sequence.compareTo(second.sequence));
    return result;
  }

  TripStop? get nextStop {
    for (final stop in activeStops) {
      if (!stop.isCompleted) {
        return stop;
      }
    }
    return null;
  }

  int get completedStopCount =>
      activeStops.where((stop) => stop.isCompleted).length;

  factory DeliveryTrip.fromJson(JsonMap json) {
    return DeliveryTrip(
      id: _asInt(json['id']),
      branchId: _asInt(json['branch_id']),
      status: json['status']?.toString() ?? '',
      notes: json['notes']?.toString(),
      startedAt: DateTime.tryParse(json['started_at']?.toString() ?? ''),
      completedAt: DateTime.tryParse(json['completed_at']?.toString() ?? ''),
      stops: _asMapList(json['stops'])
          .map(TripStop.fromJson)
          .toList(growable: false),
    );
  }
}

class DriverNotification {
  const DriverNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.isRead,
    required this.createdAt,
    required this.entity,
  });

  final int id;
  final String type;
  final String title;
  final String message;
  final bool isRead;
  final DateTime? createdAt;
  final JsonMap? entity;

  factory DriverNotification.fromJson(JsonMap json) {
    return DriverNotification(
      id: _asInt(json['id']),
      type: json['type']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
      isRead: json['is_read'] == true,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      entity: _asMapOrNull(json['entity']),
    );
  }
}

int _asInt(Object? value) {
  if (value is int) {
    return value;
  }
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

JsonMap _asMap(Object? value) => _asMapOrNull(value) ?? {};

JsonMap? _asMapOrNull(Object? value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    return value.map((key, item) => MapEntry(key.toString(), item));
  }
  return null;
}

List<JsonMap> _asMapList(Object? value) {
  if (value is! List) {
    return const [];
  }

  return value.map(_asMapOrNull).whereType<JsonMap>().toList(growable: false);
}
