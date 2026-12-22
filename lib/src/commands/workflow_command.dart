import 'dart:convert';
import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:mason_logger/mason_logger.dart';

import '../generator/flutter_project_validator.dart';
import '../prompts/cli_ui.dart';
import '../workflows/workflow_runner.dart';

/// Lists available day-to-day Flutter development workflows.
class WorkflowListSubcommand extends Command<int> {
  /// Creates a [WorkflowListSubcommand].
  WorkflowListSubcommand({Logger? logger})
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
  String get description => 'List built-in Flutter development workflows.';

  @override
  Future<int> run() async {
    final workflows = WorkflowCatalog.all();
    final asJson = argResults?['json'] as bool? ?? false;

    if (asJson) {
      _logger.info(
        jsonEncode({
          'workflows': workflows
              .map(
                (w) => {
                  'name': w.name,
                  'summary': w.summary,
                  'steps': w.steps
                      .map((s) => {'name': s.name, 'command': s.commandPreview})
                      .toList(),
                },
              )
              .toList(),
        }),
      );
      return ExitCode.success.code;
    }

    _ui.printListCategory(
      'Day-to-Day Flutter Workflows',
      workflows.map((w) => MapEntry(w.name, w.summary)).toList(),
    );
    _logger.info('');
    _logger.info('  Run a workflow with: fkit workflow run <name>');
    _logger.info('  Preview commands:    fkit workflow run <name> --dry-run');
    _logger.info('');
    return ExitCode.success.code;
  }
}

/// Runs a named day-to-day Flutter development workflow.
class WorkflowRunSubcommand extends Command<int> {
  /// Creates a [WorkflowRunSubcommand].
  WorkflowRunSubcommand({Logger? logger, WorkflowRunner? runner})
    : _logger = logger ?? Logger(),
      _runner = runner ?? const WorkflowRunner() {
    argParser
      ..addOption(
        'path',
        abbr: 'p',
        help: 'Path to the Flutter project root.',
        defaultsTo: '.',
      )
      ..addFlag(
        'dry-run',
        help: 'Print workflow commands without executing them.',
        defaultsTo: false,
      )
      ..addFlag(
        'coverage',
        help: 'Collect test coverage (for test/check/release workflows).',
        defaultsTo: false,
      )
      ..addFlag(
        'pods',
        help: 'Also run CocoaPods install on macOS (for clean workflow).',
        defaultsTo: false,
      )
      ..addOption(
        'target',
        abbr: 't',
        help: 'Build target for release workflow (apk, appbundle, ipa, web).',
        defaultsTo: 'apk',
      )
      ..addOption(
        'flavor',
        abbr: 'f',
        help: 'Optional flavor name for release builds (e.g. dev, prod).',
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
  String get name => 'run';

  @override
  String get description =>
      'Run a Flutter workflow (check, fix, gen, test, clean, release).';

  @override
  Future<int> run() async {
    final projectPath = argResults?['path'] as String? ?? '.';
    final projectDir = Directory(projectPath);

    if (!FlutterProjectValidator.requireFlutterProject(
      projectDir,
      _logger,
      commandName: 'workflow run',
    )) {
      return ExitCode.usage.code;
    }

    final workflowName = argResults?.rest.isNotEmpty == true
        ? argResults!.rest.first
        : '';

    if (workflowName.trim().isEmpty) {
      _logger.err(
        'Please specify a workflow name. Run "fkit workflow list" to see options.',
      );
      return ExitCode.usage.code;
    }

    final dryRun = argResults?['dry-run'] as bool? ?? false;
    final coverage = argResults?['coverage'] as bool? ?? false;
    final includePods = argResults?['pods'] as bool? ?? false;
    final target = argResults?['target'] as String? ?? 'apk';
    final flavor = argResults?['flavor'] as String?;
    final asJson = argResults?['json'] as bool? ?? false;

    final workflow = WorkflowCatalog.findByName(
      workflowName,
      coverage: coverage,
      includePods: includePods,
      target: target,
      flavor: flavor,
    );

    if (workflow == null) {
      _logger.err(
        'Unknown workflow "$workflowName". Available: '
        '${WorkflowCatalog.all().map((w) => w.name).join(', ')}.',
      );
      return ExitCode.usage.code;
    }

    if (!asJson) {
      _logger.info(
        '${dryRun ? 'Previewing' : 'Running'} workflow "${workflow.name}": ${workflow.summary}',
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
              if (stepResult.skipped) {
                _logger.info(
                  '  − Skipped "${stepResult.step.name}" (not applicable to this project)',
                );
                return;
              }
              if (dryRun) return;

              if (stepResult.succeeded) {
                activeProgress?.complete(stepResult.step.name);
              } else {
                activeProgress?.fail(
                  '${stepResult.step.name} failed (exit code ${stepResult.exitCode})',
                );
                if (stepResult.stderr.trim().isNotEmpty) {
                  _logger.err(stepResult.stderr.trim());
                } else if (stepResult.stdout.trim().isNotEmpty) {
                  _logger.info(stepResult.stdout.trim());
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
            ? 'Dry-run complete for "${workflow.name}".'
            : 'Workflow "${workflow.name}" completed successfully.',
      );
      return ExitCode.success.code;
    }

    return ExitCode.software.code;
  }
}

/// Parent `fkit workflow` command for day-to-day Flutter development tasks.
class WorkflowCommand extends Command<int> {
  /// Creates a [WorkflowCommand].
  WorkflowCommand({Logger? logger, WorkflowRunner? runner})
    : _logger = logger ?? Logger() {
    addSubcommand(WorkflowListSubcommand(logger: _logger));
    addSubcommand(WorkflowRunSubcommand(logger: _logger, runner: runner));
  }

  final Logger _logger;

  @override
  String get name => 'workflow';

  @override
  String get description =>
      'Run repeatable day-to-day Flutter workflows (check, fix, gen, test, clean, release).';
}
