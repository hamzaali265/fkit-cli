import '../models/project_config.dart';

/// Metadata and content renderer for a reusable Flutter AI agent skill.
class SkillDefinition {
  /// Creates a skill definition.
  const SkillDefinition({
    required this.name,
    required this.description,
    required this.buildBody,
  });

  /// Stable kebab-case skill identifier (directory name under `skills/`).
  final String name;

  /// Concise description used in YAML frontmatter and CLI listings.
  final String description;

  /// Builds the Markdown instructions body tailored to [config].
  final String Function(ProjectConfig? config) buildBody;

  /// Renders the skill as a standard `SKILL.md` document.
  String renderSkillMd(ProjectConfig? config) {
    final buffer = StringBuffer()
      ..writeln('---')
      ..writeln('name: $name')
      ..writeln('description: $description')
      ..writeln('---')
      ..writeln()
      ..write(buildBody(config).trimRight())
      ..writeln();
    return buffer.toString();
  }

  /// Renders the skill as a Cursor `.mdc` rule file.
  String renderCursorRule(ProjectConfig? config) {
    final buffer = StringBuffer()
      ..writeln('---')
      ..writeln('description: $description')
      ..writeln('globs: ["lib/**/*.dart", "test/**/*.dart", "pubspec.yaml"]')
      ..writeln('alwaysApply: false')
      ..writeln('---')
      ..writeln()
      ..write(buildBody(config).trimRight())
      ..writeln();
    return buffer.toString();
  }

  /// Renders the skill as a GitHub Copilot `.instructions.md` file.
  String renderCopilotInstruction(ProjectConfig? config) {
    final buffer = StringBuffer()
      ..writeln('---')
      ..writeln('applyTo: "lib/**/*.dart,test/**/*.dart,pubspec.yaml"')
      ..writeln('---')
      ..writeln()
      ..write(buildBody(config).trimRight())
      ..writeln();
    return buffer.toString();
  }

  /// Renders the skill as a plain Markdown rule (e.g. Windsurf `.windsurf/rules`).
  String renderMarkdownRule(ProjectConfig? config) {
    return '${buildBody(config).trimRight()}\n';
  }
}

/// Curated catalog of day-to-day Flutter development skills and workflows.
class SkillCatalog {
  const SkillCatalog._();

  /// Returns all built-in Flutter skills.
  static List<SkillDefinition> all() => [
    SkillDefinition(
      name: 'flutter-architecture',
      description:
          'Follow the project architecture, layer boundaries, and naming conventions.',
      buildBody: _architectureBody,
    ),
    SkillDefinition(
      name: 'flutter-feature-workflow',
      description:
          'Scaffold and wire a complete Flutter feature end-to-end with tests.',
      buildBody: _featureWorkflowBody,
    ),
    SkillDefinition(
      name: 'flutter-testing-workflow',
      description:
          'Write focused unit, state, repository, and widget tests for Flutter code.',
      buildBody: _testingWorkflowBody,
    ),
    SkillDefinition(
      name: 'flutter-ui-performance',
      description:
          'Prevent unnecessary rebuilds, layout bugs, and jank in Flutter UI code.',
      buildBody: _uiPerformanceBody,
    ),
    SkillDefinition(
      name: 'flutter-debugging-workflow',
      description:
          'Diagnose Flutter layout, async/state, and native build errors systematically.',
      buildBody: _debuggingWorkflowBody,
    ),
    SkillDefinition(
      name: 'flutter-release-workflow',
      description:
          'Prepare, verify, and build production Flutter releases with flavors.',
      buildBody: _releaseWorkflowBody,
    ),
  ];

  /// Finds a skill by [name], or returns `null` if unknown.
  static SkillDefinition? findByName(String name) {
    final normalized = name.trim().toLowerCase();
    for (final skill in all()) {
      if (skill.name == normalized) return skill;
    }
    return null;
  }

