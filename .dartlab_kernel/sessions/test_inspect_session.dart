import 'dart:async';
import 'dart:io';
void main() async {
  print("READY");
  final completer = Completer<void>();
  stdin.listen((data) {}, onDone: () => completer.complete());
  await completer.future;
}
void dummy() {
  int x = ; // syntax error
}
