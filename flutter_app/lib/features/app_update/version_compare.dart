/// Compare dotted version labels like `1.0.5` / `1.0.5+9` (build suffix ignored).
///
/// Returns negative if [a] < [b], zero if equal, positive if [a] > [b].
int compareSemver(String a, String b) {
  final left = _parts(a);
  final right = _parts(b);
  final n = left.length > right.length ? left.length : right.length;
  for (var i = 0; i < n; i++) {
    final l = i < left.length ? left[i] : 0;
    final r = i < right.length ? right[i] : 0;
    if (l != r) return l.compareTo(r);
  }
  return 0;
}

bool isVersionBelow(String current, String minimum) {
  final min = minimum.trim();
  if (min.isEmpty) return false;
  return compareSemver(current, min) < 0;
}

List<int> _parts(String raw) {
  final core = raw.trim().split('+').first.split('-').first;
  if (core.isEmpty) return const [0];
  return core.split('.').map((p) => int.tryParse(p) ?? 0).toList();
}
