import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:flutter_scene/scene.dart' show MeshGeometry;
import 'package:vector_math/vector_math.dart' as vm;

/// An app colour as the linear numbers a 3D material works with.
vm.Vector4 linear(Color color, [double alpha = 1]) {
  double open(double v) =>
      v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4).toDouble();
  return vm.Vector4(open(color.r), open(color.g), open(color.b), alpha);
}

/// A place to stand, a turn and a size, as one matrix. Turns run y, x, z.
vm.Matrix4 pose(
  double x,
  double y,
  double z, {
  double rx = 0,
  double ry = 0,
  double rz = 0,
  double size = 1,
}) {
  final at = vm.Matrix4.translationValues(x, y, z)
    ..rotateY(ry)
    ..rotateX(rx)
    ..rotateZ(rz);
  return at.multiplied(vm.Matrix4.diagonal3Values(size, size, size));
}

/// Builds one mesh out of many simple parts. Each part has its own colour, so
/// a whole playing piece is drawn in a single step by the graphics chip.
class Solid {
  final List<double> _places = [];
  final List<double> _normals = [];
  final List<double> _colors = [];
  final List<double> _uvs = [];
  final List<int> _corners = [];

  int _add(
    vm.Vector3 place,
    vm.Vector3 normal,
    vm.Vector4 color,
    vm.Matrix4? at, [
    double u = 0,
    double v = 0,
  ]) {
    final p = at == null ? place : at.transformed3(place);
    final n = (at == null ? normal : at.rotated3(normal)).normalized();
    _places.addAll([p.x, p.y, p.z]);
    _normals.addAll([n.x, n.y, n.z]);
    _colors.addAll([color.r, color.g, color.b, color.a]);
    _uvs.addAll([u, v]);
    return _places.length ~/ 3 - 1;
  }

  vm.Vector3 _vector(List<double> from, int i) =>
      vm.Vector3(from[i * 3], from[i * 3 + 1], from[i * 3 + 2]);

  /// One triangle, always turned so that its front looks the way its corners'
  /// normals do. A triangle turned the other way would be invisible.
  void _triangle(int a, int b, int c) {
    final from = _vector(_places, a);
    final face = (_vector(_places, b) - from).cross(_vector(_places, c) - from);
    if (face.length2 < 1e-14) return;
    final out =
        _vector(_normals, a) + _vector(_normals, b) + _vector(_normals, c);
    _corners.addAll(face.dot(out) >= 0 ? [a, b, c] : [a, c, b]);
  }

