import 'dart:convert';
import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:mason_logger/mason_logger.dart';

import '../generator/flutter_project_validator.dart';
import '../prompts/cli_ui.dart';
import '../skills/skill_catalog.dart';
import '../skills/skill_installer.dart';
import '../workflows/workflow_runner.dart';

/// Lists available built-in Flutter skills and workflow guides.
class SkillsListSubcommand extends Command<int> {
  /// Creates a [SkillsListSubcommand].
  SkillsListSubcommand({Logger? logger})
    : _logger = logger ?? Logger(),
      _ui = CliUi(logger ?? Logger()) {
    argParser.addFlag(
      'json',
      help: 'Emit output as JSON for AI agents and scripts.',
      defaultsTo: false,
    );
  }

  final Logger _logger;
  final CliUi _ui;

  @override
  String get name => 'list';

  @override
  String get description => 'List built-in Flutter AI skills and workflows.';

  @override
  Future<int> run() async {
    final skills = SkillCatalog.all();
    final asJson = argResults?['json'] as bool? ?? false;

    if (asJson) {
      _logger.info(
        jsonEncode({
          'skills': skills
              .map((s) => {'name': s.name, 'description': s.description})
              .toList(),
          'targets': SkillTarget.values.map((t) => t.key).toList(),
        }),
      );
      return ExitCode.success.code;
    }

    _ui.printListCategory(
      'Flutter Skills & Workflow Guides',
      skills.map((s) => MapEntry(s.name, s.description)).toList(),
    );
    _logger.info('');
    _logger.info('  Install all skills:   fkit skills init');
    _logger.info(
      '  Choose target layout: fkit skills init --target <agents|claude|cursor|copilot|gemini|windsurf|all>',
    );
    _logger.info('  Install one skill:    fkit skills add <skill-name>');
    _logger.info('');
    return ExitCode.success.code;
  }
}

/// Installs the full Flutter skills pack into a project.
class SkillsInitSubcommand extends Command<int> {
  /// Creates a [SkillsInitSubcommand].
  SkillsInitSubcommand({Logger? logger, SkillInstaller? installer})
    : _logger = logger ?? Logger(),
      _installer = installer ?? const SkillInstaller() {
    argParser
      ..addOption(
        'path',
        abbr: 'p',
        help: 'Path to the Flutter project root.',
        defaultsTo: '.',
      )
      ..addOption(
        'target',
        abbr: 't',
        help:
            'Target layout: agents, claude, cursor, copilot, gemini, windsurf, or all.',
        defaultsTo: 'agents',
      )
      ..addFlag(
        'force',
        abbr: 'f',
        help: 'Overwrite existing skill and guide files.',
        defaultsTo: false,
      )
      ..addFlag(
        'json',
        help: 'Emit output as JSON for AI agents and scripts.',
        defaultsTo: false,
      );
  }

  final Logger _logger;
  final SkillInstaller _installer;

  @override
  String get name => 'init';

  @override
  String get description =>
      'Install all Flutter skills and an architecture-aware project guide.';

  @override
  Future<int> run() async {
    return _installSkills(
      logger: _logger,
      installer: _installer,
      projectPath: argResults?['path'] as String? ?? '.',
      targetKey: argResults?['target'] as String? ?? 'agents',
      force: argResults?['force'] as bool? ?? false,
      asJson: argResults?['json'] as bool? ?? false,
      skills: SkillCatalog.all(),
      commandName: 'skills init',
    );
  }
}

/// Installs one or more named Flutter skills into a project.
class SkillsAddSubcommand extends Command<int> {
  /// Creates a [SkillsAddSubcommand].
  SkillsAddSubcommand({Logger? logger, SkillInstaller? installer})
    : _logger = logger ?? Logger(),
      _installer = installer ?? const SkillInstaller() {
    argParser
      ..addOption(
        'path',
        abbr: 'p',
        help: 'Path to the Flutter project root.',
        defaultsTo: '.',
      )
      ..addOption(
        'target',
        abbr: 't',
        help:
            'Target layout: agents, claude, cursor, copilot, gemini, windsurf, or all.',
        defaultsTo: 'agents',
      )
      ..addFlag(
        'force',
        abbr: 'f',
        help: 'Overwrite existing skill files.',
        defaultsTo: false,
      )
      ..addFlag(
        'json',
        help: 'Emit output as JSON for AI agents and scripts.',
        defaultsTo: false,
      );
  }

