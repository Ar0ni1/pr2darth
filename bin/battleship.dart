import 'dart:io';
import 'dart:math';

void main() {
  stdout.writeln('=== Морской бой (Dart, консоль) ===');
  while (true) {
    final game = Game();
    game.start();
    if (!askYesNo('\nСыграть ещё раз? (y/n): ')) {
      stdout.writeln('До встречи!');
      break;
    }
  }
}

bool askYesNo(String prompt) {
  while (true) {
    stdout.write(prompt);
    final a = (stdin.readLineSync() ?? '').trim().toLowerCase();
    if (a == 'y' || a == 'yes' || a == 'д' || a == 'да') return true;
    if (a == 'n' || a == 'no' || a == 'н' || a == 'нет') return false;
    stdout.writeln('Введите y/n.');
  }
}

int? parseRow(String s) {
  final n = int.tryParse(s);
  if (n == null || n < 1 || n > 10) return null;
  return n - 1;
}

int? parseCol(String s) {
  if (s.isEmpty) return null;
  final c = s.toUpperCase().codeUnitAt(0);
  if (c < 65 || c > 74) return null;
  return c - 65;
}

String cellLabel(int r, int c) => '${String.fromCharCode(65 + c)}${r + 1}';

class Board {
  static const size = 10;
  final List<int> cells = List.filled(size * size, 0);
  final List<Ship> ships = [];
  int shots = 0;
  int hits = 0;
  int sunk = 0;

  int idx(int r, int c) => r * size + c;
  bool inBounds(int r, int c) => r >= 0 && r < size && c >= 0 && c < size;

  bool canPlace(int r, int c, int len, bool horizontal) {
    for (int i = 0; i < len; i++) {
      final rr = r + (horizontal ? 0 : i);
      final cc = c + (horizontal ? i : 0);
      if (!inBounds(rr, cc)) return false;
      if (cells[idx(rr, cc)] != 0) return false;
      for (int dr = -1; dr <= 1; dr++) {
        for (int dc = -1; dc <= 1; dc++) {
          final r2 = rr + dr, c2 = cc + dc;
          if (inBounds(r2, c2) && cells[idx(r2, c2)] == 1) return false;
        }
      }
    }
    return true;
  }

  bool placeShip(int r, int c, int len, bool horizontal) {
    if (!canPlace(r, c, len, horizontal)) return false;
    final coords = <Point<int>>[];
    for (int i = 0; i < len; i++) {
      final rr = r + (horizontal ? 0 : i);
      final cc = c + (horizontal ? i : 0);
      cells[idx(rr, cc)] = 1;
      coords.add(Point(rr, cc));
    }
    ships.add(Ship(coords));
    return true;
  }

  String shoot(int r, int c) {
    final i = idx(r, c);
    if (cells[i] == 2 || cells[i] == 3 || cells[i] == 4) return 'repeat';
    shots++;
    if (cells[i] == 0) {
      cells[i] = 2;
      return 'miss';
    }
    cells[i] = 3;
    hits++;
    for (final s in ships) {
      if (s.hit(r, c)) {
        if (s.isSunk) {
          sunk++;
          for (final p in s.parts) {
            cells[idx(p.x, p.y)] = 4;
          }
          return 'sunk';
        }
        return 'hit';
      }
    }
    return 'hit';
  }

  bool get allSunk => ships.every((s) => s.isSunk);
}

class Ship {
  final List<Point<int>> parts;
  final Set<Point<int>> hits = {};
  Ship(this.parts);
  bool hit(int r, int c) {
    for (final p in parts) {
      if (p.x == r && p.y == c) {
        hits.add(p);
        return true;
      }
    }
    return false;
  }

  bool get isSunk => hits.length == parts.length;
}

class Game {
  final _rnd = Random();
  final Board player = Board();
  final Board enemy = Board();
  final List<Point<int>> _botPool = [
    for (int r = 0; r < Board.size; r++)
      for (int c = 0; c < Board.size; c++) Point(r, c),
  ];

  void start() {
    stdout.writeln(
      '\nПравила: поле 10x10, без касаний кораблей. Координата, например, A1 или J10.',
    );
    _setupBoards();
    bool playerTurn = _rnd.nextBool();
    stdout.writeln('\nПервым ходит: ${playerTurn ? "Игрок" : "Бот"}.\n');
    while (true) {
      _printBoards(fogEnemy: true);
      if (playerTurn) {
        _playerShoot();
        if (enemy.allSunk) {
          _printBoards(fogEnemy: false);
          _showResult(playerWon: true);
          return;
        }
      } else {
        _botShoot();
        if (player.allSunk) {
          _printBoards(fogEnemy: false);
          _showResult(playerWon: false);
          return;
        }
      }
      playerTurn = !playerTurn;
    }
  }

