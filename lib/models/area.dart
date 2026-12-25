/// A state + district pair, as chosen from the built-in list or typed in via
/// "Other". Empty strings mean "not chosen".
class Area {
  const Area({this.state = '', this.district = ''});

  final String state;
  final String district;

  static const Area empty = Area();

  bool get isComplete =>
      state.trim().length >= 2 && district.trim().length >= 2;

  /// "Sitamarhi, Bihar" (or whichever part is known).
  String get label {
    final parts = [district.trim(), state.trim()].where((p) => p.isNotEmpty);
    return parts.join(', ');
  }

  Area copyWith({String? state, String? district}) =>
      Area(state: state ?? this.state, district: district ?? this.district);

  @override
  bool operator ==(Object other) =>
      other is Area && other.state == state && other.district == district;

  @override
  int get hashCode => Object.hash(state, district);
}
