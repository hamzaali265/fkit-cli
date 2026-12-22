import 'dart:io';

import 'package:path/path.dart' as p;

/// Function signature for running an external process in a workflow step.
typedef ProcessExecutor =
    Future<ProcessResult> Function(
      String executable,
      List<String> arguments, {
      String? workingDirectory,
      bool runInShell,
    });

/// A single executable step inside a [WorkflowDefinition].
class WorkflowStep {
  /// Creates a workflow step.
  const WorkflowStep({
    required this.name,
    required this.executable,
    required this.arguments,
    this.description = '',
    this.condition,
  });

  /// Short human-readable label for the step.
  final String name;

  /// Command executable to invoke (e.g. `dart`, `flutter`).
  final String executable;

  /// Arguments passed to [executable].
  final List<String> arguments;

  /// Optional short description explaining the purpose of the step.
  final String description;

  /// Optional predicate deciding whether this step applies to the project.
  final bool Function(Directory projectDir)? condition;

  /// Formatted shell command preview.
  String get commandPreview => '$executable ${arguments.join(' ')}'.trim();
}

/// Reusable multi-step day-to-day Flutter workflow definition.
class WorkflowDefinition {
  /// Creates a workflow definition.
  const WorkflowDefinition({
    required this.name,
    required this.summary,
    required this.steps,
  });

  /// Stable CLI identifier (e.g. `check`, `fix`, `gen`).
  final String name;

  /// One-line description shown in listings.
  final String summary;

  /// Ordered steps executed by this workflow.
  final List<WorkflowStep> steps;
}

/// Outcome of running a single [WorkflowStep].
class WorkflowStepResult {
  /// Creates a step execution result.
  const WorkflowStepResult({
    required this.step,
    required this.exitCode,
    required this.skipped,
    this.stdout = '',
    this.stderr = '',
  });

  /// The executed (or skipped) step.
  final WorkflowStep step;

  /// Exit code returned by the process (`0` if skipped or dry-run).
  final int exitCode;

  /// Whether the step was skipped because its condition returned `false`.
  final bool skipped;

  /// Captured standard output.
  final String stdout;

  /// Captured standard error.
  final String stderr;

  /// Whether the step succeeded or was cleanly skipped.
  bool get succeeded => skipped || exitCode == 0;
}

/// Overall result of executing a [WorkflowDefinition].
class WorkflowRunResult {
  /// Creates a workflow run result.
  const WorkflowRunResult({
    required this.workflow,
    required this.stepResults,
    required this.dryRun,
  });

  /// The workflow that was executed.
  final WorkflowDefinition workflow;

  /// Ordered results for every step evaluated.
  final List<WorkflowStepResult> stepResults;

  /// Whether the run was a dry-run preview without executing processes.
  final bool dryRun;

  /// Whether every step succeeded (or was skipped).
  bool get succeeded => stepResults.every((r) => r.succeeded);

  /// The first failed step, if any.
  WorkflowStepResult? get failedStep {
    for (final result in stepResults) {
      if (!result.succeeded) return result;
    }
    return null;
  }
}

/// Built-in catalog of day-to-day Flutter development workflows.
class WorkflowCatalog {
  const WorkflowCatalog._();

  /// Returns whether `pubspec.yaml` declares `build_runner`.
  static bool hasBuildRunner(Directory projectDir) {
    final pubspec = File(p.join(projectDir.path, 'pubspec.yaml'));
    if (!pubspec.existsSync()) return false;
    return pubspec.readAsStringSync().contains('build_runner');
  }

  /// Returns whether the project has an `l10n.yaml` configuration file.
  static bool hasL10n(Directory projectDir) {
    return File(p.join(projectDir.path, 'l10n.yaml')).existsSync();
  }

  /// Returns whether the project has a `test/` directory.
  static bool hasTests(Directory projectDir) {
    return Directory(p.join(projectDir.path, 'test')).existsSync();
  }

