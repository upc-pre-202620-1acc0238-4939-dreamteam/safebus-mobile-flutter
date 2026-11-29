import 'package:flutter/material.dart';

import 'app/app_dependencies.dart';
import 'app/safebus_app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(SafeBusApp(dependencies: AppDependencies.create()));
}
