import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/analytics.dart' show decodeCsvBytes;
import '../state/app_state.dart';
import 'settings_sheet.dart';
import 'theme.dart';
import 'widgets.dart';

/// Opens the system file picker and loads the chosen CSV.
Future<void> pickCsv(BuildContext context) async {
  final state = AppScope.of(context);
  try {
    const group = XTypeGroup(
      label: 'CSV',
      extensions: ['csv', 'txt'],
      mimeTypes: ['text/csv', 'text/comma-separated-values', 'application/vnd.ms-excel', 'text/plain'],
      uniformTypeIdentifiers: ['public.comma-separated-values-text', 'public.plain-text'],
    );
    final file = await openFile(acceptedTypeGroups: [group]);
    if (file == null) return;
    final text = decodeCsvBytes(await file.readAsBytes());
    await state.loadCsv(text, file.name);
  } catch (e) {
    state.toast('⚠️ Could not open that file ($e)', ms: 4200);
  }
}

Future<void> loadSample(BuildContext context) async {
  final state = AppScope.of(context);
  try {
    final text = await rootBundle.loadString('assets/data/sample.csv');
    await state.loadCsv(text, 'sample.csv');
  } catch (_) {
    state.toast('Could not load sample');
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned(
              right: 16,
              top: 10,
              child: CircleIconButton(icon: Icons.settings_outlined, tooltip: 'Settings', onTap: () => openSettingsSheet(context)),
            ),
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const LogoOrb(size: 92),
                      const SizedBox(height: 22),
                      Text.rich(
                        TextSpan(children: [
                          TextSpan(text: 'Spend', style: serif(60, letterSpacing: -1.5, height: 0.95)),
                          TextSpan(text: 'Scope', style: serif(60, letterSpacing: -1.5, height: 0.95, color: AppColors.mute, style: FontStyle.italic)),
                        ]),
                      ),
                      const SizedBox(height: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 290),
                        child: Text(
                          'Drop in a CSV of your expenses and see your month clearly.',
                          textAlign: TextAlign.center,
                          style: sans(15.5, color: AppColors.mute, height: 1.5),
                        ),
                      ),
                      const SizedBox(height: 28),
                      Tappable(
                        scale: 0.985,
                        onTap: () => pickCsv(context),
                        child: DashedBorder(
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 20),
                            decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(26)),
                            child: Column(
                              children: [
                                Container(
                                  width: 50,
                                  height: 50,
                                  decoration: const BoxDecoration(color: AppColors.ink, shape: BoxShape.circle),
                                  child: const Icon(Icons.file_upload_outlined, color: Colors.white, size: 22),
                                ),
                                const SizedBox(height: 12),
                                Text('Choose your CSV', style: sans(16, weight: FontWeight.w600)),
                                const SizedBox(height: 5),
                                Text('amount · comment · commit_time', style: sans(12.5, color: AppColors.mute)),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      GhostButton('Try with sample data', onTap: () => loadSample(context)),
                      const SizedBox(height: 22),
                      Text(
                        'Your file is analysed on this device. Only a compact summary is sent to Gemini, and only when you ask for AI insights.',
                        textAlign: TextAlign.center,
                        style: sans(12, color: AppColors.mute, height: 1.5),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
