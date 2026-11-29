Future<void> _tail = Future.value();
Future<T> withLedgerWriteLock<T>(Future<T> Function() action) {
  final operation = _tail.then((_) => action());
  _tail = operation.then<void>((_) {}, onError: (Object _, StackTrace __) {});
  return operation;
}
