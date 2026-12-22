import 'dart:io';

import 'package:agent_ui/src/cli/eject_runner.dart';

Future<void> main(List<String> arguments) async {
  exitCode = await runEject(arguments);
}
