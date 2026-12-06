/// Which kind of printer a remembered device is.
enum PrinterKind { b1, zebra }

/// A remembered printer: its kind, platform address and display name.
class PrinterRef {
  const PrinterRef({required this.kind, required this.id, required this.name});

  final PrinterKind kind;
  final String id;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is PrinterRef && other.kind == kind && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(kind, id, name);

  @override
  String toString() => 'PrinterRef(${kind.name}, $id, $name)';
}
