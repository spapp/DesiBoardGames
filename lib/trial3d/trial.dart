/// The Ludo 3D trial. It is switched on only by `trial3d.command`, which
/// builds with `--dart-define=TRIAL_3D=true`. Every other build, and every
/// test, keeps the flat board and never starts the 3D engine.
const trial3d = bool.fromEnvironment('TRIAL_3D');

/// Changes with every trial build. The speed test runs once for each, and
/// after that the app opens like the real one.
const trialRun = String.fromEnvironment('TRIAL_RUN');
