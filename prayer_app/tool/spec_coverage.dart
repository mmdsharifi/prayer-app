// Spec coverage: every requirement ID that is marked as implemented must have
// at least one test whose name starts with that ID.
//
//   dart run tool/spec_coverage.dart          # check (CI)
//   dart run tool/spec_coverage.dart --list   # every ID in the specs, with status
//
// IDs are written in the specs as **ABC-01** (see docs/specs/*.md).
// docs/specs/implemented.txt lists the IDs (or prefixes ending in `*`) that
// are done and therefore enforced. Spec 000 §9.1.
import 'dart:io';

final _idInSpec = RegExp(
  r'(?:\*\*|^\| )([A-Z][A-Z0-9]{1,5}-\d{2}[a-z]?)(?:\*\*| \|)',
  multiLine: true,
);
final _testName = RegExp(
  r'''(?:testWidgets|test|group)\(\s*(?:\n\s*)?['"]([A-Z][A-Z0-9]{1,5}-\d{2}[a-z]?)\b''',
);

void main(List<String> args) {
  final root = Directory.current;
  final specIds = <String>{};
  for (final f in Directory('${root.path}/docs/specs').listSync()) {
    if (f is File && f.path.endsWith('.md')) {
      specIds.addAll(
        _idInSpec.allMatches(f.readAsStringSync()).map((m) => m.group(1)!),
      );
    }
  }

  final tested = <String>{};
  for (final f in Directory('${root.path}/test').listSync(recursive: true)) {
    if (f is File && f.path.endsWith('_test.dart')) {
      tested.addAll(
        _testName.allMatches(f.readAsStringSync()).map((m) => m.group(1)!),
      );
    }
  }

  final enforced = File('${root.path}/docs/specs/implemented.txt')
      .readAsLinesSync()
      .map((l) => l.split('#').first.trim())
      .where((l) => l.isNotEmpty)
      .toList();
  bool isEnforced(String id) => enforced.any(
    (e) => e.endsWith('*') ? id.startsWith(e.substring(0, e.length - 1)) : e == id,
  );

  if (args.contains('--list')) {
    for (final id in specIds.toList()..sort()) {
      final status = tested.contains(id)
          ? 'tested'
          : isEnforced(id)
          ? 'MISSING'
          : 'planned';
      stdout.writeln('$id\t$status');
    }
    return;
  }

  final unknown = enforced
      .where((e) => !e.endsWith('*') && !specIds.contains(e))
      .toList();
  final missing = specIds.where(isEnforced).where((id) => !tested.contains(id));
  final enforcedCount = specIds.where(isEnforced).length;

  if (unknown.isNotEmpty) {
    stderr.writeln('implemented.txt lists IDs that are not in any spec: $unknown');
  }
  if (missing.isNotEmpty) {
    stderr.writeln('Implemented requirements without a test named after them:');
    for (final id in missing.toList()..sort()) {
      stderr.writeln('  $id');
    }
  }
  if (unknown.isNotEmpty || missing.isNotEmpty) exit(1);
  stdout.writeln(
    'Spec coverage OK: $enforcedCount implemented IDs tested '
    '(${specIds.length} IDs in specs).',
  );
}
