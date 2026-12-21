import 'dart:io';

/// Scans `lib/` for UI, File/Architecture, and Logic/Validation upgrade
/// opportunities and writes a structured Markdown report to
/// `docs/UPGRADE_AUDIT_REPORT.md`.
///
/// Run with:
/// ```sh
/// dart run tool/audit_upgrades.dart
/// ```
void main() {
  final libDir = Directory('lib');
  if (!libDir.existsSync()) {
    stderr.writeln('Error: lib/ directory not found in ${Directory.current.path}');
    exitCode = 1;
    return;
  }

  final dartFiles = libDir
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  final uiEntries = <_FileUiAudit>[];
  final fileEntries = <_FileArchAudit>[];
  final logicEntries = <_FileLogicAudit>[];

  final colorRegex = RegExp(r'Color\(\s*0x[0-9A-Fa-f]+\s*\)');
  final fontSizeRegex = RegExp(r'fontSize\s*:\s*[0-9]');
  final shrinkWrapRegex = RegExp(r'shrinkWrap\s*:\s*true');
  final contextWatchRegex = RegExp(r'context\.watch<');
  final textFormFieldRegex = RegExp(r'\bTextFormField\s*\(');
  final validatorRegex = RegExp(r'\bvalidator\s*:');
  final onChangedSetStateRegex = RegExp(r'onChanged\s*:[^;{}]*setState\s*\(');
  final silentCatchRegex = RegExp(r'catch\s*\([^)]*\)\s*\{\s*\}');

  var totalLines = 0;

  for (final file in dartFiles) {
    final relativePath = file.path.replaceAll('\\', '/');
    final content = file.readAsStringSync();
    final lines = content.split('\n');
    totalLines += lines.length;

    final isThemeCore = relativePath == 'lib/theme/app_colors.dart' ||
        relativePath == 'lib/theme/app_theme.dart' ||
        relativePath == 'lib/theme/app_design_tokens.dart';
    final isPdfLibrary = relativePath == 'lib/services/pdf_invoice_builder.dart';
    final colorLines = <int>[];
    final fontSizeLines = <int>[];
    final shrinkWrapLines = <int>[];

    final watchLines = <int>[];

    final unvalidatedFormFieldLines = <int>[];
    final onChangedSetStateLines = <int>[];
    final silentCatchLines = <int>[];

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final lineNum = i + 1;
      final trimmed = line.trimLeft();
      if (trimmed.startsWith('//')) continue;

      if (!isThemeCore && colorRegex.hasMatch(line)) {
        colorLines.add(lineNum);
      }
      if (!isPdfLibrary && fontSizeRegex.hasMatch(line)) {
        fontSizeLines.add(lineNum);
      }
      if (shrinkWrapRegex.hasMatch(line)) {
        shrinkWrapLines.add(lineNum);
      }
      if (contextWatchRegex.hasMatch(line)) {
        watchLines.add(lineNum);
      }
      if (silentCatchRegex.hasMatch(line)) {
        silentCatchLines.add(lineNum);
      }
    }

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.trimLeft().startsWith('//')) continue;
      if (textFormFieldRegex.hasMatch(line)) {
        final end = (i + 28) < lines.length ? i + 28 : lines.length;
        final block = lines.sublist(i, end).join('\n');
        if (!validatorRegex.hasMatch(block)) {
          unvalidatedFormFieldLines.add(i + 1);
        }
      }
    }

    for (final match in onChangedSetStateRegex.allMatches(content)) {
      final lineNum = '\n'.allMatches(content.substring(0, match.start)).length + 1;
      final contextStart = (lineNum - 14) < 0 ? 0 : lineNum - 14;
      final preceding = lines.sublist(contextStart, lineNum - 1).join('\n');
      final isToggleWidget = preceding.contains('Switch(') ||
          preceding.contains('SwitchListTile(') ||
          preceding.contains('Checkbox(') ||
          preceding.contains('CheckboxListTile(') ||
          preceding.contains('Radio<') ||
          preceding.contains('DropdownButton');
      if (!isToggleWidget) {
        onChangedSetStateLines.add(lineNum);
      }
    }

    for (final match in silentCatchRegex.allMatches(content)) {
      final lineNum = '\n'.allMatches(content.substring(0, match.start)).length + 1;
      if (!silentCatchLines.contains(lineNum)) {
        silentCatchLines.add(lineNum);
      }
    }
    silentCatchLines.sort();

    if (colorLines.isNotEmpty ||
        fontSizeLines.isNotEmpty ||
        shrinkWrapLines.isNotEmpty) {
      uiEntries.add(
        _FileUiAudit(
          path: relativePath,
          colorLines: colorLines,
          fontSizeLines: fontSizeLines,
          shrinkWrapLines: shrinkWrapLines,
        ),
      );
    }

    if (lines.length > 1000 || watchLines.length >= 2) {
      fileEntries.add(
        _FileArchAudit(
          path: relativePath,
          lineCount: lines.length,
          watchLines: watchLines,
        ),
      );
    }

    if (unvalidatedFormFieldLines.isNotEmpty ||
        onChangedSetStateLines.isNotEmpty ||
        silentCatchLines.isNotEmpty) {
      logicEntries.add(
        _FileLogicAudit(
          path: relativePath,
          unvalidatedFormFieldLines: unvalidatedFormFieldLines,
          onChangedSetStateLines: onChangedSetStateLines,
          silentCatchLines: silentCatchLines,
        ),
      );
    }
  }

  uiEntries.sort((a, b) => b.totalScore.compareTo(a.totalScore));
  fileEntries.sort((a, b) => b.lineCount.compareTo(a.lineCount));
  logicEntries.sort((a, b) => b.totalScore.compareTo(a.totalScore));

  final totalColors = uiEntries.fold<int>(0, (s, e) => s + e.colorLines.length);
  final totalFontSizes = uiEntries.fold<int>(0, (s, e) => s + e.fontSizeLines.length);
  final totalShrinkWraps = uiEntries.fold<int>(0, (s, e) => s + e.shrinkWrapLines.length);
  final totalMissingValidators = logicEntries.fold<int>(0, (s, e) => s + e.unvalidatedFormFieldLines.length);
  final totalOnChangedSetState = logicEntries.fold<int>(0, (s, e) => s + e.onChangedSetStateLines.length);
  final totalSilentCatch = logicEntries.fold<int>(0, (s, e) => s + e.silentCatchLines.length);
  final oversizedCount = fileEntries.where((e) => e.lineCount > 1000).length;

  final buf = StringBuffer()
    ..writeln('# Automated Upgrade & Code Health Report — OM Mavtar Group Khata Book')
    ..writeln()
    ..writeln('> **Auto-generated** by [`tool/audit_upgrades.dart`](../tool/audit_upgrades.dart) on `${DateTime.now().toIso8601String().split('.').first}`.')
    ..writeln('> Re-run anytime with `dart run tool/audit_upgrades.dart`.')
    ..writeln()
    ..writeln('## Summary Snapshot')
    ..writeln()
    ..writeln('| Category | Metric | Count | Status |')
    ..writeln('| :--- | :--- | ---: | :--- |')
    ..writeln('| Codebase | Dart files scanned in `lib/` | ${dartFiles.length} | Info |')
    ..writeln('| Codebase | Total lines in `lib/` | $totalLines | Info |')
    ..writeln('| UI Upgrade | Hardcoded `Color(0x...)` outside core theme | $totalColors | ${totalColors == 0 ? 'Clean' : 'Needs Tokenization'} |')
    ..writeln('| UI Upgrade | Hardcoded `fontSize:` overrides | $totalFontSizes | ${totalFontSizes == 0 ? 'Clean' : 'Needs Tokenization'} |')
    ..writeln('| UI Upgrade | `shrinkWrap: true` lists | $totalShrinkWraps | ${totalShrinkWraps == 0 ? 'Clean' : 'Perf Risk'} |')
    ..writeln('| Architecture | Oversized files (`> 1,000` lines) | $oversizedCount | ${oversizedCount == 0 ? 'Clean' : 'Split Target'} |')
    ..writeln('| Logic / Validation | `TextFormField` missing `validator:` | $totalMissingValidators | ${totalMissingValidators == 0 ? 'Clean' : 'Needs Guard'} |')
    ..writeln('| Logic / Validation | `onChanged:` calling `setState(` directly | $totalOnChangedSetState | ${totalOnChangedSetState == 0 ? 'Clean' : 'Typing Rebuild Risk'} |')
    ..writeln('| Logic / Validation | Silent `catch (...) {}` blocks | $totalSilentCatch | ${totalSilentCatch == 0 ? 'Clean' : 'Error Swallowing'} |')
    ..writeln()
    ..writeln('## 1. Oversized / Broad `context.watch` Files')
    ..writeln()
    ..writeln('| File | Lines | `context.watch` | Recommended Action |')
    ..writeln('| :--- | ---: | ---: | :--- |');

  for (final e in fileEntries) {
    final actions = <String>[];
    if (e.lineCount > 1000) actions.add('Split into focused modules');
    if (e.watchLines.length >= 2) actions.add('Narrow `context.watch` (${e.watchLines.map((l) => 'L$l').join(', ')})');
    buf.writeln('| [${e.path}](../${e.path}) | ${e.lineCount} | ${e.watchLines.length} | ${actions.join('; ')} |');
  }

  buf
    ..writeln()
    ..writeln('## 2. UI Tokenization Targets')
    ..writeln()
    ..writeln('| File | `Color(0x...)` | `fontSize:` | `shrinkWrap` | Sample Lines |')
    ..writeln('| :--- | ---: | ---: | ---: | :--- |');

  for (final e in uiEntries.take(40)) {
    final samples = <String>[];
    if (e.colorLines.isNotEmpty) samples.add('Color: ${_formatLineSample(e.colorLines)}');
    if (e.fontSizeLines.isNotEmpty) samples.add('fontSize: ${_formatLineSample(e.fontSizeLines)}');
    if (e.shrinkWrapLines.isNotEmpty) samples.add('shrinkWrap: ${_formatLineSample(e.shrinkWrapLines)}');
    buf.writeln('| [${e.path}](../${e.path}) | ${e.colorLines.length} | ${e.fontSizeLines.length} | ${e.shrinkWrapLines.length} | ${samples.join(' • ')} |');
  }

  buf
    ..writeln()
    ..writeln('## 3. Logic & Validation Targets')
    ..writeln()
    ..writeln('| File | Missing `validator:` | `onChanged -> setState` | Silent `catch` | Lines |')
    ..writeln('| :--- | ---: | ---: | ---: | :--- |');

  for (final e in logicEntries) {
    final samples = <String>[];
    if (e.unvalidatedFormFieldLines.isNotEmpty) samples.add('validator: ${_formatLineSample(e.unvalidatedFormFieldLines)}');
    if (e.onChangedSetStateLines.isNotEmpty) samples.add('onChanged: ${_formatLineSample(e.onChangedSetStateLines)}');
    if (e.silentCatchLines.isNotEmpty) samples.add('catch: ${_formatLineSample(e.silentCatchLines)}');
    buf.writeln('| [${e.path}](../${e.path}) | ${e.unvalidatedFormFieldLines.length} | ${e.onChangedSetStateLines.length} | ${e.silentCatchLines.length} | ${samples.join(' • ')} |');
  }

  Directory('docs').createSync(recursive: true);
  File('docs/UPGRADE_AUDIT_REPORT.md').writeAsStringSync(buf.toString());
  stdout.writeln(
    'Generated docs/UPGRADE_AUDIT_REPORT.md '
    '(${dartFiles.length} files, $totalLines lines, '
    'oversized=$oversizedCount, shrinkWrap=$totalShrinkWraps, '
    'onChangedSetState=$totalOnChangedSetState, silentCatch=$totalSilentCatch).',
  );
}

