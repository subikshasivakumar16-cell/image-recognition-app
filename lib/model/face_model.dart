class User {
  String name;
  final String id;
  final List<double> vectorList;

  User(this.name, this.vectorList, {String? id})
      : this.id = id ?? DateTime.now().millisecondsSinceEpoch.toString();

  User copyWith({List<double>? list}) {
    return User(name, list ?? vectorList, id: id);
  }
}
