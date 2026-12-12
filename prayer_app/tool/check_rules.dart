// Machine-checked engineering rules (spec 000 §12). Run in CI:
//
//   dart run tool/check_rules.dart
//
// Legacy files that predate a rule are listed in tool/rules_baseline.txt and
// are exempt until they are touched; new code must follow every rule.
import 'dart:io';

class Violation {
  final String rule;
  final String file;
  final int line;
  final String text;
  Violation(this.rule, this.file, this.line, this.text);
  @override
  String toString() => '$file:$line  [$rule]  ${text.trim()}';
}

final _uiImport = RegExp(
  r'''import\s+['"]package:flutter/(material|widgets|cupertino|painting|rendering|services)\.dart''',
);
final _rawDuration = RegExp(r'Duration\(\s*(milliseconds|seconds):');
final _rawColor = RegExp(r'\bColor\(0x[0-9A-Fa-f]{8}\)');
final _emptyCatch = RegExp(r'catch\s*\([^)]*\)\s*\{\s*\}');
// Day arithmetic on a DateTime: `d.add(Duration(days: n))` is 23 or 25 h
// across a daylight-saving change. Use `addDays` (muhasaba_journal.dart).
final _durationDays = RegExp(
  r'\.(add|subtract)\(\s*(const\s+)?Duration\(\s*days:',
);
// A milestone tag ("M9") inside a string the user can see.
final _milestone = RegExp(r"""['"][^'"]*\bM\d{1,2}\b[^'"]*['"]""");
// A fire-and-forget write: two of them can land out of order. Chain writes
// on one Future instead.
final _unorderedWrite = RegExp(r'_store\(\)\.then\(');
final _featureImport = RegExp(r'''import\s+['"](?:\.\./)+features/([a-z_]+)/''');

void main() {
  final baseline = File('tool/rules_baseline.txt').existsSync()
      ? File('tool/rules_baseline.txt')
            .readAsLinesSync()
            .map((l) => l.split('#').first.trim())
            .where((l) => l.isNotEmpty)
            .toSet()
      : <String>{};
  bool exempt(String rule, String path) =>
      baseline.contains('$rule $path') || baseline.contains('* $path');

  final violations = <Violation>[];
  for (final entity in Directory('lib').listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    final path = entity.path.replaceAll(r'\', '/');
    final lines = entity.readAsLinesSync();
    final inDesign = path.startsWith('lib/ui/design/');
    final inCore = path.startsWith('lib/core/');
    final userFacing =
        path.startsWith('lib/features/') || path.startsWith('lib/ui/');
    final feature = RegExp(r'^lib/features/([a-z_]+)/').firstMatch(path)?.group(1);

    for (var i = 0; i < lines.length; i++) {
      final l = lines[i];
      if (l.trimLeft().startsWith('//')) continue;
      void check(String rule, bool hit) {
        if (hit && !exempt(rule, path)) {
          violations.add(Violation(rule, path, i + 1, l));
        }
      }

      // Core is pure logic: no widget/rendering imports (foundation is fine).
      check('core-no-ui', inCore && _uiImport.hasMatch(l));
      // Durations and curves come from Motion; colours from AppColors.
      // (Timers are not motion.)
      check('motion-tokens', !inDesign && _rawDuration.hasMatch(l) && !l.contains('Timer'));
      check('color-roles', !inDesign && _rawColor.hasMatch(l));
      // Errors are values: never swallow them silently.
      check('no-empty-catch', _emptyCatch.hasMatch(l));
      // Calendar days are built from the date's parts, never 24 h steps.
      check('calendar-days', _durationDays.hasMatch(l));
      // Plans and milestones are not product text.
      check('no-milestone-text', userFacing && _milestone.hasMatch(l));
      // Saved state is written in order.
      check('ordered-writes', _unorderedWrite.hasMatch(l));
      // Features never import each other (navigate through routes).
      final imported = _featureImport.firstMatch(l)?.group(1);
      check('feature-isolation', feature != null && imported != null && imported != feature);
    }
    // Multi-line empty catch blocks: `catch (_) {` followed by `}`.
    for (var i = 0; i + 1 < lines.length; i++) {
      if (RegExp(r'catch\s*\([^)]*\)\s*\{\s*$').hasMatch(lines[i]) &&
          RegExp(r'^\s*\}').hasMatch(lines[i + 1]) &&
          !exempt('no-empty-catch', path)) {
        violations.add(Violation('no-empty-catch', path, i + 1, lines[i]));
      }
    }
  }

  if (violations.isEmpty) {
    stdout.writeln('Rules OK.');
    return;
  }
  stderr.writeln('${violations.length} rule violation(s):');
  violations.forEach(stderr.writeln);
  stderr.writeln(
    '\nFix them, or (legacy code only) add "<rule> <path>" to tool/rules_baseline.txt.',
  );
  exit(1);
}
