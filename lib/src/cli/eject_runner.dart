import 'dart:io';
import 'dart:isolate';

const int _usageExitCode = 64;

const List<_Preset> _presets = <_Preset>[
  _Preset(
    name: 'theme',
    description: 'Theme tokens and localized UI strings.',
    files: <String>['agent_surface_theme.dart'],
  ),
  _Preset(
    name: 'glyphs',
    description: 'Animated status glyphs and theme tokens.',
    files: <String>['agent_glyphs.dart', 'agent_surface_theme.dart'],
  ),
  _Preset(
    name: 'reasoning',
    description: 'Collapsible reasoning UI and its dependencies.',
    files: <String>[
      'reasoning_accordion.dart',
      'agent_glyphs.dart',
      'agent_surface_theme.dart',
    ],
  ),
  _Preset(
    name: 'timeline',
    description: 'Agent step timeline and its dependencies.',
    files: <String>[
      'agent_step_timeline.dart',
      'reasoning_accordion.dart',
      'agent_glyphs.dart',
      'agent_surface_theme.dart',
    ],
  ),
  _Preset(
    name: 'pill',
    description: 'Floating assistant pill and its dependencies.',
    files: <String>[
      'assistant_pill.dart',
      'agent_step_timeline.dart',
      'reasoning_accordion.dart',
      'agent_glyphs.dart',
      'agent_surface_theme.dart',
    ],
  ),
];

const List<String> _allPresetFiles = <String>[
  'agent_surface_theme.dart',
  'agent_glyphs.dart',
  'reasoning_accordion.dart',
  'agent_step_timeline.dart',
  'assistant_pill.dart',
];

/// Runs the `agent_surface:eject` command and returns its process exit code.
///
/// [currentDirectory], [out], and [err] make the command testable while the
/// executable uses the process defaults.
Future<int> runEject(
  List<String> arguments, {
  Directory? currentDirectory,
  StringSink? out,
  StringSink? err,
}) async {
  final output = out ?? stdout;
  final errors = err ?? stderr;
  final workingDirectory = currentDirectory ?? Directory.current;

  late final _CommandOptions options;
  try {
    options = _parseArguments(arguments);
  } on _UsageException catch (error) {
    errors.writeln(error.message);
    _writeUsage(errors);
    return _usageExitCode;
  }

  if (options.help) {
    _writeUsage(output);
    return 0;
  }
  if (options.list) {
    _writePresetList(output);
    return 0;
  }

  final files = <String>[];
  for (final target in options.targets) {
    if (target == 'skill') continue;
    final targetFiles = _filesForTarget(target);
    if (targetFiles == null) {
      errors.writeln('Unknown preset: $target.');
      _writeUsage(errors);
      return _usageExitCode;
    }
    for (final fileName in targetFiles) {
      if (!files.contains(fileName)) files.add(fileName);
    }
  }

  try {
    final isSkillOnly =
        options.targets.length == 1 && options.targets.first == 'skill';
    final outputDirectory = _resolveOutputDirectory(
      options.outputDirectory ??
          (isSkillOnly ? '.agents/skills/agent_surface' : 'lib/agent_surface'),
      workingDirectory,
    );
    if (files.isNotEmpty) {
      final sourceDirectory = await _resolvePresetsDirectory(workingDirectory);
      for (final fileName in files) {
        await _copyPreset(
          sourceDirectory: sourceDirectory,
          outputDirectory: outputDirectory,
          fileName: fileName,
          force: options.force,
          dryRun: options.dryRun,
          out: output,
        );
      }
    }
    if (options.targets.contains('skill')) {
      await _copySkill(
        source: await _resolveSkillSource(workingDirectory),
        outputDirectory: outputDirectory,
        force: options.force,
        dryRun: options.dryRun,
        out: output,
      );
    }
    if (options.targets.contains('all')) {
      await _writeBarrel(
        outputDirectory: outputDirectory,
        force: options.force,
        dryRun: options.dryRun,
        out: output,
      );
    }
  } on Object catch (error) {
    errors.writeln('agent_surface eject failed: $error');
    return 1;
  }

  return 0;
}

List<String>? _filesForTarget(String target) {
  if (target == 'all') return _allPresetFiles;
  for (final preset in _presets) {
    if (preset.name == target) return preset.files;
  }
  return null;
}

