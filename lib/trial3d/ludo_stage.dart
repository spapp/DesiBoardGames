import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/animation.dart' show Curves;
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../games/ludo/ludo_engine.dart';
import '../games/race/race_session.dart';
import '../widgets/art.dart';
import '../widgets/ludo_board.dart';
import 'solid.dart';

/// The Ludo table in 3D: a turned wooden table, the board, sixteen pawns, a
/// brass plate with one die, and an oil lamp for each player.
///
/// It only shows what the game says. The rules, the fair dice and the timing
/// all stay in the engine and its controller.
class LudoStage {
  final Scene scene = Scene();

  /// The board is [_side] wide and its painted face lies at height [_top].
  static const _side = 10.0;
  static const _top = 0.42;
  static const double _square = _side / LudoBoardView.cells;
  static const _plate = (y: -0.3, z: -9.1, radius: 2.7);
  static const _dieSize = 1.35;

  final List<_Piece> _pieces = [];
  final List<Node> _rings = [];
  final List<_Lamp> _lamps = [];
  late final Node _dieNode;
  late final Node _yard;
  late final Node _ready;
  Node? _lampLight;

  /// The phone asks for less motion: everything jumps to where it belongs.
  bool still = false;

  double _time = 0;
  double _width = 0.5;
  int _active = -1;

  int _face = 6;
  double _throw = 1;
  bool _wasRolling = false;

  // The camera glides to where the turn is. It starts high and far away.
  double _arrive = 0;
  double _orbit = 0;
  double _focusX = 0;
  double _focusZ = 0;
  PerspectiveCamera camera = PerspectiveCamera();

  /// How many of the last frames showed an old picture, because the graphics
  /// chip was still busy with the one before.
  int get heldFrames => scene.pacedFrameCount;

  Future<void> build() async {
    await Scene.initializeStaticResources();
    final board = await _paint(1024, LudoBoardView.art.paint);
    final wooden = await _paint(
      512,
      (canvas, size) => wood(
        canvas,
        ui.Offset.zero & size,
        const ui.Color(0xFF8A4322),
        const ui.Color(0xFF3A150B),
        5,
      ),
    );
    final glow = await _paint(128, _glow);
    final floor = await _paint(512, _floor);

    final gloss = PhysicallyBasedMaterial()
      ..metallicFactor = 0
      ..roughnessFactor = 0.26;
    final brass = PhysicallyBasedMaterial()
      ..metallicFactor = 1
      ..roughnessFactor = 0.3;
    final timber = PhysicallyBasedMaterial(baseColorTexture: wooden)
      ..metallicFactor = 0
      ..roughnessFactor = 0.42;
    final light = UnlitMaterial();

    _table(timber, brass, floor);
    _boardOn(board, timber, brass);
    _plateOn(brass, light);
    for (var p = 0; p < LudoBoard.players; p++) {
      _lamp(p, gloss, glow);
      final shape = pawn(p, linear(playerPaints[p].color));
      for (var t = 0; t < LudoBoard.tokens; t++) {
        final node = Node(mesh: Mesh(shape, gloss));
        scene.add(node);
        _pieces.add(_Piece(p, t, node));
      }
    }
    _dieNode = Node(mesh: Mesh(die(), gloss));
    scene.add(_dieNode);

    final gold = linear(const ui.Color(0xFFFFD34E));
    final ring = (Solid()..ring(0.42, 0.055, gold, sides: 28)).build();
    for (var t = 0; t < LudoBoard.tokens; t++) {
      final node = _quiet(Node(mesh: Mesh(ring, light)))..visible = false;
      _rings.add(node);
      scene.add(node);
    }

    scene
      ..environmentIntensity = 0.6
      ..antiAliasingMode = AntiAliasingMode.auto;
    quality(full: true);
    _lampLight = Node()
      ..addComponent(
        PointLightComponent(
          PointLight(color: vm.Vector3(1, 0.62, 0.26), intensity: 9, range: 9),
        ),
      );
    scene.add(_lampLight!);
    _look();
  }

