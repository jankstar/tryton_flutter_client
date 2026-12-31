/// An INI file compatible with Python's `configparser.ConfigParser()`
/// (the format of the Python client's `profiles.cfg` and `tryton.conf`):
/// `=` or `:` as delimiter, `#`/`;` comment lines, continuation lines,
/// case-insensitive option names, `[DEFAULT]` and `%%` / `%(name)s`.
///
/// Edits change only the lines of the option or section concerned, so
/// comments, unknown sections and unknown options stay as they are.
class IniFile {
  static const defaultSection = 'DEFAULT';

  final List<String> _lines;
  final Map<String, _Section> _sections = {};
  final Map<String, _Option> _defaults = {};

  /// Parses [text]; throws a [FormatException] where Python raises a
  /// `configparser.Error` (duplicate section or option, option without a
  /// section, line without a delimiter). The message never contains the
  /// content of the file.
  IniFile.parse(String text) : _lines = _split(text) {
    _index();
  }

  IniFile.empty() : _lines = [];

  static List<String> _split(String text) {
    if (text.startsWith('\uFEFF')) text = text.substring(1);
    final lines = text.replaceAll(RegExp(r'\r*\n'), '\n').split('\n');
    if (lines.last.isEmpty) lines.removeLast();
    return lines;
  }

  static final _header = RegExp(r'^\[(.+)\]');
  static final _option = RegExp(r'^(.*?)\s*[=:]\s*(.*)$');

  /// Python `RawConfigParser._read`.
  void _index() {
    _sections.clear();
    _defaults.clear();
    Map<String, _Option>? current;
    _Section? section;
    _Option? option;
    var indent = 0;
    for (var i = 0; i < _lines.length; i++) {
      final value = _lines[i].trim();
      if (value.isEmpty || value.startsWith('#') || value.startsWith(';')) {
        // an empty line belongs to the value, a comment does not
        if (value.isEmpty) option?.values.add('');
        continue;
      }
      final column = _lines[i].length - _lines[i].trimLeft().length;
      if (option != null && column > indent) {
        option.values.add(value);
        option.end = i + 1;
        section?.end = i + 1;
        continue;
      }
      indent = column;
      final header = _header.firstMatch(value);
      if (header != null) {
        final name = header.group(1)!;
        option = null;
        if (name == defaultSection) {
          section = null;
          current = _defaults;
        } else {
          if (_sections.containsKey(name)) {
            throw FormatException('duplicate section in line ${i + 1}');
          }
          section = _sections[name] = _Section(i);
          current = section.options;
        }
        continue;
      }
      if (current == null) {
        throw FormatException('no section header before line ${i + 1}');
      }
      final match = _option.firstMatch(value);
      final key = match?.group(1)!.trim().toLowerCase() ?? '';
      if (match == null || key.isEmpty) {
        throw FormatException('no option in line ${i + 1}');
      }
      if (current.containsKey(key)) {
        throw FormatException('duplicate option in line ${i + 1}');
      }
      option = current[key] = _Option(i, match.group(2)!.trim());
      section?.end = i + 1;
    }
  }

  /// Names of the sections in the order of the file (without `DEFAULT`).
  List<String> get sections => [..._sections.keys];

  bool hasSection(String section) => _sections.containsKey(section);

  /// The own options of [section] (without those of `DEFAULT`).
  List<String> options(String section) =>
      [...?_sections[section]?.options.keys];

  /// The value of [option] in [section], else of `DEFAULT`; null when
  /// neither has it (or the section does not exist).
  String? get(String section, String option) {
    final found = _sections[section];
    if (found == null) return null;
    final raw = _raw(found, option.toLowerCase());
    return raw == null ? null : _interpolate(found, raw, 0);
  }

  String? _raw(_Section section, String key) =>
      (section.options[key] ?? _defaults[key])?.value;

  static final _reference = RegExp(r'%(?:%|\(([^)]+)\)s)');

  /// `%%` → `%`, `%(name)s` → the value of that option. Where Python
  /// raises an interpolation error the text stays as it is.
  String _interpolate(_Section section, String raw, int depth) {
    if (depth > 10 || !raw.contains('%')) return raw;
    return raw.replaceAllMapped(_reference, (m) {
      final name = m.group(1);
      if (name == null) return '%';
      final value = _raw(section, name.toLowerCase());
      return value == null
          ? m.group(0)!
          : _interpolate(section, value, depth + 1);
    });
  }

  /// Sets [option] of [section] (added when missing).
  void set(String section, String option, String value) {
    final key = option.toLowerCase();
    if (_sections[section] == null) addSection(section);
    final found = _sections[section]!;
    final old = found.options[key];
    if (old != null && get(section, key) == value) return;
    final text = value.replaceAll(RegExp(r'[\r\n]+'), ' ').trim();
    final line = '$key = ${text.replaceAll('%', '%%')}';
    if (old != null) {
      _lines.replaceRange(old.start, old.end, [line]);
    } else {
      _lines.insert(found.end, line);
    }
    _index();
  }

  void addSection(String section) {
    if (section == defaultSection ||
        section.isEmpty ||
        section.contains(RegExp(r'[\r\n]'))) {
      throw ArgumentError('invalid section name');
    }
    if (hasSection(section)) return;
    if (_lines.isNotEmpty && _lines.last.trim().isNotEmpty) _lines.add('');
    _lines.add('[$section]');
    _index();
  }

  void removeOption(String section, String option) {
    final old = _sections[section]?.options[option.toLowerCase()];
    if (old == null) return;
    _lines.removeRange(old.start, old.end);
    _index();
  }

  /// Removes [section] with everything up to the next header.
  void removeSection(String section) {
    final found = _sections[section];
    if (found == null) return;
    var end = found.end;
    while (end < _lines.length &&
        !_header.hasMatch(_lines[end].trim())) {
      end++;
    }
    _lines.removeRange(found.start, end);
    _index();
  }

  /// Renames [from] to [to] at its place, with all its options.
  void renameSection(String from, String to) {
    final found = _sections[from];
    if (found == null || from == to) return;
    if (hasSection(to) || to == defaultSection || to.isEmpty) {
      throw ArgumentError('invalid section name');
    }
    _lines[found.start] = '[$to]';
    _index();
  }

  @override
  String toString() => _lines.isEmpty ? '' : '${_lines.join('\n')}\n';
}

class _Section {
  /// Line of the header, and the line after the last option.
  final int start;
  int end;
  final Map<String, _Option> options = {};
  _Section(this.start) : end = start + 1;
}

class _Option {
  final int start;
  int end;
  final List<String> values;
  _Option(this.start, String value)
      : end = start + 1,
        values = [value];

  String get value => values.join('\n').trimRight();
}