Future<Directory> _resolvePresetsDirectory(Directory workingDirectory) async {
  try {
    final packageUri = await Isolate.resolvePackageUri(
      Uri.parse('package:agent_surface/src/presets/'),
    );
    if (packageUri != null) {
      final packageDirectory = Directory.fromUri(packageUri);
      if (packageDirectory.existsSync()) return packageDirectory;
    }
  } catch (_) {
    // Flutter's test isolate does not expose package URI resolution. The
    // repository fallback below also supports running from this package repo.
  }

  final fallback = Directory(
    '${workingDirectory.path}${Platform.pathSeparator}lib'
    '${Platform.pathSeparator}src${Platform.pathSeparator}presets',
  );
  if (fallback.existsSync()) return fallback;

  throw StateError(
    'Could not find agent_surface preset sources. Run from the package repository '
    'or use the published agent_surface package.',
  );
}

Directory _resolveOutputDirectory(
    String outputDirectory, Directory workingDirectory) {
  if (_isAbsolutePath(outputDirectory)) {
    return Directory(outputDirectory);
  }
  return Directory(
    '${workingDirectory.path}${Platform.pathSeparator}$outputDirectory',
  );
}

bool _isAbsolutePath(String path) {
  if (Platform.isWindows) {
    return RegExp(r'^[a-zA-Z]:[\\/]').hasMatch(path) || path.startsWith(r'\\');
  }
  return path.startsWith(Platform.pathSeparator);
}

Future<File> _resolveSkillSource(Directory workingDirectory) async {
  try {
    final packageUri = await Isolate.resolvePackageUri(
      Uri.parse('package:agent_surface/'),
    );
    if (packageUri != null) {
      final source = File(
        '${Directory.fromUri(packageUri).parent.path}'
        '${Platform.pathSeparator}SKILL.md',
      );
      if (source.existsSync()) return source;
    }
  } catch (_) {
    // See the preset resolver's test-isolate fallback above.
  }

  final fallback =
      File('${workingDirectory.path}${Platform.pathSeparator}SKILL.md');
  if (fallback.existsSync()) return fallback;
  throw StateError(
    'Could not find agent_surface SKILL.md. Run from the package repository or use '
    'a package distribution that includes it.',
  );
}

Future<void> _copyPreset({
  required Directory sourceDirectory,
  required Directory outputDirectory,
  required String fileName,
  required bool force,
  required bool dryRun,
  required StringSink out,
}) async {
  final separator = Platform.pathSeparator;
  final source = File('${sourceDirectory.path}$separator$fileName');
  if (!source.existsSync()) {
    throw StateError('Missing preset source: ${source.path}');
  }
  final destination = File('${outputDirectory.path}$separator$fileName');
  await _writeFile(
    destination: destination,
    contents: _ejectedSource(source.readAsStringSync()),
    force: force,
    dryRun: dryRun,
    out: out,
  );
}

Future<void> _copySkill({
  required File source,
  required Directory outputDirectory,
  required bool force,
  required bool dryRun,
  required StringSink out,
}) {
  return _writeFile(
    destination:
        File('${outputDirectory.path}${Platform.pathSeparator}SKILL.md'),
    contents: source.readAsStringSync(),
    force: force,
    dryRun: dryRun,
    out: out,
  );
}

Future<void> _writeBarrel({
  required Directory outputDirectory,
  required bool force,
  required bool dryRun,
  required StringSink out,
}) {
  final separator = Platform.pathSeparator;
  return _writeFile(
    destination:
        File('${outputDirectory.path}${separator}agent_surface_presets.dart'),
    contents: '''// Ejected from package:agent_surface.
// You own this file; adapt it to your app.

export 'agent_glyphs.dart';
export 'agent_step_timeline.dart';
export 'agent_surface_theme.dart';
export 'assistant_pill.dart';
export 'reasoning_accordion.dart';
''',
    force: force,
    dryRun: dryRun,
    out: out,
  );
}

Future<void> _writeFile({
  required File destination,
  required String contents,
  required bool force,
  required bool dryRun,
  required StringSink out,
}) async {
  final exists = destination.existsSync();
  if (exists && !force) {
    out.writeln(
        'Skipping existing ${destination.path} (use --force to overwrite).');
    return;
  }
  if (dryRun) {
    out.writeln(
        '${exists ? 'Would overwrite' : 'Would write'} ${destination.path}');
    return;
  }

  destination.parent.createSync(recursive: true);
  out.writeln('${exists ? 'Overwriting' : 'Writing'} ${destination.path}');
  await destination.writeAsString(contents);
}

