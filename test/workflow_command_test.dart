import 'dart:convert';
import 'dart:io';

import 'package:fkit_cli/fkit_cli.dart';
import 'package:mason_logger/mason_logger.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  group('WorkflowCatalog & WorkflowRunner', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('fkit_workflow_test_');
      File(p.join(tempDir.path, 'pubspec.yaml')).writeAsStringSync(
        'name: demo_app\ndependencies:\n  flutter:\n    sdk: flutter\n',
      );
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('contains core day-to-day workflows', () {
      final names = WorkflowCatalog.all().map((w) => w.name).toList();
      expect(
        names,
        containsAll([
          'check',
          'fix',
          'gen',
          'test',
          'clean',
          'release',
          'skills-sync',
        ]),
      );
    });

    test('skips conditional steps when not applicable', () async {
      final calls = <String>[];
      final runner = WorkflowRunner(
        processExecutor:
            (exe, args, {workingDirectory, runInShell = true}) async {
              calls.add('$exe ${args.join(' ')}');
              return ProcessResult(0, 0, '', '');
            },
      );

      final workflow = WorkflowCatalog.findByName('gen')!;
      final result = await runner.run(workflow: workflow, projectDir: tempDir);

      expect(result.succeeded, isTrue);
      expect(result.stepResults.every((r) => r.skipped), isTrue);
      expect(calls, isEmpty);
    });

    test('runs build_runner and gen-l10n when configured', () async {
      File(p.join(tempDir.path, 'pubspec.yaml')).writeAsStringSync(
        'name: demo_app\ndev_dependencies:\n  build_runner: ^2.4.15\n',
      );
      File(p.join(tempDir.path, 'l10n.yaml')).writeAsStringSync('');

      final calls = <String>[];
      final runner = WorkflowRunner(
        processExecutor:
            (exe, args, {workingDirectory, runInShell = true}) async {
              calls.add('$exe ${args.join(' ')}');
              return ProcessResult(0, 0, 'ok', '');
            },
      );

      final workflow = WorkflowCatalog.findByName('gen')!;
      final result = await runner.run(workflow: workflow, projectDir: tempDir);

      expect(result.succeeded, isTrue);
      expect(calls, [
        'dart run build_runner build --delete-conflicting-outputs',
        'flutter gen-l10n',
      ]);
    });

    test('stops at first failing step', () async {
      final calls = <String>[];
      final runner = WorkflowRunner(
        processExecutor:
            (exe, args, {workingDirectory, runInShell = true}) async {
              calls.add('$exe ${args.join(' ')}');
              return ProcessResult(0, calls.length == 1 ? 1 : 0, '', 'boom');
            },
      );

      final workflow = WorkflowCatalog.findByName('fix')!;
      final result = await runner.run(workflow: workflow, projectDir: tempDir);

      expect(result.succeeded, isFalse);
      expect(result.failedStep?.step.name, equals('Apply Dart fixes'));
      expect(calls, hasLength(1));
    });

    test('dry-run previews commands without invoking processes', () async {
      var invoked = false;
      final runner = WorkflowRunner(
        processExecutor:
            (exe, args, {workingDirectory, runInShell = true}) async {
              invoked = true;
              return ProcessResult(0, 0, '', '');
            },
      );

      final workflow = WorkflowCatalog.findByName('check')!;
      final result = await runner.run(
        workflow: workflow,
        projectDir: tempDir,
        dryRun: true,
      );

      expect(result.succeeded, isTrue);
      expect(result.dryRun, isTrue);
      expect(invoked, isFalse);
    });

    test('release workflow includes flavor flags when specified', () {
      final workflow = WorkflowCatalog.findByName(
        'release',
        target: 'appbundle',
        flavor: 'prod',
      )!;
      final buildStep = workflow.steps.last;
      expect(
        buildStep.commandPreview,
        equals('flutter build appbundle --flavor prod -t lib/main_prod.dart'),
      );
    });
  });

  group('WorkflowCommand', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('fkit_wf_cmd_test_');
      File(p.join(tempDir.path, 'pubspec.yaml')).writeAsStringSync(
        'name: demo_app\ndependencies:\n  flutter:\n    sdk: flutter\n',
      );
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('fkit workflow list returns exit code 0', () async {
      final runner = FkitCommandRunner(logger: Logger(level: Level.error));
      final code = await runner.run(['workflow', 'list']);
      expect(code, equals(0));
    });

    test('fkit workflow run check --dry-run returns exit code 0', () async {
      final runner = FkitCommandRunner(logger: Logger(level: Level.error));
      final code = await runner.run([
        'workflow',
        'run',
        'check',
        '--dry-run',
        '-p',
        tempDir.path,
      ]);
      expect(code, equals(0));
    });

    test('fkit workflow run unknown returns usage error 64', () async {
      final runner = FkitCommandRunner(logger: Logger(level: Level.error));
      final code = await runner.run([
        'workflow',
        'run',
        'nonexistent',
        '-p',
        tempDir.path,
      ]);
      expect(code, equals(64));
    });

    test('fkit workflow run check --dry-run --json emits valid JSON', () async {
      final logger = _JsonCapturingLogger();
      final runner = FkitCommandRunner(logger: logger);
      final code = await runner.run([
        'workflow',
        'run',
        'check',
        '--dry-run',
        '--json',
        '-p',
        tempDir.path,
      ]);
      expect(code, equals(0));

      final payload = jsonDecode(logger.logs.single) as Map<String, dynamic>;
      expect(payload['workflow'], equals('check'));
      expect(payload['dryRun'], isTrue);
      expect(payload['succeeded'], isTrue);
      expect(payload['steps'], isA<List>());
    });
  });
}

class _JsonCapturingLogger extends Logger {
  final List<String> logs = [];

  @override
  void info(String? message, {LogStyle? style}) {
    if (message != null) logs.add(message);
  }
}