  /// The two levels compared by the speed test: everything on, or soft edges
  /// with no shadows for weaker phones.
  void quality({required bool full}) {
    scene
      // Two frames at once: with one, a phone that needs a little more than
      // a frame's time drops to half speed.
      ..maxGpuFramesInFlight = 2
      ..renderScale = full ? 0.85 : 0.7
      ..directionalLight = DirectionalLight(
        direction: vm.Vector3(9, -22, 12),
        color: vm.Vector3(1, 0.93, 0.82),
        intensity: 2.6,
        castsShadow: full,
        shadowCascadeCount: 1,
        shadowMaxDistance: 75,
        shadowMapResolution: 1024,
        shadowSoftness: 0.09,
        shadowAmbientStrength: 0.35,
      );
  }

  void dispose() => scene.dispose();

  // --- Building -----------------------------------------------------------

  static Future<Texture2D> _paint(
    int side,
    void Function(ui.Canvas, ui.Size) draw,
  ) async {
    final recorder = ui.PictureRecorder();
    draw(ui.Canvas(recorder), ui.Size.square(side.toDouble()));
    final picture = recorder.endRecording();
    final image = await picture.toImage(side, side);
    picture.dispose();
    try {
      return await Texture2D.fromImage(image);
    } finally {
      image.dispose();
    }
  }

  static void _glow(ui.Canvas canvas, ui.Size size) {
    final box = ui.Offset.zero & size;
    canvas.drawRect(
      box,
      ui.Paint()
        ..shader = ui.Gradient.radial(
          box.center,
          size.width / 2,
          const [
            ui.Color(0xFFFFE9B8),
            ui.Color(0x80FFB24A),
            ui.Color(0x00FF9A2E),
          ],
          const [0, 0.22, 1],
        ),
    );
  }

  /// A painted flower on the floor that fades into the room.
  static void _floor(ui.Canvas canvas, ui.Size size) {
    final box = ui.Offset.zero & size;
    final middle = box.center;
    final r = size.width / 2;
    canvas.saveLayer(box, ui.Paint());
    for (final (reach, count, color) in const [
      (0.98, 40, ui.Color(0xFF7A4A1C)),
      (0.84, 32, ui.Color(0xFF6A2A1A)),
      (0.7, 24, ui.Color(0xFFA9742A)),
      (0.54, 16, ui.Color(0xFF5A1F14)),
    ]) {
      petals(canvas, middle, r * reach, count, color);
    }
    canvas
      ..drawRect(
        box,
        ui.Paint()
          ..blendMode = ui.BlendMode.dstIn
          ..shader = ui.Gradient.radial(
            middle,
            r,
            const [
              ui.Color(0xB3000000),
              ui.Color(0x99000000),
              ui.Color(0x00000000),
            ],
            const [0, 0.6, 1],
          ),
      )
      ..restore();
  }

  /// Something that never moves, so its shadow is drawn once and kept.
  void _fixed(Geometry shape, Material material, [vm.Matrix4? at]) {
    scene.add(
      Node(mesh: Mesh(shape, material), localTransform: at)
        ..shadowStatic = true,
    );
  }

  static Node _quiet(Node node) =>
      node..shadowCastingMode = ShadowCastingMode.off;

  void _table(
    PhysicallyBasedMaterial timber,
    PhysicallyBasedMaterial brass,
    Texture2D floor,
  ) {
    final white = vm.Vector4(1, 1, 1, 1);
    final gold = linear(const ui.Color(0xFFF0BC55));
    _fixed(
      (Solid()..turned(
            const [
              (0, -2.2), (7.3, -2.2), (7.4, -2), (7.1, -1.8), (6.3, -1.6), //
              (5.9, -1.2), (6.1, -0.9), (6.9, -0.7), (7.2, -0.55), (7.2, -0.36),
              (7.1, -0.35), (0, -0.35),
            ],
            white,
            sides: 64,
          ))
          .build(),
      timber,
    );
    _fixed(
      (Solid()
            ..ring(7.35, 0.09, gold, sides: 72, at: pose(0, -2, 0))
            ..ring(7.22, 0.1, gold, sides: 72, at: pose(0, -0.45, 0))
            ..ring(5.93, 0.07, gold, sides: 64, at: pose(0, -1.2, 0)))
          .build(),
      brass,
    );
    scene.add(
      _quiet(
        Node(
          localTransform: pose(0, -2.24, 0),
          mesh: Mesh(
            PlaneGeometry(width: 34, depth: 34),
            PhysicallyBasedMaterial(baseColorTexture: floor)
              ..metallicFactor = 0
              ..roughnessFactor = 0.5
              ..alphaMode = AlphaMode.blend,
          ),
        ),
      ),
    );
  }

