import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/app.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:material_ui/material_ui.dart';

/// Composition root: installs the Riverpod scope and starts the app.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Edge-to-edge on every platform that supports it: the app draws
  // behind transparent status/navigation bars and the app frame
  // (LtAppFrame) keeps every route clear of the system insets.
  // Android targetSdk already forces this; opting in explicitly keeps
  // behavior identical across OS versions instead of depending on it.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const ProviderScope(retry: noProviderRetry, child: LeadTendApp()));
}