String _formatLineSample(List<int> lines) {
  if (lines.length <= 5) return lines.map((l) => 'L$l').join(', ');
  return '${lines.take(5).map((l) => 'L$l').join(', ')} (+${lines.length - 5} more)';
}

class _FileUiAudit {
  _FileUiAudit({
    required this.path,
    required this.colorLines,
    required this.fontSizeLines,
    required this.shrinkWrapLines,
  });

  final String path;
  final List<int> colorLines;
  final List<int> fontSizeLines;
  final List<int> shrinkWrapLines;

  int get totalScore =>
      (shrinkWrapLines.length * 10) + colorLines.length + fontSizeLines.length;
}

class _FileArchAudit {
  _FileArchAudit({
    required this.path,
    required this.lineCount,
    required this.watchLines,
  });

  final String path;
  final int lineCount;
  final List<int> watchLines;
}

class _FileLogicAudit {
  _FileLogicAudit({
    required this.path,
    required this.unvalidatedFormFieldLines,
    required this.onChangedSetStateLines,
    required this.silentCatchLines,
  });

  final String path;
  final List<int> unvalidatedFormFieldLines;
  final List<int> onChangedSetStateLines;
  final List<int> silentCatchLines;

  int get totalScore =>
      (silentCatchLines.length * 10) +
      (onChangedSetStateLines.length * 4) +
      unvalidatedFormFieldLines.length;
}

