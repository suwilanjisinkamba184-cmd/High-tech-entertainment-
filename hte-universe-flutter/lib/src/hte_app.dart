import 'package:material_ui/material_ui.dart';

import 'hte_shell.dart';
import 'hte_theme.dart';

class HteApp extends StatelessWidget {
  const HteApp({required this.backendConfigured, this.textScaler, super.key});

  final bool backendConfigured;
  final TextScaler? textScaler;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HTE Universe',
      debugShowCheckedModeBanner: false,
      theme: HteTheme.dark,
      builder: (context, child) {
        final content = child ?? const SizedBox.shrink();
        final scaler = textScaler;
        if (scaler == null) return content;
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: scaler),
          child: content,
        );
      },
      home: HteShell(backendConfigured: backendConfigured),
    );
  }
}
