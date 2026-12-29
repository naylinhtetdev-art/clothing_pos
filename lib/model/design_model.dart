import 'size_model.dart';

class DesignModel {
  final String id;
  final String name;
  final List<SizeModel> sizes;

  const DesignModel({
    required this.id,
    required this.name,
    this.sizes = const [],
  });

  factory DesignModel.fromMap(Map<String, dynamic> map) {
    final sizes = map['sizes'];
    return DesignModel(
      id: map['id'] as String? ?? '',
      name: map['name'] as String? ?? '',
      sizes: sizes is Iterable
          ? sizes
                .whereType<Map>()
                .map(
                  (size) => SizeModel.fromMap(Map<String, dynamic>.from(size)),
                )
                .toList()
          : const [],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'sizes': sizes.map((size) => size.toMap()).toList(),
    };
  }
}
