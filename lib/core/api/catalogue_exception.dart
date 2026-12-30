/// A catalogue failure that can be shown without exposing implementation details.
class CatalogueException implements Exception {
  const CatalogueException(this.message);
  final String message;
  @override
  String toString() => message;
}