  /// Renders a concise project-level `AGENTS.md` / `CLAUDE.md` index.
  static String renderProjectGuide(
    ProjectConfig? config,
    List<SkillDefinition> skills,
  ) {
    final stackSection = config == null
        ? '- No `.fkit.json` detected yet. Inspect `pubspec.yaml` and `lib/` before adding files.'
        : '''
- **Architecture**: ${config.architecture.label} (`${config.architecture.description}`)
- **State management**: ${config.stateManagement.label}
- **Routing**: ${config.routing.label}
- **Networking**: ${config.networking.label}
- **Storage**: ${config.storage.label}''';

    final skillsList = skills
        .map((s) => '- **${s.name}**: ${s.description}')
        .join('\n');

    return '''
# Flutter Project Guide

This project is managed with [fkit](https://pub.dev/packages/fkit_cli).

## Project Stack
$stackSection

## Day-to-Day Commands
- `fkit feature <name>` — Scaffold a new feature matching the project architecture.
- `fkit make <screen|controller|model|service|widget|test> <name>` — Generate a component.
- `fkit workflow check` — Verify formatting, run `flutter analyze`, and execute `flutter test`.
- `fkit workflow fix` — Apply `dart fix --apply` and format code.
- `fkit workflow gen` — Run `build_runner` and `flutter gen-l10n` when configured.
- `fkit doctor` — Check SDK and project health.

## Installed Skills
$skillsList

## Official Dart & Flutter Skills & Tooling
- Pull official Dart skills: `npx skills add dart-lang/skills --skill '*' --agent universal --yes`
- Pull official Flutter skills: `npx skills add flutter/agent-plugins --skill '*' --agent universal --yes`
- Pull package skills from `pubspec.yaml`: `dart run skills@ get --all`
- Or sync all at once with fkit: `fkit skills official` (or `fkit workflow run skills-sync`)
- Official MCP server (live analyzer, tests, runtime): `dart mcp-server`
''';
  }

  static String _architectureBody(ProjectConfig? config) {
    final archLine = config != null
        ? 'This project uses **${config.architecture.label}** architecture with **${config.stateManagement.label}**, **${config.routing.label}**, **${config.networking.label}**, and **${config.storage.label}**.'
        : 'Check `.fkit.json` (if present) and existing folders under `lib/` before adding new files.';

    final layout = switch (config?.architecture) {
      ArchitecturePattern.layerFirst =>
        '''
- `lib/domain/` — entities, repository contracts, and pure business rules
- `lib/data/` — models, DTOs, data sources, and repository implementations
- `lib/presentation/<feature>/` — views, widgets, and state controllers''',
      ArchitecturePattern.mvvm =>
        '''
- `lib/models/` — data models and serialization
- `lib/services/` — API, storage, and platform services
- `lib/viewmodels/` — state management and presentation logic
- `lib/views/` — UI screens and reusable widgets''',
      ArchitecturePattern.simpleMvc =>
        '''
- `lib/models/` — plain data models
- `lib/services/` — API and persistence helpers
- `lib/screens/` — app screens
- `lib/widgets/` — reusable UI components''',
      ArchitecturePattern.modular =>
        '''
- `lib/modules/<name>/models/` — module data models
- `lib/modules/<name>/repositories/` — abstract contracts & implementations
- `lib/modules/<name>/logic/` — Cubits/Notifiers/Controllers
- `lib/modules/<name>/providers/` — DI and provider wiring
- `lib/modules/<name>/screens/` — UI screens''',
      ArchitecturePattern.featureFirst || null =>
        '''
- `lib/features/<name>/domain/` — entities & repository contracts
- `lib/features/<name>/data/` — models, data sources, repository impls
- `lib/features/<name>/presentation/` — state controllers, views, widgets''',
    };

    return '''
# Flutter Architecture

$archLine

## Expected Folder Layout
$layout

## Boundaries & Rules
1. Keep UI widgets thin: trigger actions on the controller/notifier/cubit and render state.
2. Never call HTTP clients, databases, or `SharedPreferences` directly from widgets.
3. Keep domain entities free of Flutter UI imports (`package:flutter/material.dart`).
4. Place shared helpers and design-system widgets under `lib/core/` or `lib/shared/`.
5. Prefer existing abstractions in the repo over introducing duplicate wrappers.
''';
  }

