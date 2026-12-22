import 'dart:convert';
import 'dart:io';

import 'package:fkit_cli/fkit_cli.dart';
import 'package:mason_logger/mason_logger.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  group('SkillInstaller', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('fkit_skills_test_');
      File(p.join(tempDir.path, 'pubspec.yaml')).writeAsStringSync(
        'name: demo_app\ndependencies:\n  flutter:\n    sdk: flutter\n',
      );
      File(p.join(tempDir.path, '.fkit.json')).writeAsStringSync('''
{
  "name": "demo_app",
  "architecture": "modular",
  "state_management": "riverpod",
  "routing": "go_router",
  "networking": "dio",
  "storage": "hive"
}
''');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('installs architecture-aware skills for agents target', () {
      const installer = SkillInstaller();
      final result = installer.install(
        projectDir: tempDir,
        target: SkillTarget.agents,
        skills: SkillCatalog.all(),
      );

      expect(result.writtenFiles, isNotEmpty);
      expect(result.skippedFiles, isEmpty);

      final archSkill = File(
        p.join(
          tempDir.path,
          '.agents',
          'skills',
          'flutter-architecture',
          'SKILL.md',
        ),
      );
      expect(archSkill.existsSync(), isTrue);
      final content = archSkill.readAsStringSync();
      expect(content, contains('Modular'));
      expect(content, contains('Riverpod'));
      expect(content, contains('lib/modules/<name>/'));

      final guide = File(p.join(tempDir.path, 'AGENTS.md'));
      expect(guide.existsSync(), isTrue);
      expect(guide.readAsStringSync(), contains('fkit workflow check'));
    });

    test('skips existing files unless force is true', () {
      const installer = SkillInstaller();
      final first = installer.install(
        projectDir: tempDir,
        target: SkillTarget.cursor,
        skills: [SkillCatalog.findByName('flutter-testing-workflow')!],
      );
      expect(first.writtenFiles, hasLength(1));

      final second = installer.install(
        projectDir: tempDir,
        target: SkillTarget.cursor,
        skills: [SkillCatalog.findByName('flutter-testing-workflow')!],
      );
      expect(second.writtenFiles, isEmpty);
      expect(second.skippedFiles, hasLength(1));

      final forced = installer.install(
        projectDir: tempDir,
        target: SkillTarget.cursor,
        skills: [SkillCatalog.findByName('flutter-testing-workflow')!],
        force: true,
      );
      expect(forced.writtenFiles, hasLength(1));
    });

    test('installs into all targets cleanly', () {
      const installer = SkillInstaller();
      installer.install(
        projectDir: tempDir,
        target: SkillTarget.all,
        skills: [SkillCatalog.findByName('flutter-release-workflow')!],
      );

      expect(
        File(
          p.join(
            tempDir.path,
            '.agents',
            'skills',
            'flutter-release-workflow',
            'SKILL.md',
          ),
        ).existsSync(),
        isTrue,
      );
      expect(
        File(
          p.join(
            tempDir.path,
            '.claude',
            'skills',
            'flutter-release-workflow',
            'SKILL.md',
          ),
        ).existsSync(),
        isTrue,
      );
      expect(
        File(
          p.join(
            tempDir.path,
            '.cursor',
            'rules',
            'flutter-release-workflow.mdc',
          ),
        ).existsSync(),
        isTrue,
      );
      expect(
        File(
          p.join(
            tempDir.path,
            '.github',
            'instructions',
            'flutter-release-workflow.instructions.md',
          ),
        ).existsSync(),
        isTrue,
      );
      expect(
        File(
          p.join(tempDir.path, '.github', 'copilot-instructions.md'),
        ).existsSync(),
        isTrue,
      );
      expect(
        File(
          p.join(
            tempDir.path,
            '.gemini',
            'skills',
            'flutter-release-workflow',
            'SKILL.md',
          ),
        ).existsSync(),
        isTrue,
      );
      expect(
        File(
          p.join(
            tempDir.path,
            '.windsurf',
            'rules',
            'flutter-release-workflow.md',
          ),
        ).existsSync(),
        isTrue,
      );
      expect(File(p.join(tempDir.path, 'AGENTS.md')).existsSync(), isTrue);
      expect(File(p.join(tempDir.path, 'CLAUDE.md')).existsSync(), isTrue);
      expect(File(p.join(tempDir.path, 'GEMINI.md')).existsSync(), isTrue);
    });
  });

  group('SkillsCommand', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('fkit_skills_cmd_test_');
      File(p.join(tempDir.path, 'pubspec.yaml')).writeAsStringSync(
        'name: demo_app\ndependencies:\n  flutter:\n    sdk: flutter\n',
      );
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('fkit skills list returns exit code 0', () async {
      final runner = FkitCommandRunner(logger: Logger(level: Level.error));
      expect(await runner.run(['skills', 'list']), equals(0));
    });

    test('fkit skills init installs skills into project', () async {
      final runner = FkitCommandRunner(logger: Logger(level: Level.error));
      final code = await runner.run([
        'skills',
        'init',
        '-p',
        tempDir.path,
        '-t',
        'claude',
      ]);
      expect(code, equals(0));
      expect(
        File(
          p.join(
            tempDir.path,
            '.claude',
            'skills',
            'flutter-feature-workflow',
            'SKILL.md',
          ),
        ).existsSync(),
        isTrue,
      );
    });

    test('fkit skills add rejects unknown skill name', () async {
      final runner = FkitCommandRunner(logger: Logger(level: Level.error));
      final code = await runner.run([
        'skills',
        'add',
        'does-not-exist',
        '-p',
        tempDir.path,
      ]);
      expect(code, equals(64));
    });

    test('fkit skills list --json emits valid JSON with targets', () async {
      final logger = _JsonCapturingLogger();
      final runner = FkitCommandRunner(logger: logger);
      final code = await runner.run(['skills', 'list', '--json']);
      expect(code, equals(0));

      final payload = jsonDecode(logger.logs.single) as Map<String, dynamic>;
      expect(payload['skills'], isA<List>());
      expect(
        payload['targets'],
        containsAll([
          'agents',
          'claude',
          'cursor',
          'copilot',
          'gemini',
          'windsurf',
          'all',
        ]),
      );
    });

    test(
      'fkit skills official --dry-run --json previews official commands',
      () async {
        final logger = _JsonCapturingLogger();
        final runner = FkitCommandRunner(logger: logger);
        final code = await runner.run([
          'skills',
          'official',
          '--dry-run',
          '--json',
          '-p',
          tempDir.path,
        ]);
        expect(code, equals(0));

        final payload = jsonDecode(logger.logs.single) as Map<String, dynamic>;
        expect(payload['workflow'], equals('skills-sync'));
        expect(payload['dryRun'], isTrue);
        expect(payload['succeeded'], isTrue);
        final commands = (payload['steps'] as List)
            .map((s) => (s as Map<String, dynamic>)['command'] as String)
            .toList();
        expect(commands.any((c) => c.contains('dart-lang/skills')), isTrue);
        expect(
          commands.any((c) => c.contains('flutter/agent-plugins')),
          isTrue,
        );
        expect(
          commands.any((c) => c.contains('dart run skills@ get --all')),
          isTrue,
        );
      },
    );
  });
}

class _JsonCapturingLogger extends Logger {
  final List<String> logs = [];

  @override
  void info(String? message, {LogStyle? style}) {
    if (message != null) logs.add(message);
  }
}