  /// Returns whether the project has an `ios/Podfile` file.
  static bool hasIosPodfile(Directory projectDir) {
    return File(p.join(projectDir.path, 'ios', 'Podfile')).existsSync();
  }

  /// Builds the ordered list of standard day-to-day Flutter workflows.
  static List<WorkflowDefinition> all({
    bool coverage = false,
    bool includePods = false,
    String target = 'apk',
    String? flavor,
  }) {
    final testArgs = <String>['test', if (coverage) '--coverage'];
    final buildArgs = <String>[
      'build',
      target,
      if (flavor != null && flavor.trim().isNotEmpty) ...[
        '--flavor',
        flavor.trim(),
        '-t',
        'lib/main_${flavor.trim()}.dart',
      ],
    ];

    return [
      WorkflowDefinition(
        name: 'check',
        summary: 'Verify formatting, run static analysis, and execute tests.',
        steps: [
          const WorkflowStep(
            name: 'Check formatting',
            executable: 'dart',
            arguments: [
              'format',
              '--output=none',
              '--set-exit-if-changed',
              '.',
            ],
            description: 'Ensures source code matches dart format.',
          ),
          const WorkflowStep(
            name: 'Analyze project',
            executable: 'flutter',
            arguments: ['analyze'],
            description: 'Runs Flutter static analysis and lint rules.',
          ),
          WorkflowStep(
            name: 'Run tests',
            executable: 'flutter',
            arguments: testArgs,
            description: 'Runs the unit and widget test suite.',
            condition: hasTests,
          ),
        ],
      ),
      const WorkflowDefinition(
        name: 'fix',
        summary: 'Apply automated Dart fixes and format lib/ and test/.',
        steps: [
          WorkflowStep(
            name: 'Apply Dart fixes',
            executable: 'dart',
            arguments: ['fix', '--apply'],
            description: 'Applies safe automated analyzer quick-fixes.',
          ),
          WorkflowStep(
            name: 'Format code',
            executable: 'dart',
            arguments: ['format', '.'],
            description: 'Formats all Dart files in the project.',
          ),
        ],
      ),
      WorkflowDefinition(
        name: 'gen',
        summary: 'Run code generation (build_runner & flutter gen-l10n).',
        steps: [
          WorkflowStep(
            name: 'Run build_runner',
            executable: 'dart',
            arguments: [
              'run',
              'build_runner',
              'build',
              '--delete-conflicting-outputs',
            ],
            description: 'Generates Freezed, JSON, auto_route, and DI code.',
            condition: hasBuildRunner,
          ),
          WorkflowStep(
            name: 'Generate localizations',
            executable: 'flutter',
            arguments: ['gen-l10n'],
            description: 'Generates AppLocalizations from ARB files.',
            condition: hasL10n,
          ),
        ],
      ),
      WorkflowDefinition(
        name: 'test',
        summary: 'Run Flutter tests (supports --coverage).',
        steps: [
          WorkflowStep(
            name: 'Run Flutter test suite',
            executable: 'flutter',
            arguments: testArgs,
            description: 'Executes all tests under test/.',
            condition: hasTests,
          ),
        ],
      ),
      WorkflowDefinition(
        name: 'clean',
        summary: 'Clean build cache and re-fetch dependencies.',
        steps: [
          const WorkflowStep(
            name: 'Flutter clean',
            executable: 'flutter',
            arguments: ['clean'],
            description: 'Removes build/ and .dart_tool/ artifacts.',
          ),
          const WorkflowStep(
            name: 'Fetch packages',
            executable: 'flutter',
            arguments: ['pub', 'get'],
            description: 'Resolves pub dependencies.',
          ),
          if (includePods && Platform.isMacOS)
            WorkflowStep(
              name: 'Install CocoaPods',
              executable: 'pod',
              arguments: ['install', '--project-directory=ios'],
              description: 'Re-syncs iOS CocoaPods dependencies.',
              condition: hasIosPodfile,
            ),
        ],
      ),
      WorkflowDefinition(
        name: 'release',
        summary: 'Verify analysis & tests, then build a release artifact.',
        steps: [
          const WorkflowStep(
            name: 'Analyze project',
            executable: 'flutter',
            arguments: ['analyze'],
            description: 'Blocks release build on static analysis errors.',
          ),
          WorkflowStep(
            name: 'Run tests',
            executable: 'flutter',
            arguments: testArgs,
            description: 'Blocks release build on failing tests.',
            condition: hasTests,
          ),
          WorkflowStep(
            name: 'Build release ($target)',
            executable: 'flutter',
            arguments: buildArgs,
            description: 'Compiles the target release artifact.',
          ),
        ],
      ),
      const WorkflowDefinition(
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
              'universal',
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
              'universal',
              '--yes',
            ],
            description: 'Installs official skills from flutter/agent-plugins.',
          ),
          WorkflowStep(
            name: 'Install pubspec package skills',
            executable: 'dart',
            arguments: ['run', 'skills@', 'get', '--all'],
            description:
                'Discovers and installs AI skills shipped by project dependencies.',
          ),
        ],
      ),
    ];
  }

  /// Looks up a workflow by [name], returning `null` if unknown.
  static WorkflowDefinition? findByName(
    String name, {
    bool coverage = false,
    bool includePods = false,
    String target = 'apk',
    String? flavor,
  }) {
    final normalized = name.trim().toLowerCase();
    for (final wf in all(
      coverage: coverage,
      includePods: includePods,
      target: target,
      flavor: flavor,
    )) {
      if (wf.name == normalized) return wf;
    }
    return null;
  }
}

