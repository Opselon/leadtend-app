import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/app.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:material_ui/material_ui.dart';

/// Composition root: installs the Riverpod scope and starts the app.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(retry: noProviderRetry, child: LeadTendApp()));
}
