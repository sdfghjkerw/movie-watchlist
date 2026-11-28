import 'dart:io';

const minimumLineCoverage = 40.0;

Future<void> main() async {
  final report = File('coverage/lcov.info');
  if (!await report.exists()) {
    stderr.writeln('Coverage report not found: ${report.path}');
    exitCode = 1;
    return;
  }

  var linesFound = 0;
  var linesHit = 0;
  final records = (await report.readAsLines())
      .join('\n')
      .split('end_of_record');

  for (final record in records) {
    final sourceLine = record
        .split('\n')
        .firstWhere((line) => line.startsWith('SF:'), orElse: () => '');
    if (sourceLine.isEmpty) continue;
    final source = sourceLine.substring(3).replaceAll('\\', '/');
    if (!source.startsWith('lib/') || source.endsWith('.g.dart')) {
      continue;
    }

    for (final line in record.split('\n')) {
      if (line.startsWith('LF:')) {
        linesFound += int.tryParse(line.substring(3)) ?? 0;
      } else if (line.startsWith('LH:')) {
        linesHit += int.tryParse(line.substring(3)) ?? 0;
      }
    }
  }

  if (linesFound == 0) {
    stderr.writeln(
      'Coverage report contains no hand-written lib/ source lines.',
    );
    exitCode = 1;
    return;
  }

  final percentage = linesHit * 100 / linesFound;
  stdout.writeln(
    'Line coverage: ${percentage.toStringAsFixed(2)}% '
    '($linesHit/$linesFound; generated *.g.dart files excluded).',
  );

  if (percentage <= minimumLineCoverage) {
    stderr.writeln(
      'Coverage must be greater than '
      '${minimumLineCoverage.toStringAsFixed(0)}%.',
    );
    exitCode = 1;
  }
}