/// Executes [WorkflowDefinition] steps sequentially with optional dry-run mode.
class WorkflowRunner {
  /// Creates a [WorkflowRunner] with an optional injectable [processExecutor].
  const WorkflowRunner({ProcessExecutor? processExecutor})
    : _processExecutor = processExecutor ?? _defaultExecutor;

  final ProcessExecutor _processExecutor;

  static Future<ProcessResult> _defaultExecutor(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    bool runInShell = true,
  }) {
    return Process.run(
      executable,
      arguments,
      workingDirectory: workingDirectory,
      runInShell: runInShell,
    );
  }

  /// Executes [workflow] inside [projectDir], stopping on the first failure.
  Future<WorkflowRunResult> run({
    required WorkflowDefinition workflow,
    required Directory projectDir,
    bool dryRun = false,
    void Function(WorkflowStep step)? onStepStart,
    void Function(WorkflowStepResult result)? onStepComplete,
  }) async {
    final results = <WorkflowStepResult>[];

    for (final step in workflow.steps) {
      final applies = step.condition == null || step.condition!(projectDir);
      if (!applies) {
        final skippedResult = WorkflowStepResult(
          step: step,
          exitCode: 0,
          skipped: true,
        );
        results.add(skippedResult);
        onStepComplete?.call(skippedResult);
        continue;
      }

      onStepStart?.call(step);

      if (dryRun) {
        final previewResult = WorkflowStepResult(
          step: step,
          exitCode: 0,
          skipped: false,
        );
        results.add(previewResult);
        onStepComplete?.call(previewResult);
        continue;
      }

      final processResult = await _processExecutor(
        step.executable,
        step.arguments,
        workingDirectory: projectDir.path,
        runInShell: true,
      );

      final stepResult = WorkflowStepResult(
        step: step,
        exitCode: processResult.exitCode,
        skipped: false,
        stdout: processResult.stdout.toString(),
        stderr: processResult.stderr.toString(),
      );
      results.add(stepResult);
      onStepComplete?.call(stepResult);

      if (!stepResult.succeeded) {
        break;
      }
    }

    return WorkflowRunResult(
      workflow: workflow,
      stepResults: results,
      dryRun: dryRun,
    );
  }
}