  static String _featureWorkflowBody(ProjectConfig? config) {
    final stateTip = switch (config?.stateManagement) {
      StateManagement.bloc =>
        'Expose immutable states with `Equatable` and keep side effects inside Cubit/Bloc methods.',
      StateManagement.riverpod =>
        'Use typed providers/notifiers and watch only the slice of state needed by each widget.',
      StateManagement.provider =>
        'Keep `ChangeNotifier` small and scoped to the feature; notify listeners only on meaningful state transitions.',
      StateManagement.getx =>
        'Keep reactive state in the controller and register dependencies in the feature binding.',
      StateManagement.none || null =>
        'Isolate state updates in a `ValueNotifier`/`ChangeNotifier` when widget logic grows beyond a single screen.',
    };

    return '''
# Flutter Feature Workflow

Follow this sequence when adding a new feature:

1. **Scaffold the slice** using `fkit feature <name>` (or `fkit make` for individual files).
2. **Define the data contract**: add entities/models with explicit `fromJson`/`toJson` handling for missing or invalid fields.
3. **Implement repository/service**: wire networking/storage behind the repository interface so logic stays testable.
4. **Add state management**: $stateTip
5. **Build the UI**: handle loading, empty, error, and loaded states cleanly with accessible labels.
6. **Wire navigation & assets**: register the route and run `fkit assets gen` if new assets were added.
7. **Add focused tests**: create tests with `fkit make test <name>` covering success, empty, and failure paths.
8. **Verify**: run `fkit workflow check` before finishing.
''';
  }

  static String _testingWorkflowBody(ProjectConfig? config) {
    return '''
# Flutter Testing Workflow

Write fast, deterministic tests at stable boundaries:

1. **Model tests**: verify `fromJson`/`toJson` round-trips and safe defaults on missing keys.
2. **Repository / service tests**: fake the network/storage dependency and assert both happy paths and error handling.
3. **State controller tests**: verify initial state, loading transitions, loaded data, and error recovery.
4. **Widget tests**: pump the widget inside `MaterialApp`, drive real user interactions (`tap`, `enterText`), and assert visible outcomes—not private implementation details.
5. **Run verification**:
   - Quick suite: `fkit workflow run test`
   - With coverage: `fkit workflow run test --coverage`
   - Full check: `fkit workflow run check`

Avoid flaky `Future.delayed` sleeps; use `pump()` / `pumpAndSettle()` and injected fakes.
''';
  }

  static String _uiPerformanceBody(ProjectConfig? config) {
    return '''
# Flutter UI & Performance Checklist

Keep Flutter frames smooth and layouts resilient:

1. Use `const` constructors on static widgets and decorations to minimize rebuilds.
2. Keep `build()` methods pure and lightweight—never perform I/O or heavy sorting inside `build()`.
3. Narrow state subscriptions (e.g. `BlocSelector`, `select`, `Consumer`) so only affected subtrees rebuild.
4. Use lazy builders (`ListView.builder`, `GridView.builder`, `CustomScrollView` slivers) for dynamic lists.
5. Test layouts with narrow screens, keyboard open, and larger text scales to catch `RenderFlex` overflows.
6. Clean up unused assets periodically with `fkit assets clean` and reference assets via `AppAssets`.
7. Extract repeated visual components with `fkit make widget <name>`.
''';
  }

  static String _debuggingWorkflowBody(ProjectConfig? config) {
    return '''
# Flutter Debugging Workflow

Diagnose issues systematically instead of guessing:

1. **Check the environment first**: run `fkit doctor` when builds fail unexpectedly.
2. **Reproduce with the smallest command**: capture the exact failing test, route, or screen state.
3. **Categorize the failure**:
   - *Layout overflow*: inspect the parent constraint chain (`Expanded`, `Flexible`, `SingleChildScrollView`).
   - *Null / parsing crash*: inspect the raw JSON payload and model `fromJson` assumptions.
   - *Stale UI*: verify equality/immutability (`Equatable`, `copyWith`) and listener disposal.
   - *Generated code drift*: run `fkit workflow run gen`.
   - *Native / cache issue*: run `fkit workflow run clean` (add `--pods` on macOS if CocoaPods is out of sync).
4. **Fix the root cause** and add a regression test or run `fkit workflow run check`.
''';
  }

  static String _releaseWorkflowBody(ProjectConfig? config) {
    return '''
# Flutter Release Workflow

Run this checklist before shipping a build:

1. Confirm version and build number in `pubspec.yaml`.
2. Ensure clean formatting, zero analyzer issues, and passing tests:
   `fkit workflow run check`
3. Regenerate code and localizations if applicable:
   `fkit workflow run gen`
4. Verify assets have no dead files:
   `fkit assets clean`
5. Build the flavored release artifact:
   `fkit workflow run release --target <apk|appbundle|ipa|web> --flavor prod`
6. Smoke-test the release binary on a real device (cold start, auth, offline/error states, deep links).
''';
  }
}