  void _boardOn(
    Texture2D painted,
    PhysicallyBasedMaterial timber,
    PhysicallyBasedMaterial brass,
  ) {
    const half = _side / 2;
    _fixed(
      CuboidGeometry(vm.Vector3(_side, 0.76, _side)),
      timber,
      pose(0, _top - 0.39, 0),
    );
    // A raised rail on each side, and a brass knob on each corner.
    for (final (x, z, long, deep) in const [
      (0.0, half + 0.25, _side + 1, 0.5),
      (0.0, -half - 0.25, _side + 1, 0.5),
      (half + 0.25, 0.0, 0.5, _side),
      (-half - 0.25, 0.0, 0.5, _side),
    ]) {
      _fixed(
        CuboidGeometry(vm.Vector3(long, 0.94, deep)),
        timber,
        pose(x, 0.12, z),
      );
    }
    final gold = linear(const ui.Color(0xFFF2C75C));
    final knobs = Solid();
    for (final (x, z) in const [(1, 1), (1, -1), (-1, 1), (-1, -1)]) {
      knobs.ball(
        0.32,
        gold,
        at: pose(x * (half + 0.25), 0.62, z * (half + 0.25)),
      );
    }
    for (final (r, c) in const [(3, 3), (3, 12), (12, 12), (12, 3)]) {
      final at = _place((r.toDouble(), c.toDouble()));
      knobs.ring(2.28 * _square, 0.05, gold, at: pose(at.x, _top + 0.03, at.y));
    }
    const peak = 0.42;
    knobs.ball(0.19, gold, at: pose(0, _top + peak, 0));
    _fixed(knobs.build(), brass);

    // The painted face. The first row of the picture is the far side.
    _fixed(
      MeshGeometry.fromArrays(
        positions: _floats(const [
          -half, _top, half, half, _top, half, //
          half, _top, -half, -half, _top, -half,
        ]),
        normals: _floats(const [0, 1, 0, 0, 1, 0, 0, 1, 0, 0, 1, 0]),
        texCoords: _floats(const [0, 0, 1, 0, 1, 1, 0, 1]),
        indices: const [0, 1, 2, 0, 2, 3],
      ),
      PhysicallyBasedMaterial(baseColorTexture: painted)
        ..metallicFactor = 0
        ..roughnessFactor = 0.34,
    );

    // The four coloured sides of the finishing pyramid.
    const w = 1.5 * _square;
    final corners = [
      vm.Vector3(-w, _top + 0.01, -w),
      vm.Vector3(-w, _top + 0.01, w),
      vm.Vector3(w, _top + 0.01, w),
      vm.Vector3(w, _top + 0.01, -w),
    ];
    final tip = vm.Vector3(0, _top + peak, 0);
    final pyramid = Solid();
    for (var p = 0; p < LudoBoard.players; p++) {
      pyramid.facet(
        corners[p],
        corners[(p + 1) % 4],
        tip,
        linear(playerPaints[p].color),
        out: vm.Vector3(0, 1, 0),
      );
    }
    _fixed(
      pyramid.build(),
      PhysicallyBasedMaterial()
        ..metallicFactor = 0
        ..roughnessFactor = 0.6,
    );
  }

