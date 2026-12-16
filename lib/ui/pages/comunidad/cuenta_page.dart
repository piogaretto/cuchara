import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/comunidad.dart';
import '../../../state/comunidad.dart';
import '../../widgets/hoja.dart';
import '../../../l10n/traducir.dart';

/// Muestra el error tal cual se le puede decir a la persona.
void avisar(BuildContext context, Object error) {
  final texto = error is ErrorComunidad ? error.mensaje : 'Algo salió mal. Probá de nuevo.'.tr;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texto)));
}

/// Si la persona no entró, abre la pantalla de cuenta. Devuelve true si al
/// final tiene sesión.
Future<bool> asegurarCuenta(BuildContext context, WidgetRef ref, {String? motivo}) async {
  if (ref.read(cuentaProvider).value != null) return true;
  final ok = await Navigator.of(context).push<bool>(
    MaterialPageRoute(builder: (_) => CuentaPage(motivo: motivo)),
  );
  if (ok != true) return false;
  // Cargar ya la cuenta nueva y lo que tenía marcado, así la acción que
  // estaba por hacer (calificar, guardar) parte del estado correcto.
  ref.invalidate(cuentaProvider);
  try {
    await ref.read(interaccionesProvider.future);
  } catch (_) {}
  return true;
}

/// Entrar o crear una cuenta con email y contraseña.
class CuentaPage extends ConsumerStatefulWidget {
  const CuentaPage({super.key, this.motivo});

  /// Por qué se le pide entrar ("Para guardar recetas…").
  final String? motivo;

  @override
  ConsumerState<CuentaPage> createState() => _CuentaPageState();
}

class _CuentaPageState extends ConsumerState<CuentaPage> {
  final _form = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _email = TextEditingController();
  final _clave = TextEditingController();
  bool _nueva = false;
  bool _ocupado = false;
  String? _confirmar;

  @override
  void dispose() {
    _nombre.dispose();
    _email.dispose();
    _clave.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _ocupado = true);
    final repo = ref.read(repositorioComunidadProvider);
    try {
      if (_nueva) {
        final falta = await repo.crearCuenta(_nombre.text, _email.text, _clave.text);
        if (falta) {
          setState(() {
            _confirmar = _email.text.trim();
            _nueva = false;
          });
          return;
        }
      } else {
        await repo.ingresar(_email.text, _clave.text);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) avisar(context, e);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _google() async {
    setState(() => _ocupado = true);
    final repo = ref.read(repositorioComunidadProvider);
    try {
      await repo.entrarConGoogle();
      if (repo.cuentaActual != null && mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) avisar(context, e);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _olvide() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      avisar(context, ErrorComunidad('Escribí tu email arriba y volvé a tocar acá.'.tr));
      return;
    }
    try {
      await ref.read(repositorioComunidadProvider).recuperarClave(email);
    } catch (e) {
      if (mounted) avisar(context, e);
      return;
    }
    if (!mounted) return;
    final ok = await showDialog<bool>(context: context, builder: (_) => _NuevaClave(email: email));
    if (ok == true && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final secundario = tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    final conGoogle = ref.watch(repositorioComunidadProvider).conGoogle;
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(title: Text(_nueva ? 'Crear cuenta'.tr : 'Entrar'.tr)),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            sliver: SliverToBoxAdapter(
              child: Form(
                key: _form,
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        widget.motivo ??
                            'Con una cuenta subís tus recetas, guardás las que te gustan y las ves adaptadas en Para vos.'.tr,
                        style: secundario,
                      ),
                      if (_confirmar != null) ...[
                        const SizedBox(height: 16),
                        Text(
                          'Te mandamos un correo a $_confirmar. Abrí el enlace y después entrá acá.'.tr,
                          style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.primary),
                        ),
                      ],
                      const SizedBox(height: 24),
                      if (conGoogle) ...[
                        BotonGoogle(onPressed: _ocupado ? null : _google),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          child: Row(
                            children: [
                              const Expanded(child: Divider()),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                child: Text('o con tu email'.tr, style: secundario),
                              ),
                              const Expanded(child: Divider()),
                            ],
                          ),
                        ),
                      ],
                      if (_nueva) ...[
                        TextFormField(
                          controller: _nombre,
                          textCapitalization: TextCapitalization.words,
                          autofillHints: const [AutofillHints.name],
                          decoration: InputDecoration(
                            labelText: 'Tu nombre'.tr,
                            helperText: 'Es lo que ven los demás en tus recetas'.tr,
                          ),
                          validator: (v) {
                            final n = v?.trim().length ?? 0;
                            return n < 2 || n > 40 ? 'Entre 2 y 40 letras'.tr : null;
                          },
                        ),
                        const SizedBox(height: 16),
                      ],
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        decoration: const InputDecoration(labelText: 'Email'),
                        validator: (v) =>
                            RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v?.trim() ?? '') ? null : 'Revisá el email'.tr,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _clave,
                        obscureText: true,
                        autofillHints: [_nueva ? AutofillHints.newPassword : AutofillHints.password],
                        decoration: InputDecoration(labelText: 'Contraseña'.tr),
                        validator: (v) => (v?.length ?? 0) < 8 ? 'Al menos 8 caracteres'.tr : null,
                        onFieldSubmitted: (_) => _enviar(),
                      ),
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _ocupado ? null : _enviar,
                        child: Text(_nueva ? 'Crear cuenta'.tr : 'Entrar'.tr),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _ocupado ? null : () => setState(() => _nueva = !_nueva),
                        child: Text(_nueva ? 'Ya tengo cuenta'.tr : 'No tengo cuenta, crear una'.tr),
                      ),
                      if (!_nueva)
                        TextButton(
                          onPressed: _ocupado ? null : _olvide,
                          child: Text('Me olvidé la contraseña'.tr),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const FinSeguro(),
        ],
      ),
    );
  }
}