  void _setupBoards() {
    stdout.writeln('\n=== Расстановка кораблей игрока ===');
    if (askYesNo('Авторасстановка? (y/n): ')) {
      _autoPlace(player);
    } else {
      _manualPlace(player);
    }
    stdout.writeln('\n=== Расстановка кораблей бота ===');
    _autoPlace(enemy);
  }

  static const shipSet = [4, 3, 3, 2, 2, 2, 1, 1, 1, 1];

  void _autoPlace(Board b) {
    for (final len in shipSet) {
      bool placed = false;
      for (int tries = 0; tries < 10000 && !placed; tries++) {
        final horizontal = _rnd.nextBool();
        final r = _rnd.nextInt(Board.size);
        final c = _rnd.nextInt(Board.size);
        placed = b.placeShip(r, c, len, horizontal);
      }
      if (!placed) {
        for (var i = 0; i < b.cells.length; i++) b.cells[i] = 0;
        b.ships.clear();
        _autoPlace(b);
        return;
      }
    }
  }

  void _manualPlace(Board b) {
    for (final len in shipSet) {
      _printBoards(fogEnemy: true, showOnlyPlayer: true);
      stdout.writeln('\nПоставьте корабль длиной $len:');
      while (true) {
        stdout.write('Координата носа (напр. A1): ');
        final raw = (stdin.readLineSync() ?? '').trim();
        if (raw.isEmpty) {
          stdout.writeln('Пустой ввод, попробуйте ещё раз.');
          continue;
        }
        final colPart = raw[0];
        final rowPart = raw.substring(1);
        final r = parseRow(rowPart);
        final c = parseCol(colPart);
        if (r == null || c == null) {
          stdout.writeln('Неверный формат. Пример: A1, B7, J10.');
          continue;
        }
        stdout.write('Ориентация (H — горизонтально, V — вертикально): ');
        final o = (stdin.readLineSync() ?? '').trim().toUpperCase();
        final horizontal = (o == 'H' || o == 'Г' || o == 'HORIZONTAL');
        if (o != 'H' && o != 'V' && o != 'Г' && o != 'В') {
          stdout.writeln('Введите H или V.');
          continue;
        }
        if (b.placeShip(r, c, len, horizontal)) {
          break;
        } else {
          stdout.writeln('Нельзя поставить здесь.');
        }
      }
    }
  }

  void _playerShoot() {
    stdout.writeln('\n=== Ход игрока ===');
    while (true) {
      stdout.write('Введите цель (напр. B7): ');
      final raw = (stdin.readLineSync() ?? '').trim();
      if (raw.isEmpty) {
        stdout.writeln('Пустой ввод.');
        continue;
      }
      final colPart = raw[0];
      final rowPart = raw.substring(1);
      final r = parseRow(rowPart);
      final c = parseCol(colPart);
      if (r == null || c == null) {
        stdout.writeln('Неверный формат. Пример: A1, C5, J10.');
        continue;
      }
      final res = enemy.shoot(r, c);
      if (res == 'repeat') {
        stdout.writeln('Вы уже стреляли в ${cellLabel(r, c)}.');
        continue;
      }
      if (res == 'miss') stdout.writeln('Мимо по ${cellLabel(r, c)}.');
      if (res == 'hit') stdout.writeln('Попадание в ${cellLabel(r, c)}!');
      if (res == 'sunk') stdout.writeln('Корабль противника потоплен!');
      break;
    }
  }

  void _botShoot() {
    stdout.writeln('\n=== Ход бота ===');
    while (true) {
      if (_botPool.isEmpty) return;
      final i = _rnd.nextInt(_botPool.length);
      final p = _botPool.removeAt(i);
      final state = player.cells[player.idx(p.x, p.y)];
      if (state == 2 || state == 3 || state == 4) continue;
      final res = player.shoot(p.x, p.y);
      if (res == 'miss') stdout.writeln('Бот: мимо по ${cellLabel(p.x, p.y)}.');
      if (res == 'hit')
        stdout.writeln('Бот: попадание в ${cellLabel(p.x, p.y)}!');
      if (res == 'sunk') stdout.writeln('Бот: потопил ваш корабль!');
      break;
    }
  }

