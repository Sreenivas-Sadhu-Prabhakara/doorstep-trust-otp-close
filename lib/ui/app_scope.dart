/// Hands the store and the camera down the widget tree.
library;

import 'package:flutter/material.dart';

import '../data/doorstep_store.dart';
import '../data/photo_capture.dart';

class StoreScope extends InheritedNotifier<DoorstepStore> {
  const StoreScope({
    required DoorstepStore super.notifier,
    required super.child,
    super.key,
  });

  static DoorstepStore of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<StoreScope>();
    assert(scope?.notifier != null, 'StoreScope is missing above this widget');
    return scope!.notifier!;
  }
}

class CameraScope extends InheritedWidget {
  const CameraScope({required this.camera, required super.child, super.key});

  final PhotoCapture camera;

  static PhotoCapture of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<CameraScope>();
    assert(scope != null, 'CameraScope is missing above this widget');
    return scope!.camera;
  }

  @override
  bool updateShouldNotify(CameraScope oldWidget) => camera != oldWidget.camera;
}
