import 'dart:io';

import 'package:agent_surface/src/cli/eject_runner.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory temporaryDirectory;
  late Directory outputDirectory;
  late StringBuffer output;
  late StringBuffer errors;

  Future<int> run(List<String> arguments, {Directory? currentDirectory}) {
    return runEject(
      arguments,
      currentDirectory: currentDirectory ?? Directory.current,
      out: output,
      err: errors,
    );
  }

  setUp(() {
    temporaryDirectory = Directory.systemTemp.createTempSync('agent_surface_eject_');
    outputDirectory = Directory('${temporaryDirectory.path}/presets');
    output = StringBuffer();
    errors = StringBuffer();
  });

  tearDown(() {
    if (temporaryDirectory.existsSync()) {
      temporaryDirectory.deleteSync(recursive: true);
    }
  });

  test('lists presets and renders help without writing files', () async {
    expect(await run(<String>['list']), 0);
    expect(output.toString(), contains('Available presets'));
    expect(output.toString(), contains('assistant_pill.dart'));
    expect(output.toString(), contains('SKILL.md'));

    output.clear();
    expect(await run(<String>['--list']), 0);
    expect(output.toString(), contains('Available presets'));

    output.clear();
    expect(await run(<String>['--help']), 0);
    expect(output.toString(), contains('dart run agent_surface:eject'));
    expect(outputDirectory.existsSync(), isFalse);
  });

  test('ejects theme and rewrites its source with an ownership header',
      () async {
    expect(
      await run(<String>['theme', '--out', outputDirectory.path]),
      0,
      reason: errors.toString(),
    );

    final theme = File('${outputDirectory.path}/agent_surface_theme.dart');
    expect(theme.existsSync(), isTrue);
    final contents = theme.readAsStringSync();
    expect(contents, startsWith('// Ejected from package:agent_surface.'));
    expect(
      contents,
      startsWith(
        '// Ejected from package:agent_surface.\n'
        '// You own this file; adapt it to your app.\n\n'
        "import 'package:flutter/widgets.dart';",
      ),
    );
    expect(contents, contains('package:flutter/widgets.dart'));
    expect(contents, isNot(contains('../../')));
  });

  test(
      'ejects reasoning with its transitive dependencies and rewritten imports',
      () async {
    expect(await run(<String>['reasoning', '-o', outputDirectory.path]), 0);

    expect(
      outputDirectory.listSync().map((file) => file.uri.pathSegments.last),
      unorderedEquals(<String>[
        'reasoning_accordion.dart',
        'agent_glyphs.dart',
        'agent_surface_theme.dart',
      ]),
    );
    final contents = File('${outputDirectory.path}/reasoning_accordion.dart')
        .readAsStringSync();
    expect(contents, contains("import 'package:agent_surface/headless.dart';"));
    expect(contents, isNot(contains("import '../../headless.dart';")));
    expect(contents, isNot(contains('../../')));
    expect(
      File('${outputDirectory.path}/agent_glyphs.dart').readAsStringSync(),
      contains("import 'package:agent_surface/core.dart';"),
    );
  });

  test('ejects pill with its full transitive dependency chain', () async {
    expect(await run(<String>['pill', '--out', outputDirectory.path]), 0);

    expect(
      outputDirectory.listSync().map((file) => file.uri.pathSegments.last),
      unorderedEquals(<String>[
        'assistant_pill.dart',
        'agent_step_timeline.dart',
        'reasoning_accordion.dart',
        'agent_glyphs.dart',
        'agent_surface_theme.dart',
      ]),
    );
  });

  test('deduplicates files when ejecting multiple preset targets', () async {
    expect(
      await run(<String>['theme', 'reasoning', '--out', outputDirectory.path]),
      0,
    );

    expect(
      outputDirectory.listSync().map((file) => file.uri.pathSegments.last),
      unorderedEquals(<String>[
        'agent_surface_theme.dart',
        'reasoning_accordion.dart',
        'agent_glyphs.dart',
      ]),
    );
  });

  test('ejects all files, writes a barrel, and leaves no broken imports',
      () async {
    expect(await run(<String>['all', '--out', outputDirectory.path]), 0);

    final files =
        outputDirectory.listSync().whereType<File>().toList(growable: false);
    expect(
        files.map((file) => file.uri.pathSegments.last),
        unorderedEquals(<String>[
          'agent_surface_theme.dart',
          'agent_glyphs.dart',
          'reasoning_accordion.dart',
          'agent_step_timeline.dart',
          'assistant_pill.dart',
          'agent_surface_presets.dart',
        ]));
    for (final file in files) {
      expect(file.readAsStringSync(), isNot(contains('../../')),
          reason: '${file.path} has a broken relative import');
    }
    final barrel = File('${outputDirectory.path}/agent_surface_presets.dart')
        .readAsStringSync();
    expect(
      barrel,
      contains('''export 'agent_glyphs.dart';
export 'agent_step_timeline.dart';
export 'agent_surface_theme.dart';
export 'assistant_pill.dart';
export 'reasoning_accordion.dart';'''),
    );
  });

  test('resolves a relative output directory against currentDirectory',
      () async {
    final relativeName =
        '.agent_surface_eject_relative_${DateTime.now().microsecondsSinceEpoch}';
    final expectedOutput = Directory('${Directory.current.path}/$relativeName');
    addTearDown(() {
      if (expectedOutput.existsSync()) {
        expectedOutput.deleteSync(recursive: true);
      }
    });

    expect(
      await run(<String>['theme', '--out', relativeName]),
      0,
    );
    expect(File('${expectedOutput.path}/agent_surface_theme.dart').existsSync(),
        isTrue);
  });

  test('skips existing files unless force is supplied', () async {
    outputDirectory.createSync(recursive: true);
    final theme = File('${outputDirectory.path}/agent_surface_theme.dart')
      ..writeAsStringSync('// customized');

    expect(await run(<String>['theme', '--out', outputDirectory.path]), 0);
    expect(theme.readAsStringSync(), '// customized');
    expect(output.toString(), contains('Skipping existing'));

    output.clear();
    expect(
      await run(<String>['theme', '--out', outputDirectory.path, '--force']),
      0,
    );
    expect(theme.readAsStringSync(), isNot('// customized'));
    expect(output.toString(), contains('Overwriting'));
  });

  test('dry-run creates no files', () async {
    expect(
      await run(<String>['all', '--out', outputDirectory.path, '--dry-run']),
      0,
    );
    expect(outputDirectory.existsSync(), isFalse);
    expect(output.toString(), contains('Would write'));

    // Multi-target without explicit --out uses default lib/agent_surface cleanly.
    output.clear();
    expect(await run(<String>['theme', 'reasoning', '--dry-run']), 0);
    expect(output.toString(), contains('lib/agent_surface'));
  });

  test('ejects SKILL.md and honors force and dry-run', () async {
    expect(await run(<String>['skill', '--out', outputDirectory.path]), 0);
    final skill = File('${outputDirectory.path}/SKILL.md');
    expect(skill.readAsStringSync(), contains('name: agent_surface'));

    skill.writeAsStringSync('# customized');
    expect(await run(<String>['skill', '--out', outputDirectory.path]), 0);
    expect(skill.readAsStringSync(), '# customized');

    expect(
      await run(<String>['skill', '--out', outputDirectory.path, '--force']),
      0,
    );
    expect(skill.readAsStringSync(), contains('dart run agent_surface:eject'));

    final dryOutput = Directory('${temporaryDirectory.path}/dry-skill');
    expect(
      await run(<String>['skill', '--out', dryOutput.path, '--dry-run']),
      0,
    );
    expect(dryOutput.existsSync(), isFalse);
  });

  test('reports usage errors for an unknown target and missing output value',
      () async {
    expect(await run(<String>['unknown']), 64);
    expect(errors.toString(), contains('Unknown preset'));

    errors.clear();
    expect(await run(<String>['theme', '--out']), 64);
    expect(errors.toString(), contains('requires a directory'));
  });
}
