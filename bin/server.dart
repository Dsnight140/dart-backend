import 'dart:convert';
import 'dart:io';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:postgres/postgres.dart';

void main() async {
  final endpoint = Endpoint(
    host: 'localhost',
    database: 'postgres',
    username: 'postgres',
    password: 'mysecretpassword',
    port: 5432,
  );
  final conn = await Connection.open(
    endpoint,
    settings: ConnectionSettings(sslMode: SslMode.disable),
  );

  // Миграции (создаем таблицы по очереди)
  await conn.execute(
    'CREATE TABLE IF NOT EXISTS categories (id SERIAL PRIMARY KEY, name TEXT NOT NULL UNIQUE, description TEXT)',
  );
  await conn.execute(
    'CREATE TABLE IF NOT EXISTS products (id SERIAL PRIMARY KEY, name TEXT NOT NULL, price DECIMAL NOT NULL CHECK (price >= 0), stock INTEGER DEFAULT 0, category_id INTEGER REFERENCES categories(id) ON DELETE CASCADE)',
  );

  final router = Router();

  // 1. Создание категории
  router.post('/categories', (Request request) async {
    final data = jsonDecode(await request.readAsString());
    await conn.execute(
      Sql.named('INSERT INTO categories (name, description) VALUES (@n, @d)'),
      parameters: {'n': data['name'], 'd': data['description']},
    );
    return Response.ok(jsonEncode({'message': 'Категория создана'}));
  });

  // 2. Получение всех категорий
  router.get('/categories', (Request request) async {
    final res = await conn.execute(
      'SELECT id, name, description FROM categories',
    );
    return Response.ok(
      jsonEncode(
        res
            .map((r) => {'id': r[0], 'name': r[1], 'description': r[2]})
            .toList(),
      ),
    );
  });

  // 3. Добавление товара + ВАЛИДАЦИЯ
  router.post('/products', (Request request) async {
    final data = jsonDecode(await request.readAsString());

    if (data['name'] == null || data['name'].toString().isEmpty) {
      return Response.badRequest(
        body: jsonEncode({'error': 'Название не может быть пустым'}),
      );
    }
    if (data['price'] < 0) {
      return Response.badRequest(
        body: jsonEncode({'error': 'Цена не может быть отрицательной'}),
      );
    }

    await conn.execute(
      Sql.named(
        'INSERT INTO products (name, price, stock, category_id) VALUES (@n, @p, @s, @c)',
      ),
      parameters: {
        'n': data['name'],
        'p': data['price'],
        's': data['stock'],
        'c': data['category_id'],
      },
    );
    return Response.ok(jsonEncode({'message': 'Товар добавлен'}));
  });

  // 4. Список товаров + ФИЛЬТРАЦИЯ (Усложнение)
  router.get('/products', (Request request) async {
    final catId = request.url.queryParameters['category'];
    final query = (catId != null)
        ? Sql.named('SELECT * FROM products WHERE category_id = @id')
        : Sql.named('SELECT * FROM products');

    final res = await conn.execute(
      query,
      parameters: catId != null ? {'id': int.parse(catId)} : {},
    );
    return Response.ok(
      jsonEncode(
        res
            .map(
              (r) => {
                'id': r[0],
                'name': r[1],
                'price': r[2],
                'stock': r[3],
                'category_id': r[4],
              },
            )
            .toList(),
      ),
    );
  });

  // 5. Обновление цены (PATCH)
  router.patch('/products/<id>', (Request request, String id) async {
    final data = jsonDecode(await request.readAsString());
    await conn.execute(
      Sql.named('UPDATE products SET price = @p WHERE id = @id'),
      parameters: {'p': data['price'], 'id': int.parse(id)},
    );
    return Response.ok(jsonEncode({'message': 'Цена обновлена'}));
  });

  // 6. Удаление + 404
  router.delete('/products/<id>', (Request request, String id) async {
    final res = await conn.execute(
      Sql.named('DELETE FROM products WHERE id = @id'),
      parameters: {'id': int.parse(id)},
    );
    if (res.affectedRows == 0) {
      return Response.notFound(jsonEncode({'error': 'Товар не найден'}));
    }
    return Response.ok(jsonEncode({'message': 'Удалено'}));
  });

  await serve(router.call, InternetAddress.anyIPv4, 8080);
  print('🚀 TechStore API готов к тестам в Postman!');
}
