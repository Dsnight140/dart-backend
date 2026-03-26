import 'dart:convert';
import 'dart:io';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:postgres/postgres.dart';

void main() async {
  // 1. Подключение к PostgreSQL в Docker
  final endpoint = Endpoint(
    host: 'localhost',
    database: 'postgres',
    username: 'postgres',
    password: 'mysecretpassword',
  );

  final conn = await Connection.open(
    endpoint,
    settings: ConnectionSettings(sslMode: SslMode.disable),
  );

  print('База данных подключена успешно!');

  // 2. МИГРАЦИЯ: Автоматическое создание таблицы
  await conn.execute('''
    CREATE TABLE IF NOT EXISTS tasks (
      id SERIAL PRIMARY KEY,
      title TEXT NOT NULL,
      description TEXT,
      is_completed BOOLEAN DEFAULT FALSE
    )
  ''');

  final router = Router();

  // GET /tasks — Получить все задачи из БД
  router.get('/tasks', (Request request) async {
    final result = await conn.execute(
      'SELECT id, title, is_completed FROM tasks ORDER BY id',
    );
    final mappedTasks = result
        .map((row) => {'id': row[0], 'title': row[1], 'isCompleted': row[2]})
        .toList();

    return Response.ok(
      jsonEncode(mappedTasks),
      headers: {'Content-Type': 'application/json'},
    );
  });

  // POST /tasks — Добавить задачу в БД
  router.post('/tasks', (Request request) async {
    final payload = await request.readAsString();
    final data = jsonDecode(payload);

    await conn.execute(
      Sql.named(
        'INSERT INTO tasks (title, description) VALUES (@title, @desc)',
      ),
      parameters: {'title': data['title'], 'desc': data['description'] ?? ''},
    );

    return Response.ok(
      jsonEncode({
        'status': 'success',
        'message': 'Задача сохранена в Postgres',
      }),
      headers: {'Content-Type': 'application/json'},
    );
  });

  // DELETE /tasks/<id> — Удалить из БД
  router.delete('/tasks/<id>', (Request request, String id) async {
    await conn.execute(
      Sql.named('DELETE FROM tasks WHERE id = @id'),
      parameters: {'id': int.parse(id)},
    );
    return Response.ok('Удалено из БД');
  });

  // Запуск сервера (используем .call для чистоты логов)
  final server = await serve(router.call, InternetAddress.anyIPv4, 8080);
  print('Сервер запущен: http://localhost:8080');
}
