import 'dart:convert';
import 'dart:io';
import 'package:args/command_runner.dart';
import 'package:mason_logger/mason_logger.dart';
import 'package:path/path.dart' as p;

import '../models/project_config.dart';

/// Command that checks development environment readiness and current project health.
class DoctorCommand extends Command<int> {
  DoctorCommand({Logger? logger}) : _logger = logger ?? Logger() {
    argParser
      ..addOption(
        'path',
        abbr: 'p',
        help: 'Path to the Flutter project root (optional).',
        defaultsTo: '.',
      )
      ..addFlag(
        'json',
        help: 'Emit output as JSON for AI agents and scripts.',
        defaultsTo: false,
      );
  }

  final Logger _logger;

  @override
  String get name => 'doctor';

  @override
  String get description =>
      'Checks Flutter development environment and local project health.';

  @override
  Future<int> run() async {
    final asJson = argResults?['json'] as bool? ?? false;
    if (!asJson) {
      _logger.info('🩺 Running FKIT Doctor...');
      _logger.info('');
    }

    var issuesCount = 0;
    final checks = <Map<String, Object?>>[];

    // 1. Check Flutter SDK
    final flutterProgress = asJson
        ? null
        : _logger.progress('Checking Flutter SDK...');
    try {
      final res = await Process.run('flutter', ['--version'], runInShell: true);
      if (res.exitCode == 0) {
        final firstLine = res.stdout.toString().split('\n').first.trim();
        checks.add({'name': 'flutter', 'ok': true, 'detail': firstLine});
        flutterProgress?.complete('Flutter SDK installed: $firstLine');
      } else {
        checks.add({
          'name': 'flutter',
          'ok': false,
          'detail': 'Flutter command returned an error',
        });
        flutterProgress?.fail('Flutter command returned an error');
        issuesCount++;
      }
    } catch (_) {
      checks.add({
        'name': 'flutter',
        'ok': false,
        'detail': 'Flutter is not installed or not in PATH',
      });
      flutterProgress?.fail('Flutter is not installed or not in PATH');
      issuesCount++;
    }

    // 2. Check Dart SDK
    final dartProgress = asJson
        ? null
        : _logger.progress('Checking Dart SDK...');
    try {
      final res = await Process.run('dart', ['--version'], runInShell: true);
      if (res.exitCode == 0) {
        final out = (res.stdout.toString().isNotEmpty ? res.stdout : res.stderr)
            .toString()
            .split('\n')
            .first
            .trim();
        checks.add({'name': 'dart', 'ok': true, 'detail': out});
        dartProgress?.complete('Dart SDK installed: $out');
      } else {
        checks.add({
          'name': 'dart',
          'ok': false,
          'detail': 'Dart command returned an error',
        });
        dartProgress?.fail('Dart command returned an error');
        issuesCount++;
      }
    } catch (_) {
      checks.add({
        'name': 'dart',
        'ok': false,
        'detail': 'Dart is not installed or not in PATH',
      });
      dartProgress?.fail('Dart is not installed or not in PATH');
      issuesCount++;
    }

    // 3. Check CocoaPods (macOS)
    if (Platform.isMacOS) {
      final podProgress = asJson
          ? null
          : _logger.progress('Checking CocoaPods...');
      try {
        final res = await Process.run('pod', ['--version'], runInShell: true);
        if (res.exitCode == 0) {
          final version = res.stdout.toString().trim();
          checks.add({'name': 'cocoapods', 'ok': true, 'detail': version});
          podProgress?.complete('CocoaPods installed: $version');
        } else {
          checks.add({
            'name': 'cocoapods',
            'ok': false,
            'detail': 'CocoaPods returned an error',
          });
          podProgress?.fail('CocoaPods returned an error');
          issuesCount++;
        }
      } catch (_) {
        checks.add({
          'name': 'cocoapods',
          'ok': false,
          'detail': 'CocoaPods is not installed',
        });
        podProgress?.fail(
          'CocoaPods is not installed (required for iOS/macOS builds: gem install cocoapods)',
        );
        issuesCount++;
      }
    }

    // 4. Check Local Project (if inside Flutter project)
    final projectPath = argResults?['path'] as String? ?? '.';
    final projectDir = Directory(projectPath);
    final pubspec = File(p.join(projectDir.path, 'pubspec.yaml'));
    final fkitConfig = File(p.join(projectDir.path, '.fkit.json'));
    Map<String, Object?>? projectReport;

    if (pubspec.existsSync()) {
      String? fkitStatus;
      String? stackSummary;
      if (fkitConfig.existsSync()) {
        try {
          final json =
              jsonDecode(fkitConfig.readAsStringSync()) as Map<String, dynamic>;
          final config = ProjectConfig.fromJson(
            json,
            targetDirectory: projectDir.path,
          );
          fkitStatus = 'valid';
          stackSummary =
              '${config.architecture.label}, ${config.stateManagement.label}, ${config.routing.label}';
        } catch (e) {
          fkitStatus = 'invalid';
          stackSummary = e.toString();
          issuesCount++;
        }
      } else {
        fkitStatus = 'missing';
      }

      final hasAnalysisOptions = File(
        p.join(projectDir.path, 'analysis_options.yaml'),
      ).existsSync();
      final hasMainDart = File(
        p.join(projectDir.path, 'lib', 'main.dart'),
      ).existsSync();
      final testDir = Directory(p.join(projectDir.path, 'test'));
      final testFileCount = testDir.existsSync()
          ? testDir
                .listSync(recursive: true)
                .whereType<File>()
                .where((f) => f.path.endsWith('_test.dart'))
                .length
          : null;
      final installedTargets = <String>[
        if (Directory(
          p.join(projectDir.path, '.agents', 'skills'),
        ).existsSync())
          'agents',
        if (Directory(
          p.join(projectDir.path, '.claude', 'skills'),
        ).existsSync())
          'claude',
        if (Directory(p.join(projectDir.path, '.cursor', 'rules')).existsSync())
          'cursor',
        if (Directory(
          p.join(projectDir.path, '.github', 'instructions'),
        ).existsSync())
          'copilot',
        if (Directory(
          p.join(projectDir.path, '.gemini', 'skills'),
        ).existsSync())
          'gemini',
        if (Directory(
          p.join(projectDir.path, '.windsurf', 'rules'),
        ).existsSync())
          'windsurf',
      ];

      projectReport = {
        'hasPubspec': true,
        'fkitConfig': fkitStatus,
        'stack': ?stackSummary,
        'hasAnalysisOptions': hasAnalysisOptions,
        'hasMainDart': hasMainDart,
        'testFileCount': testFileCount,
        'installedSkillTargets': installedTargets,
      };

      if (!asJson) {
        _logger.info('');
        _logger.info('📁 Project Health:');
        _logger.info('  ✓ pubspec.yaml found');

        if (fkitStatus == 'valid') {
          _logger.info('  ✓ .fkit.json valid ($stackSummary)');
        } else if (fkitStatus == 'invalid') {
          _logger.warn(
            '  ⚠ .fkit.json exists but could not be parsed: $stackSummary',
          );
        } else {
          _logger.warn(
            '  ℹ .fkit.json not found (using default fallback configurations)',
          );
        }

        if (hasAnalysisOptions) {
          _logger.info('  ✓ analysis_options.yaml configured');
        } else {
          _logger.warn(
            '  ⚠ analysis_options.yaml missing (recommended for strict linting)',
          );
        }

        if (hasMainDart) {
          _logger.info('  ✓ lib/main.dart found');
        } else {
          _logger.warn('  ⚠ lib/main.dart not found');
        }

        if (testFileCount != null) {
          _logger.info(
            '  ✓ test/ directory found ($testFileCount test file(s))',
          );
        } else {
          _logger.warn(
            '  ℹ test/ directory missing (run "fkit make test <name>" to add tests)',
          );
        }

        if (installedTargets.isNotEmpty) {
          _logger.info(
            '  ✓ AI skills/rules detected (${installedTargets.join(', ')})',
          );
        } else {
          _logger.info(
            '  ℹ No AI skills installed yet (run "fkit skills init" to add Flutter skills)',
          );
        }
      }
    }

    if (asJson) {
      _logger.info(
        jsonEncode({
          'ok': issuesCount == 0,
          'issuesCount': issuesCount,
          'checks': checks,
          'project': ?projectReport,
        }),
      );
      return ExitCode.success.code;
    }

    _logger.info('');
    if (issuesCount == 0) {
      _logger.success(
        '🎉 Doctor summary: Everything looks ready for Flutter development!',
      );
      return ExitCode.success.code;
    } else {
      _logger.warn(
        '⚠️ Doctor summary: Found $issuesCount issue(s). Please review the logs above.',
      );
      return ExitCode.success.code;
    }
  }
}