  void _grid(int first, int rows, int columns) {
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < columns; c++) {
        final i = first + r * (columns + 1) + c;
        _triangle(i, i + 1, i + columns + 1);
        _triangle(i + 1, i + columns + 2, i + columns + 1);
      }
    }
  }

  /// A turned shape, like a pawn made on a lathe. [outline] gives (radius,
  /// height) pairs from the bottom, round the outside, to the top.
  void turned(
    List<(double, double)> outline,
    vm.Vector4 color, {
    int sides = 24,
    vm.Matrix4? at,
  }) {
    final slopes = [
      for (var i = 0; i + 1 < outline.length; i++)
        vm.Vector2(
          outline[i + 1].$2 - outline[i].$2,
          outline[i].$1 - outline[i + 1].$1,
        ).normalized(),
    ];
    final first = _places.length ~/ 3;
    var along = 0.0;
    for (final (i, (radius, height)) in outline.indexed) {
      final before = slopes[max(0, i - 1)];
      final after = slopes[min(i, slopes.length - 1)];
      final slope = (before + after).normalized();
      if (i > 0) {
        final (r, h) = outline[i - 1];
        along += sqrt(pow(radius - r, 2) + pow(height - h, 2));
      }
      for (var s = 0; s <= sides; s++) {
        final turn = s / sides * 2 * pi;
        _add(
          vm.Vector3(cos(turn) * radius, height, sin(turn) * radius),
          vm.Vector3(cos(turn) * slope.x, slope.y, sin(turn) * slope.x),
          color,
          at,
          s / sides * 6,
          along / 4,
        );
      }
    }
    _grid(first, outline.length - 1, sides);
  }

  void ball(
    double radius,
    vm.Vector4 color, {
    int sides = 20,
    vm.Matrix4? at,
  }) => turned(
    [
      for (var i = 0; i <= sides ~/ 2; i++)
        (
          radius * sin(i / (sides ~/ 2) * pi),
          -radius * cos(i / (sides ~/ 2) * pi),
        ),
    ],
    color,
    sides: sides,
    at: at,
  );

  /// A flat-lying ring with a round rim.
  void ring(
    double radius,
    double rim,
    vm.Vector4 color, {
    int sides = 48,
    vm.Matrix4? at,
  }) {
    const around = 8;
    final first = _places.length ~/ 3;
    for (var i = 0; i <= sides; i++) {
      final a = i / sides * 2 * pi;
      for (var j = 0; j <= around; j++) {
        final b = j / around * 2 * pi;
        _add(
          vm.Vector3(
            cos(a) * (radius + rim * cos(b)),
            rim * sin(b),
            sin(a) * (radius + rim * cos(b)),
          ),
          vm.Vector3(cos(a) * cos(b), sin(b), sin(a) * cos(b)),
          color,
          at,
        );
      }
    }
    _grid(first, sides, around);
  }

  /// A flat plate with straight sides, [height] thick, standing on y = 0.
  /// [outline] gives its (x, z) corners in order.
  void slab(
    List<(double, double)> outline,
    double height,
    vm.Vector4 color, {
    vm.Matrix4? at,
  }) {
    final up = vm.Vector3(0, 1, 0);
    final middle = _add(vm.Vector3(0, height, 0), up, color, at);
    final top = [
      for (final (x, z) in outline)
        _add(vm.Vector3(x, height, z), up, color, at),
    ];
    for (var i = 0; i < outline.length; i++) {
      final j = (i + 1) % outline.length;
      _triangle(middle, top[i], top[j]);
      final (x, z) = outline[i];
      final (x2, z2) = outline[j];
      final out = vm.Vector3((x + x2) / 2, 0, (z + z2) / 2).normalized();
      final a = _add(vm.Vector3(x, 0, z), out, color, at);
      final b = _add(vm.Vector3(x2, 0, z2), out, color, at);
      final c = _add(vm.Vector3(x, height, z), out, color, at);
      final d = _add(vm.Vector3(x2, height, z2), out, color, at);
      _triangle(a, b, c);
      _triangle(b, d, c);
    }
  }

  /// One flat triangle, seen from the side that [out] points to.
  void facet(
    vm.Vector3 a,
    vm.Vector3 b,
    vm.Vector3 c,
    vm.Vector4 color, {
    required vm.Vector3 out,
  }) {
    var normal = (b - a).cross(c - a).normalized();
    if (normal.dot(out) < 0) normal = -normal;
    _triangle(
      _add(a, normal, color, null),
      _add(b, normal, color, null),
      _add(c, normal, color, null),
    );
  }

  /// A cube one unit wide with rounded edges and corners.
  void roundedCube(double radius, vm.Vector4 color, {int steps = 8}) {
    final inner = 0.5 - radius;
    for (final (out, right) in _faces) {
      final up = out.cross(right);
      final first = _places.length ~/ 3;
      for (var r = 0; r <= steps; r++) {
        for (var c = 0; c <= steps; c++) {
          final p =
              out * 0.5 + right * (c / steps - 0.5) + up * (r / steps - 0.5);
          final core = vm.Vector3(
            p.x.clamp(-inner, inner),
            p.y.clamp(-inner, inner),
            p.z.clamp(-inner, inner),
          );
          final normal = (p - core).normalized();
          _add(core + normal * radius, normal, color, null);
        }
      }
      _grid(first, steps, steps);
    }
  }

  /// A round spot that lies just above a face of the unit cube.
  void spot(int face, double x, double y, double radius, vm.Vector4 color) {
    final (out, right) = _faces[face];
    final up = out.cross(right);
    final middle = out * 0.508 + right * x + up * y;
    final centre = _add(middle, out, color, null);
    const sides = 16;
    final rim = [
      for (var i = 0; i < sides; i++)
        _add(
          middle +
              right * (cos(i / sides * 2 * pi) * radius) +
              up * (sin(i / sides * 2 * pi) * radius),
          out,
          color,
          null,
        ),
    ];
    for (var i = 0; i < sides; i++) {
      _triangle(centre, rim[i], rim[(i + 1) % sides]);
    }
  }

  /// Outward and rightward directions of each face: up, down, far, near,
  /// right, left.
  static final _faces = <(vm.Vector3, vm.Vector3)>[
    (vm.Vector3(0, 1, 0), vm.Vector3(1, 0, 0)),
    (vm.Vector3(0, -1, 0), vm.Vector3(1, 0, 0)),
    (vm.Vector3(0, 0, 1), vm.Vector3(1, 0, 0)),
    (vm.Vector3(0, 0, -1), vm.Vector3(1, 0, 0)),
    (vm.Vector3(1, 0, 0), vm.Vector3(0, 0, 1)),
    (vm.Vector3(-1, 0, 0), vm.Vector3(0, 0, 1)),
  ];

  MeshGeometry build() => MeshGeometry.fromArrays(
    positions: Float32List.fromList(_places),
    normals: Float32List.fromList(_normals),
    texCoords: Float32List.fromList(_uvs),
    colors: Float32List.fromList(_colors),
    indices: _corners,
    retainCpuData: false,
  );
}