String _ejectedSource(String source) {
  final rewritten = source
      .replaceAll(
        "import '../../headless.dart';",
        "import 'package:agent_surface/headless.dart';",
      )
      .replaceAll(
        "import '../../core.dart';",
        "import 'package:agent_surface/core.dart';",
      );
  const headerLines = <String>[
    '// Ejected from package:agent_surface.',
    '// You own this file; adapt it to your app.',
    '',
  ];

  final lines = rewritten.split('\n');
  var insertionIndex = 0;
  while (insertionIndex < lines.length &&
      lines[insertionIndex].trimLeft().startsWith('// ignore_for_file:')) {
    insertionIndex++;
  }
  while (
      insertionIndex < lines.length && lines[insertionIndex].trim().isEmpty) {
    insertionIndex++;
  }
  if (insertionIndex < lines.length &&
      (lines[insertionIndex].trim() == 'library;' ||
          lines[insertionIndex].trim().startsWith('library '))) {
    insertionIndex++;
  }

  return <String>[
    ...lines.take(insertionIndex),
    ...headerLines,
    ...lines.skip(insertionIndex),
  ].join('\n');
}

_CommandOptions _parseArguments(List<String> arguments) {
  var force = false;
  var dryRun = false;
  var list = false;
  var help = false;
  String? outputDirectory;
  final targets = <String>[];

  for (var index = 0; index < arguments.length; index++) {
    final argument = arguments[index];
    if (argument == '--force' || argument == '-f') {
      force = true;
    } else if (argument == '--dry-run') {
      dryRun = true;
    } else if (argument == '--list' || argument == 'list') {
      list = true;
    } else if (argument == '--help' || argument == '-h') {
      help = true;
    } else if (argument == '--out' || argument == '-o') {
      if (++index >= arguments.length || arguments[index].startsWith('-')) {
        throw const _UsageException('--out requires a directory value.');
      }
      outputDirectory = arguments[index];
    } else if (argument.startsWith('--out=')) {
      outputDirectory = argument.substring('--out='.length);
      if (outputDirectory.isEmpty) {
        throw const _UsageException('--out requires a directory value.');
      }
    } else if (argument.startsWith('-')) {
      throw _UsageException('Unknown option: $argument.');
    } else {
      targets.add(argument);
    }
  }

  if (list && targets.isNotEmpty) {
    throw const _UsageException('Use either list/--list or a preset target.');
  }
  if (targets.contains('skill') && targets.length > 1) {
    throw const _UsageException('The skill target must be ejected on its own.');
  }
  if (!help && !list && targets.isEmpty) {
    throw const _UsageException('Provide a preset target or use --list.');
  }
  return _CommandOptions(
    targets: targets,
    outputDirectory: outputDirectory,
    force: force,
    dryRun: dryRun,
    list: list,
    help: help,
  );
}

void _writePresetList(StringSink out) {
  out.writeln('Available presets:');
  for (final preset in _presets) {
    out.writeln('  ${preset.name.padRight(9)} ${preset.description}');
    out.writeln('            ${preset.files.join(', ')}');
  }
  out.writeln('  all       Every preset plus agent_surface_presets.dart');
  out.writeln('            ${_allPresetFiles.join(', ')}');
  out.writeln('  skill     AI coding-agent adoption guidance.');
  out.writeln('            SKILL.md');
}

void _writeUsage(StringSink out) {
  out.writeln('Usage: dart run agent_surface:eject <preset> [preset ...] [options]');
  out.writeln('       dart run agent_surface:eject list');
  out.writeln();
  out.writeln('Presets: theme, glyphs, reasoning, timeline, pill, all, skill');
  out.writeln('Options:');
  out.writeln(
      '  -o, --out <dir>  Output directory (default: lib/agent_surface; skill: .agents/skills/agent_surface)');
  out.writeln('  -f, --force      Overwrite existing files');
  out.writeln('      --dry-run     Print planned actions without writing');
  out.writeln('      --list        List presets and copied files');
  out.writeln('  -h, --help        Show this help');
}

final class _Preset {
  const _Preset({
    required this.name,
    required this.description,
    required this.files,
  });

  final String name;
  final String description;
  final List<String> files;
}

final class _CommandOptions {
  const _CommandOptions({
    required this.targets,
    required this.outputDirectory,
    required this.force,
    required this.dryRun,
    required this.list,
    required this.help,
  });

  final List<String> targets;
  final String? outputDirectory;
  final bool force;
  final bool dryRun;
  final bool list;
  final bool help;
}

final class _UsageException implements Exception {
  const _UsageException(this.message);

  final String message;
}