  final Logger _logger;
  final SkillInstaller _installer;

  @override
  String get name => 'add';

  @override
  String get description => 'Install a specific Flutter skill by name.';

  @override
  Future<int> run() async {
    final skillName = argResults?.rest.isNotEmpty == true
        ? argResults!.rest.first
        : '';

    if (skillName.trim().isEmpty) {
      _logger.err(
        'Please specify a skill name. Run "fkit skills list" to see options.',
      );
      return ExitCode.usage.code;
    }

    final skill = SkillCatalog.findByName(skillName);
    if (skill == null) {
      _logger.err(
        'Unknown skill "$skillName". Available: '
        '${SkillCatalog.all().map((s) => s.name).join(', ')}.',
      );
      return ExitCode.usage.code;
    }

    return _installSkills(
      logger: _logger,
      installer: _installer,
      projectPath: argResults?['path'] as String? ?? '.',
      targetKey: argResults?['target'] as String? ?? 'agents',
      force: argResults?['force'] as bool? ?? false,
      asJson: argResults?['json'] as bool? ?? false,
      skills: [skill],
      commandName: 'skills add',
    );
  }
}

/// Installs official Dart & Flutter agent skills and pubspec package skills.
class SkillsOfficialSubcommand extends Command<int> {
  /// Creates a [SkillsOfficialSubcommand].
  SkillsOfficialSubcommand({Logger? logger, WorkflowRunner? runner})
    : _logger = logger ?? Logger(),
      _runner = runner ?? const WorkflowRunner() {
    argParser
      ..addOption(
        'path',
        abbr: 'p',
        help: 'Path to the Flutter project root.',
        defaultsTo: '.',
      )
      ..addOption(
        'agent',
        abbr: 'a',
        help: 'Agent flag passed to `npx skills add` (e.g. universal, claude).',
        defaultsTo: 'universal',
      )
      ..addFlag(
        'deps',
        help: 'Also run `dart run skills@ get --all` for pubspec dependencies.',
        defaultsTo: true,
      )
      ..addFlag(
        'dry-run',
        help: 'Print commands without executing them.',
        defaultsTo: false,
      )
      ..addFlag(
        'json',
        help: 'Emit output as JSON for AI agents and scripts.',
        defaultsTo: false,
      );
  }

  final Logger _logger;
  final WorkflowRunner _runner;

  @override
  String get name => 'official';

  @override
  String get description =>
      'Install official Dart & Flutter skills (dart-lang/skills, flutter/agent-plugins, dart run skills@).';

  @override
  Future<int> run() async {
    final projectPath = argResults?['path'] as String? ?? '.';
    final projectDir = Directory(projectPath);

    if (!FlutterProjectValidator.requireFlutterProject(
      projectDir,
      _logger,
      commandName: 'skills official',
    )) {
      return ExitCode.usage.code;
    }

    final agent = argResults?['agent'] as String? ?? 'universal';
    final includeDeps = argResults?['deps'] as bool? ?? true;
    final dryRun = argResults?['dry-run'] as bool? ?? false;
    final asJson = argResults?['json'] as bool? ?? false;

    final workflow = WorkflowDefinition(
      name: 'skills-sync',
      summary:
          'Install official Dart & Flutter skills and pubspec package skills.',
      steps: [
        WorkflowStep(
          name: 'Install official Dart skills',
          executable: 'npx',
          arguments: [
            'skills',
            'add',
            'dart-lang/skills',
            '--skill',
            '*',
            '--agent',
            agent,
            '--yes',
          ],
          description: 'Installs official skills from dart-lang/skills.',
        ),
        WorkflowStep(
          name: 'Install official Flutter skills',
          executable: 'npx',
          arguments: [
            'skills',
            'add',
            'flutter/agent-plugins',
            '--skill',
            '*',
            '--agent',
            agent,
            '--yes',
          ],
          description: 'Installs official skills from flutter/agent-plugins.',
        ),
        if (includeDeps)
          const WorkflowStep(
            name: 'Install pubspec package skills',
            executable: 'dart',
            arguments: ['run', 'skills@', 'get', '--all'],
            description:
                'Discovers and installs AI skills shipped by project dependencies.',
          ),
      ],
    );

    if (!asJson) {
      _logger.info(
        '${dryRun ? 'Previewing' : 'Installing'} official Dart & Flutter skills...',
      );
      _logger.info('');
    }

    Progress? activeProgress;
    final result = await _runner.run(
      workflow: workflow,
      projectDir: projectDir,
      dryRun: dryRun,
      onStepStart: asJson
          ? null
          : (step) {
              if (dryRun) {
                _logger.info('  • ${step.name}: ${step.commandPreview}');
              } else {
                activeProgress = _logger.progress(
                  '${step.name} (${step.commandPreview})...',
                );
              }
            },
      onStepComplete: asJson
          ? null
          : (stepResult) {
              if (dryRun) return;
              if (stepResult.succeeded) {
                activeProgress?.complete(stepResult.step.name);
              } else {
                activeProgress?.fail(
                  '${stepResult.step.name} failed (exit code ${stepResult.exitCode})',
                );
                if (stepResult.stderr.trim().isNotEmpty) {
                  _logger.err(stepResult.stderr.trim());
                }
              }
            },
    );

    if (asJson) {
      _logger.info(
        jsonEncode({
          'workflow': workflow.name,
          'dryRun': result.dryRun,
          'succeeded': result.succeeded,
          'steps': result.stepResults
              .map(
                (r) => {
                  'name': r.step.name,
                  'command': r.step.commandPreview,
                  'skipped': r.skipped,
                  'exitCode': r.exitCode,
                  'succeeded': r.succeeded,
                  if (r.stderr.trim().isNotEmpty) 'stderr': r.stderr.trim(),
                },
              )
              .toList(),
        }),
      );
      return result.succeeded ? ExitCode.success.code : ExitCode.software.code;
    }

    _logger.info('');
    if (result.succeeded) {
      _logger.success(
        dryRun
            ? 'Dry-run complete for official Dart & Flutter skills.'
            : 'Official Dart & Flutter skills installed successfully.',
      );
      return ExitCode.success.code;
    }

    return ExitCode.software.code;
  }
}