/// A brass-ringed pawn with the player's shape on its head, so the colours
/// never have to be told apart.
MeshGeometry pawn(int player, vm.Vector4 color) {
  final brass = linear(const Color(0xFFF2C75C));
  final solid = Solid()
    ..turned(const [
      (0, 0), (0.34, 0), (0.36, 0.05), (0.35, 0.11), (0.27, 0.17), //
      (0.2, 0.3), (0.14, 0.52), (0.12, 0.66), (0.18, 0.7), (0.19, 0.74),
      (0.12, 0.78), (0, 0.78),
    ], color)
    ..ball(0.25, color, at: pose(0, 0.94, 0))
    ..ring(0.335, 0.028, brass, sides: 24, at: pose(0, 0.1, 0))
    ..ring(0.165, 0.022, brass, sides: 20, at: pose(0, 0.72, 0));
  // Tilted a little towards the player.
  const tilt = -0.45;
  final outline = switch (player) {
    0 => [
      for (var i = 0; i < 20; i++)
        (cos(i / 10 * pi) * 0.128, sin(i / 10 * pi) * 0.128),
    ],
    1 => const [(0.0, 0.15), (0.142, -0.108), (-0.142, -0.108)],
    2 => const [(0.0, 0.165), (0.142, 0.0), (0.0, -0.165), (-0.142, 0.0)],
    _ => const [
      (-0.115, 0.115), (0.115, 0.115), (0.115, -0.115), (-0.115, -0.115), //
    ],
  };
  solid.slab(
    outline,
    0.07,
    linear(const Color(0xFFFFF6E0)),
    at: pose(0, 0.94 + cos(tilt) * 0.2, sin(tilt) * 0.2, rx: tilt),
  );
  return solid.build();
}

/// An ivory die. Opposite faces add up to seven.
MeshGeometry die() {
  final solid = Solid()..roundedCube(0.17, linear(const Color(0xFFFFFBEF)));
  final dark = linear(const Color(0xFF1A0A05));
  final red = linear(const Color(0xFFC8230F));
  const d = 0.23;
  const spots = <int, List<(double, double)>>{
    1: [(0, 0)],
    2: [(-d, -d), (d, d)],
    3: [(-d, -d), (0, 0), (d, d)],
    4: [(-d, -d), (d, d), (-d, d), (d, -d)],
    5: [(-d, -d), (d, d), (-d, d), (d, -d), (0, 0)],
    6: [(-d, -d), (d, d), (-d, d), (d, -d), (-d, 0), (d, 0)],
  };
  // The number on each face, in the order up, down, far, near, right, left.
  for (final (face, number) in const [1, 6, 2, 5, 3, 4].indexed) {
    for (final (x, y) in spots[number]!) {
      solid.spot(
        face,
        x,
        y,
        number == 1 ? 0.13 : 0.085,
        number == 1 ? red : dark,
      );
    }
  }
  return solid.build();
}

/// The turn that brings a number to the top of the die.
vm.Matrix4 faceUp(int number) => switch (number) {
  6 => vm.Matrix4.rotationX(pi),
  2 => vm.Matrix4.rotationX(-pi / 2),
  5 => vm.Matrix4.rotationX(pi / 2),
  3 => vm.Matrix4.rotationZ(pi / 2),
  4 => vm.Matrix4.rotationZ(-pi / 2),
  _ => vm.Matrix4.identity(),
};