  void _printBoards({required bool fogEnemy, bool showOnlyPlayer = false}) {
    String rowLine(Board b, int r, {required bool fog}) {
      final buf = StringBuffer();
      for (int c = 0; c < Board.size; c++) {
        final v = b.cells[b.idx(r, c)];
        String ch;
        if (fog) {
          if (v == 2)
            ch = '•';
          else if (v == 3 || v == 4)
            ch = 'X';
          else
            ch = '·';
        } else {
          if (v == 0)
            ch = '·';
          else if (v == 1)
            ch = 'O';
          else if (v == 2)
            ch = '•';
          else
            ch = 'X';
        }
        buf.write('$ch ');
      }
      return buf.toString();
    }

    final headerUnit =
        '   ' +
        List.generate(
          Board.size,
          (i) => '${String.fromCharCode(65 + i)} ',
        ).join();
    final sep = showOnlyPlayer ? '' : '      ';
    stdout.writeln('\n$headerUnit${showOnlyPlayer ? '' : '$sep$headerUnit'}');

    for (int r = 0; r < Board.size; r++) {
      final l = (r + 1).toString().padLeft(2, ' ');
      final left = rowLine(player, r, fog: false);
      if (showOnlyPlayer) {
        stdout.writeln('$l $left');
      } else {
        final right = rowLine(enemy, r, fog: fogEnemy);
        stdout.writeln('$l $left$sep$l $right');
      }
    }

    stdout.writeln(
      '\nВаши: выстрелов ${player.shots}, попаданий ${player.hits}, потоплено ${player.sunk}/${player.ships.length}',
    );
    if (!showOnlyPlayer) {
      stdout.writeln(
        'Бот: выстрелов ${enemy.shots}, попаданий ${enemy.hits}, потоплено ${enemy.sunk}/${enemy.ships.length}',
      );
    }
  }

  void _showResult({required bool playerWon}) {
    stdout.writeln('\n=== ИТОГИ ИГРЫ ===');
    stdout.writeln(playerWon ? 'Вы победили!' : 'Победил бот.');
    final report = _buildStatsText(playerWon: playerWon);
    stdout.writeln(report);
    final path = _saveStatsToFile(report);
    stdout.writeln('Статистика сохранена: $path');
    stdout.writeln('\nПоле противника без тумана войны:');
    _printBoards(fogEnemy: false);
  }

  String _buildStatsText({required bool playerWon}) {
    int totalShips = enemy.ships.length;
    int playerLost = player.sunk;
    int enemyLost = enemy.sunk;
    int playerMiss = player.shots - player.hits;
    int enemyMiss = enemy.shots - enemy.hits;
    String fmtPct(int hits, int shots) {
      if (shots == 0) return '0%';
      final p = (hits * 100.0 / shots);
      return '${p.toStringAsFixed(1)}%';
    }

    final buf = StringBuffer()
      ..writeln('--- СВОДКА ---')
      ..writeln('Победитель: ${playerWon ? "Игрок" : "Бот"}')
      ..writeln('')
      ..writeln('Игрок:')
      ..writeln('  Выстрелов: ${player.shots}')
      ..writeln('  Попаданий: ${player.hits}')
      ..writeln('  Промахов : $playerMiss')
      ..writeln('  Точность : ${fmtPct(player.hits, player.shots)}')
      ..writeln('  Потеряно кораблей: $playerLost')
      ..writeln('  Осталось кораблей: ${totalShips - playerLost}/$totalShips')
      ..writeln('')
      ..writeln('Бот:')
      ..writeln('  Выстрелов: ${enemy.shots}')
      ..writeln('  Попаданий: ${enemy.hits}')
      ..writeln('  Промахов : $enemyMiss')
      ..writeln('  Точность : ${fmtPct(enemy.hits, enemy.shots)}')
      ..writeln('  Потеряно кораблей: $enemyLost')
      ..writeln('  Осталось кораблей: ${totalShips - enemyLost}/$totalShips');
    if (playerWon) {
      buf.writeln(
        '\nИгрок разрушил все корабли противника и потерял $playerLost кораблей.',
      );
    } else {
      buf.writeln(
        '\nБот разрушил все корабли игрока и потерял $enemyLost кораблей.',
      );
    }
    return buf.toString();
  }

  String _saveStatsToFile(String report) {
    final now = DateTime.now();
    final dir = Directory('stats');
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    final stamp =
        '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}-'
        '${now.minute.toString().padLeft(2, '0')}-'
        '${now.second.toString().padLeft(2, '0')}';
    final file = File(
      '${dir.path}${Platform.pathSeparator}battleship_$stamp.txt',
    );
    file.writeAsStringSync(report);
    return file.absolute.path;
  }
}