/// "Continuar con Google", con la G de colores dibujada (sin imágenes).
class BotonGoogle extends StatelessWidget {
  const BotonGoogle({super.key, required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        icon: const SizedBox.square(dimension: 20, child: CustomPaint(painter: _G())),
        label: Text('Continuar con Google'.tr),
      );
}

class _G extends CustomPainter {
  const _G();

  @override
  void paint(Canvas canvas, Size size) {
    final grosor = size.width * 0.2;
    final r = Rect.fromLTWH(grosor / 2, grosor / 2, size.width - grosor, size.height - grosor);
    Paint pincel(int color) => Paint()
      ..color = Color(color)
      ..style = PaintingStyle.stroke
      ..strokeWidth = grosor;
    const grado = 3.14159265 / 180;
    canvas
      ..drawArc(r, -40 * grado, -95 * grado, false, pincel(0xFFEA4335))
      ..drawArc(r, -135 * grado, -90 * grado, false, pincel(0xFFFBBC05))
      ..drawArc(r, -225 * grado, -95 * grado, false, pincel(0xFF34A853))
      ..drawArc(r, 40 * grado, -40 * grado, false, pincel(0xFF4285F4))
      ..drawRect(
        Rect.fromLTWH(size.width / 2, size.height / 2 - grosor / 2, size.width / 2, grosor),
        Paint()..color = const Color(0xFF4285F4),
      );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Código del correo + contraseña nueva. Al confirmar, la persona queda adentro.
class _NuevaClave extends ConsumerStatefulWidget {
  const _NuevaClave({required this.email});
  final String email;

  @override
  ConsumerState<_NuevaClave> createState() => _NuevaClaveState();
}

class _NuevaClaveState extends ConsumerState<_NuevaClave> {
  final _form = GlobalKey<FormState>();
  final _codigo = TextEditingController();
  final _clave = TextEditingController();
  bool _ocupado = false;

  @override
  void dispose() {
    _codigo.dispose();
    _clave.dispose();
    super.dispose();
  }

  Future<void> _confirmar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _ocupado = true);
    try {
      await ref.read(repositorioComunidadProvider).cambiarClaveConCodigo(widget.email, _codigo.text, _clave.text);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) avisar(context, e);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Nueva contraseña'.tr),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Te mandamos un código a ${widget.email}.'.tr),
            const SizedBox(height: 16),
            TextFormField(
              controller: _codigo,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              decoration: InputDecoration(labelText: 'Código'.tr),
              validator: (v) => (v?.trim().length ?? 0) < 6 ? 'Revisá el código'.tr : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _clave,
              obscureText: true,
              autofillHints: const [AutofillHints.newPassword],
              decoration: InputDecoration(labelText: 'Contraseña nueva'.tr),
              validator: (v) => (v?.length ?? 0) < 8 ? 'Al menos 8 caracteres'.tr : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text('Cancelar'.tr)),
        FilledButton(onPressed: _ocupado ? null : _confirmar, child: Text('Cambiar'.tr)),
      ],
    );
  }
}