  void _plateOn(PhysicallyBasedMaterial brass, UnlitMaterial light) {
    final gold = linear(const ui.Color(0xFFF0BC55));
    _fixed(
      (Solid()
            ..turned(
              const [
                (0, -0.1), (2.1, -0.1), (2.42, 0.02), (2.62, 0.32), //
                (2.68, 0.44), (2.6, 0.42), (2.35, 0.12), (2, 0.02), (0, 0),
              ],
              gold,
              sides: 64,
            )
            ..ring(1.9, 0.03, gold, at: pose(0, 0.03, 0))
            ..ring(1.2, 0.03, gold, at: pose(0, 0.02, 0)))
          .build(),
      brass,
      pose(0, _plate.y, _plate.z),
    );
    // A leg, so the plate does not float beside the table.
    _fixed(
      (Solid()..turned(
            const [
              (0, -2.2), (1.5, -2.2), (1.4, -2), (0.5, -1.7), (0.5, -0.8), //
              (1.3, -0.45), (0, -0.41),
            ],
            gold,
            sides: 32,
          ))
          .build(),
      brass,
      pose(0, 0, _plate.z),
    );
    final bright = linear(const ui.Color(0xFFFFE9A8));
    _ready = _quiet(
      Node(
        localTransform: pose(0, _plate.y + 0.44, _plate.z),
        mesh: Mesh(
          (Solid()..ring(2.86, 0.07, bright, sides: 64)).build(),
          light,
        ),
      ),
    )..visible = false;
    scene.add(_ready);

    // A bright border for the yard of the player whose turn it is.
    const reach = 2.86 * _square;
    const wide = 0.09;
    final border = Solid();
    for (final (x, z, a, b) in const [
      (0.0, reach, reach + wide, wide),
      (0.0, -reach, reach + wide, wide),
      (reach, 0.0, wide, reach - wide),
      (-reach, 0.0, wide, reach - wide),
    ]) {
      border.slab(
        [(x - a, z - b), (x + a, z - b), (x + a, z + b), (x - a, z + b)],
        0.05,
        bright,
      );
    }
    _yard = _quiet(Node(mesh: Mesh(border.build(), light)))..visible = false;
    scene.add(_yard);
  }

  /// Red, green, yellow, blue: the same corners as their yards.
  static const _lampPlaces = [
    (-6.1, 7.2),
    (6.1, 7.2),
    (5.3, -7.7),
    (-5.3, -7.7),
  ];

  void _lamp(int player, PhysicallyBasedMaterial gloss, Texture2D glow) {
    final (x, z) = _lampPlaces[player];
    final clay = linear(const ui.Color(0xFF9A4722));
    final dark = linear(const ui.Color(0xFF5A2A14));
    _fixed(
      (Solid()
            ..turned(
              const [
                (0, -2.2), (0.6, -2.2), (0.55, -2.05), (0.18, -1.8), //
                (0.16, -0.7), (0.36, -0.5), (0, -0.48),
              ],
              dark,
              sides: 18,
            )
            ..turned(const [
              (0, -0.5), (0.3, -0.48), (0.54, -0.28), (0.62, -0.05), //
              (0.56, -0.05), (0.46, -0.2), (0, -0.24),
            ], clay))
          .build(),
      gloss,
      pose(x, 0, z),
    );
    final flame = _quiet(
      Node(
        mesh: Mesh(
          (Solid()..turned(
                const [
                  (0, 0), (0.1, 0.08), (0.13, 0.2), (0.08, 0.42), (0, 0.62), //
                ],
                vm.Vector4(1, 1, 1, 1),
                sides: 12,
              ))
              .build(),
          UnlitMaterial()..baseColorFactor = linear(const ui.Color(0xFFFFD98A)),
        ),
      ),
    )..visible = false;
    final halo = _quiet(
      Node(
        mesh: Sprite(
          texture: glow,
          width: 3.6,
          height: 3.6,
          blendMode: SpriteBlendMode.additive,
        ).mesh,
        localTransform: pose(x, 0.1, z),
      ),
    )..visible = false;
    scene.addAll([flame, halo]);
    _lamps.add(_Lamp(x, z, flame, halo));
  }

  static Float32List _floats(List<double> values) =>
      Float32List.fromList(values);

  // --- Following the game --------------------------------------------------

  /// Where a (row, column) spot of the board lies on the table, as (x, z).
  static vm.Vector2 _place((double, double) at) => vm.Vector2(
    (at.$2 + LudoBoardView.inset) * _square - _side / 2,
    _side / 2 - (at.$1 + LudoBoardView.inset) * _square,
  );

