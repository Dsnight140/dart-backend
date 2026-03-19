import 'dart:convert';
import 'dart:io';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart';
import 'package:shelf_router/shelf_router.dart';

// Имитация базы данных в оперативной памяти
List<Map<String, dynamic>> tasks = [];

void main() async {
  final router = Router();

  // 1. GET /tasks — Получить все задачи
  router.get('/tasks', (Request request) {
    return Response.ok(
      jsonEncode(tasks),
      headers: {'Content-Type': 'application/json'},
    );
  });

  // 2. GET /tasks/<id> — Получить задачу по ID
  router.get('/tasks/<id>', (Request request, String id) {
    final task = tasks.firstWhere(
      (t) => t['id'] == id,
      orElse: () => {},
    );
    if (task.isEmpty) return Response.notFound('Task not found');
    return Response.ok(jsonEncode(task), headers: {'Content-Type': 'application/json'});
  });

  // 3. POST /tasks — Создать задачу
  router.post('/tasks', (Request request) async {
    final payload = await request.readAsString();
    final data = jsonDecode(payload);

    final newTask = {
      'id': DateTime.now().millisecondsSinceEpoch.toString(), // Генерируем ID
      'title': data['title'],
      'description': data['description'] ?? '',
      'isCompleted': false,
      'createdAt': DateTime.now().toIso8601String(),
    };

    tasks.add(newTask);
    return Response.ok(jsonEncode(newTask), headers: {'Content-Type': 'application/json'});
  });

  // 4. PUT /tasks/<id> — Обновить задачу
  router.put('/tasks/<id>', (Request request, String id) async {
    final payload = await request.readAsString();
    final data = jsonDecode(payload);
    
    final index = tasks.indexWhere((t) => t['id'] == id);
    if (index == -1) return Response.notFound('Task not found');

    tasks[index]['title'] = data['title'] ?? tasks[index]['title'];
    tasks[index]['description'] = data['description'] ?? tasks[index]['description'];
    tasks[index]['isCompleted'] = data['isCompleted'] ?? tasks[index]['isCompleted'];

    return Response.ok(jsonEncode(tasks[index]), headers: {'Content-Type': 'application/json'});
  });

  // 5. DELETE /tasks/<id> — Удалить задачу
  router.delete('/tasks/<id>', (Request request, String id) {
    tasks.removeWhere((t) => t['id'] == id);
    return Response.ok('Task deleted');
  });

  // Запуск сервера
  final server = await serve(router, InternetAddress.anyIPv4, 8080);
  print('Сервер запущен на http://${server.address.address}:${server.port}');
}