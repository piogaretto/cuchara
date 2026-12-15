import 'package:flutter_test/flutter_test.dart';
import 'package:recetas/data/repositorio_recetas.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('los JSON están declarados como assets y se cargan desde la app', () async {
    final repo = RepositorioRecetasAsset();
    final catalogo = await repo.catalogo();
    final recetas = await repo.todas(catalogo);
    expect(catalogo.todos, isNotEmpty);
    expect(recetas, isNotEmpty);
  });
}