/// Parent `fkit skills` command for installing Flutter AI skills and guides.
class SkillsCommand extends Command<int> {
  /// Creates a [SkillsCommand].
  SkillsCommand({
    Logger? logger,
    SkillInstaller? installer,
    WorkflowRunner? workflowRunner,
  }) : _logger = logger ?? Logger() {
    addSubcommand(SkillsListSubcommand(logger: _logger));
    addSubcommand(SkillsInitSubcommand(logger: _logger, installer: installer));
    addSubcommand(SkillsAddSubcommand(logger: _logger, installer: installer));
    addSubcommand(
      SkillsOfficialSubcommand(logger: _logger, runner: workflowRunner),
    );
  }

  final Logger _logger;

  @override
  String get name => 'skills';

  @override
  String get description =>
      'Install architecture-aware Flutter skills and workflow guides for AI agents.';
}

int _installSkills({
  required Logger logger,
  required SkillInstaller installer,
  required String projectPath,
  required String targetKey,
  required bool force,
  required bool asJson,
  required List<SkillDefinition> skills,
  required String commandName,
}) {
  final projectDir = Directory(projectPath);

  if (!FlutterProjectValidator.requireFlutterProject(
    projectDir,
    logger,
    commandName: commandName,
  )) {
    return ExitCode.usage.code;
  }

  SkillTarget target;
  try {
    target = SkillTarget.fromKey(targetKey);
  } catch (e) {
    logger.err(
      'Invalid target "$targetKey". Use one of: '
      '${SkillTarget.values.map((t) => t.key).join(', ')}.',
    );
    return ExitCode.usage.code;
  }

  final result = installer.install(
    projectDir: projectDir,
    target: target,
    skills: skills,
    force: force,
  );

  if (asJson) {
    logger.info(
      jsonEncode({
        'target': target.key,
        'writtenFiles': result.writtenFiles,
        'skippedFiles': result.skippedFiles,
      }),
    );
    return ExitCode.success.code;
  }

  if (result.writtenFiles.isNotEmpty) {
    logger.success(
      '✓ Installed ${result.writtenFiles.length} skill/guide file(s) for ${target.label}:',
    );
    for (final path in result.writtenFiles) {
      logger.info('  ✓ $path');
    }
  }

  if (result.skippedFiles.isNotEmpty) {
    logger.info('');
    logger.warn(
      'Skipped ${result.skippedFiles.length} existing file(s) (use --force to overwrite):',
    );
    for (final path in result.skippedFiles) {
      logger.info('  − $path');
    }
  }

  return ExitCode.success.code;
}
