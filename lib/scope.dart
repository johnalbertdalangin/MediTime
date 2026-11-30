import 'package:flutter/material.dart';
import 'store.dart';

class StoreScope extends InheritedNotifier<MediStore> {
  const StoreScope({Key? key, required MediStore store, required Widget child})
      : super(key:key, notifier:store, child:child);

  static MediStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