  /// Shows [session]. [active] is the player to move, or null after the end.
  void follow(RaceSession session, {required int? active}) {
    final tokens = session.shown;
    final movable = session.movable;
    // Tokens that share a square stand side by side.
    final groups = <(double, double), List<_Piece>>{};
    for (final piece in _pieces) {
      final off = session.game.seats[piece.player] == Seat.off;
      piece.node.visible = !off;
      if (off) continue;
      final at = LudoBoard.position(
        piece.player,
        piece.token,
        tokens[piece.player][piece.token],
      );
      groups.putIfAbsent(at, () => []).add(piece);
    }
    groups.forEach((at, group) {
      final n = group.length;
      final columns = n <= 1 ? 1 : (n <= 4 ? 2 : 3);
      final rows = (n / columns).ceil();
      final size = n == 1 ? 1.0 : (columns == 2 ? 0.72 : 0.56);
      final middle = _place(at);
      for (final (i, piece) in group.indexed) {
        piece.go(
          middle.x + (i % columns - (columns - 1) / 2) * 0.5 * _square,
          middle.y - (i ~/ columns - (rows - 1) / 2) * 0.5 * _square,
          size,
          tokens[piece.player][piece.token],
          still: still,
        );
        piece.live = piece.player == active && movable.contains(piece.token);
      }
    });
    for (var t = 0; t < _rings.length; t++) {
      _rings[t].visible = active != null && movable.contains(t);
    }

    final rolling =
        session.phase == RacePhase.rolling && session.note == RaceEvent.none;
    if (rolling && !_wasRolling) _throw = still ? 1 : 0;
    _wasRolling = rolling;
    _face = session.face;
    _ready.visible = session.phase == RacePhase.roll && session.personsTurn;

    if (active != _active) {
      _active = active ?? -1;
      for (final (p, lamp) in _lamps.indexed) {
        lamp.flame.visible = p == active;
        lamp.halo.visible = p == active;
      }
      _lampLight?.visible = active != null;
      _yard.visible = active != null;
      if (active != null) {
        final (r, c) = const [(3, 3), (3, 12), (12, 12), (12, 3)][active];
        final at = _place((r.toDouble(), c.toDouble()));
        _yard.localTransform = pose(at.x, _top + 0.01, at.y);
        final (x, z) = _lampPlaces[active];
        _lampLight?.localTransform = pose(x * 0.92, 1.3, z * 0.92);
      }
    }
  }

  /// Moves everything on by [seconds].
  void tick(double seconds) {
    final dt = seconds.clamp(0.0, 0.05);
    _time += dt;
    _Piece? walker;
    for (final piece in _pieces) {
      if (piece.tick(dt, still ? 0 : _time)) walker ??= piece;
      if (piece.live) {
        final pulse = still ? 1.0 : 1.08 + 0.12 * sin(_time * 6);
        _rings[piece.token].localTransform = pose(
          piece.x,
          _top + 0.05,
          piece.z,
          size: pulse * piece.size,
        );
      }
    }
    _throwDie(dt);
    if (_active >= 0) {
      final lamp = _lamps[_active];
      final sway = still ? 0.0 : sin(_time * 9) * 0.05 + sin(_time * 23) * 0.03;
      lamp.flame.localTransform = pose(
        lamp.x,
        -0.18,
        lamp.z,
        rz: sway,
        size: 1.15 + sway,
      );
    }
    final ease = still ? 1.0 : 1 - exp(-dt * 4);
    _focusX += ((walker?.x ?? 0) - _focusX) * ease;
    _focusZ += ((walker?.z ?? 0) - _focusZ) * ease;
    _arrive = still ? 1 : min(1, _arrive + dt / 1.4);
    _look();
  }

  void _throwDie(double dt) {
    _throw = min(1, _throw + dt / 0.6);
    final left = 1 - Curves.easeOutCubic.transform(_throw);
    final bounce = sin(_throw * pi * 2.5).abs() * (1 - _throw);
    // The number was decided before the throw. The tumbling only leads to it:
    // at the end every turn is zero and the right face is on top.
    _dieNode.localTransform = pose(
      -4.6 * left,
      _plate.y + 0.03 + _dieSize / 2 + bounce * 2.6 + left * 2.6,
      _plate.z + 0.8 * left,
      rx: left * 9,
      ry: 0.35 + left * 3,
      rz: -left * 8,
      size: _dieSize,
    ).multiplied(faceUp(_face));
  }

  // --- The camera and touch ------------------------------------------------

  /// Sets the shape of the space the table is shown in, as width / height.
  void frame(ui.Size size) =>
      _width = size.isEmpty ? _width : size.width / size.height;

  void _look() {
    // Far enough back that the lamps on both sides stay in view.
    final near = max(24.2 / _width, 36.0);
    final fly = 1 - Curves.easeOutCubic.transform(_arrive);
    final away = near + fly * 26;
    const tilt = 0.92;
    final turn = _orbit - fly * 0.7;
    final focusX = _focusX * 0.12;
    final focusZ = _focusZ * 0.08;
    camera = PerspectiveCamera(
      fovRadiansY: 33 * vm.degrees2Radians,
      position: vm.Vector3(
        sin(turn) * away * cos(tilt) + focusX,
        away * sin(tilt),
        -cos(turn) * away * cos(tilt) - 2.1 + focusZ,
      ),
      target: vm.Vector3(focusX, 0, -2.3 + focusZ),
      fovNear: 10,
      fovFar: 140,
    );
  }

  /// Turns the table a little, to look round the pieces.
  void turnBy(double amount) => _orbit = (_orbit + amount).clamp(-0.6, 0.6);

  /// Where a token is on screen, for touch and for screen readers.
  ui.Offset? tokenOnScreen(int player, int token, ui.Size size) {
    final piece = _pieces[player * LudoBoard.tokens + token];
    return camera.worldToScreen(
      vm.Vector3(piece.toX, _top + 0.5, piece.toZ),
      size,
    );
  }

  /// The plate as (middle, radius) on screen.
  (ui.Offset, double)? plateOnScreen(ui.Size size) {
    final middle = camera.worldToScreen(
      vm.Vector3(0, _plate.y, _plate.z),
      size,
    );
    final edge = camera.worldToScreen(
      vm.Vector3(_plate.radius, _plate.y, _plate.z),
      size,
    );
    if (middle == null || edge == null) return null;
    return (middle, (edge - middle).distance);
  }
}

class _Lamp {
  const _Lamp(this.x, this.z, this.flame, this.halo);

  final double x;
  final double z;
  final Node flame;
  final Node halo;
}

/// One pawn: it is lifted, carried on an arc and set down.
class _Piece {
  _Piece(this.player, this.token, this.node);

  final int player;
  final int token;
  final Node node;

  double x = 0;
  double z = 0;
  double size = 1;
  bool live = false;

  double _fromX = 0;
  double _fromZ = 0;
  double _fromSize = 1;
  double toX = 0;
  double toZ = 0;
  double _toSize = 1;
  int? _progress;

  double _t = 1;
  double _seconds = 0.16;
  double _arc = 0;
  bool _spins = false;
  double _landed = 1;

  void go(
    double nextX,
    double nextZ,
    double nextSize,
    int progress, {
    required bool still,
  }) {
    final before = _progress;
    _progress = progress;
    if (before == null || still) {
      x = _fromX = toX = nextX;
      z = _fromZ = toZ = nextZ;
      size = _fromSize = _toSize = nextSize;
      _t = _landed = 1;
      return;
    }
    if (before == progress && nextX == toX && nextZ == toZ) return;
    _fromX = x;
    _fromZ = z;
    _fromSize = size;
    toX = nextX;
    toZ = nextZ;
    _toSize = nextSize;
    _t = 0;
    _spins = progress < before;
    if (_spins) {
      // Sent home: a high flight with one turn in the air.
      _arc = 3.4;
      _seconds = 0.6;
    } else if (progress > before) {
      _arc = 0.55;
      _seconds = 0.14;
    } else {
      _arc = 0;
      _seconds = 0.16;
    }
  }

  /// Returns whether the pawn is on its way somewhere.
  bool tick(double dt, double time) {
    final moving = _t < 1;
    if (moving) {
      _t = min(1, _t + dt / _seconds);
      if (_t >= 1 && _arc > 0) _landed = 0;
    } else {
      _landed = min(1, _landed + dt / 0.16);
    }
    final along = _spins ? Curves.easeInOutCubic.transform(_t) : _t;
    x = _fromX + (toX - _fromX) * along;
    z = _fromZ + (toZ - _fromZ) * along;
    size = _fromSize + (_toSize - _fromSize) * along;
    final hop = live && time > 0 ? sin(time * 6).abs() * 0.22 : 0.0;
    final lift = (moving ? sin(pi * _t) * _arc : 0.0) + hop;
    final squash = 0.22 * (1 - _landed);
    final turn = _spins && _t < 1 ? _t * 2 * pi : 0.0;
    // Turned about its middle, then squeezed towards its foot.
    node.localTransform =
        pose(x, LudoStage._top + lift + 0.5 * size, z, rx: turn)
            .multiplied(
              vm.Matrix4.diagonal3Values(
                size * (1 + squash * 0.5),
                size * (1 - squash),
                size * (1 + squash * 0.5),
              ),
            )
            .multiplied(vm.Matrix4.translationValues(0, -0.5, 0));
    return moving && _arc > 0;
  }
}
