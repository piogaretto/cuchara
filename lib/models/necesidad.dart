import '../l10n/traducir.dart';

/// Cómo se agrupan en la pantalla de necesidades.
enum GrupoNecesidad {
  alimentacion('Cómo comés'),
  alergia('Alergias e intolerancias'),
  salud('Salud'),
  etapa('Embarazo y lactancia'),
  dia('Tu día a día');

  const GrupoNecesidad(this._etiqueta);
  final String _etiqueta;
  String get etiqueta => _etiqueta.tr;
}

/// Algo que la persona necesita de su comida, además del peso que busca.
///
/// Hay de dos tipos, y una puede ser de los dos:
///
/// - Las que tienen [evita] dejan afuera todo alimento que lleve alguno de
///   esos rasgos (`assets/contiene.json`): se cambia por otro del mismo tipo
///   o la receta no se ofrece (ver `logic/necesidades.dart`).
/// - Las demás no prohíben nada: ordenan las recetas (primero las que más
///   ayudan) y algunas cambian las metas del día.
enum Necesidad {
  vegetariana(GrupoNecesidad.alimentacion, 'Vegetariana', 'Sin carne ni pescado.',
      evita: {'carne', 'pescado', 'marisco', 'gelatina'}),
  vegana(GrupoNecesidad.alimentacion, 'Vegana',
      'Sin nada de origen animal. La vitamina B12 no está en las plantas: hace falta un suplemento.',
      evita: {'carne', 'pescado', 'marisco', 'gelatina', 'leche', 'huevo', 'miel'}),
  pescetariana(GrupoNecesidad.alimentacion, 'Pescado sí, carne no', 'Pescado y mariscos, pero no carne.',
      evita: {'carne', 'gelatina'}),
  sinCerdo(GrupoNecesidad.alimentacion, 'Sin cerdo', 'Ni carne de cerdo ni fiambres que la lleven.',
      evita: {'cerdo', 'gelatina'}),

  sinGluten(GrupoNecesidad.alergia, 'Sin gluten', 'Para celíacos: sin trigo, avena, cebada ni centeno.',
      evita: {'gluten'}),
  sinLactosa(GrupoNecesidad.alergia, 'Sin lactosa', 'Lácteos sin lactosa, bebidas vegetales y quesos duros sí.',
      evita: {'lactosa'}),
  sinLeche(GrupoNecesidad.alergia, 'Alergia a la leche', 'Sin ningún lácteo, tampoco los deslactosados.',
      evita: {'leche'}),
  sinHuevo(GrupoNecesidad.alergia, 'Huevo', 'Sin huevo ni lo que lo lleva.', evita: {'huevo'}),
  sinMani(GrupoNecesidad.alergia, 'Maní', 'Sin maní ni lo que lo lleva.', evita: {'mani'}),
  sinFrutosSecos(GrupoNecesidad.alergia, 'Frutos secos', 'Sin nueces, almendras, avellanas y parecidos.',
      evita: {'fruto-seco'}),
  sinSoja(GrupoNecesidad.alergia, 'Soja', 'Sin soja, tofu ni salsa de soja.', evita: {'soja'}),
  sinPescado(GrupoNecesidad.alergia, 'Pescado', 'Sin pescado, tampoco en lata.', evita: {'pescado'}),
  sinMariscos(GrupoNecesidad.alergia, 'Mariscos', 'Sin camarones, mejillones, calamar y parecidos.',
      evita: {'marisco'}),
  sinSesamo(GrupoNecesidad.alergia, 'Sésamo', 'Sin sésamo ni tahini.', evita: {'sesamo'}),

  presionAlta(GrupoNecesidad.salud, 'Presión alta',
      'Primero las recetas con menos sodio, y tu límite del día baja a 1500 mg. Condimentá con limón, ajo y hierbas en lugar de sal.'),
  azucar(GrupoNecesidad.salud, 'Diabetes o prediabetes',
      'Primero las que tienen carbohidratos con mucha fibra y poca azúcar agregada.'),
  colesterol(GrupoNecesidad.salud, 'Colesterol alto',
      'Primero las que tienen menos grasa saturada, y tu límite del día baja al 6 % de las calorías.'),
  hierro(GrupoNecesidad.salud, 'Hierro bajo (anemia)', 'Primero las que más hierro tienen.'),
  huesos(GrupoNecesidad.salud, 'Cuidar los huesos', 'Primero las que más calcio tienen.'),
  fibra(GrupoNecesidad.salud, 'Tránsito lento', 'Primero las que más fibra tienen. Acompañalas con agua.'),

  embarazo1(GrupoNecesidad.etapa, 'Embarazo, 1.er trimestre',
      'Metas de vitaminas y minerales de embarazo. En estos meses no hacen falta calorías extra.',
      evita: {'no-embarazo'}),
  embarazo2(GrupoNecesidad.etapa, 'Embarazo, 2.º trimestre',
      'Metas de embarazo y 340 kcal más por día.',
      evita: {'no-embarazo'}),
  embarazo3(GrupoNecesidad.etapa, 'Embarazo, 3.er trimestre',
      'Metas de embarazo y 450 kcal más por día.',
      evita: {'no-embarazo'}),
  lactancia(GrupoNecesidad.etapa, 'Dando el pecho', 'Metas de lactancia y 330 kcal más por día.'),

  pocoApetito(GrupoNecesidad.dia, 'Me lleno rápido',
      'Primero platos chicos con más calorías, para llegar a tu meta sin comer tanto volumen.'),
  quedaConHambre(GrupoNecesidad.dia, 'Me quedo con hambre',
      'Primero platos abundantes, con mucha verdura y fibra para las mismas calorías.'),
  pocoTiempo(GrupoNecesidad.dia, 'Poco tiempo para cocinar', 'Primero las que se hacen en 20 minutos o menos.');

  const Necesidad(this.grupo, this._etiqueta, this._descripcion, {this.evita = const {}});

  final GrupoNecesidad grupo;
  final String _etiqueta;
  String get etiqueta => _etiqueta.tr;
  final String _descripcion;
  String get descripcion => _descripcion.tr;

  /// Rasgos de un alimento (`Alimento.contiene`) que la dejan afuera.
  final Set<String> evita;

  bool get esEmbarazo => this == embarazo1 || this == embarazo2 || this == embarazo3;

  /// Las que no pueden ir juntas: comer de una manera u otra, una sola etapa,
  /// llenarse rápido o quedarse con hambre.
  Set<Necesidad> get excluye => switch (this) {
        vegetariana || vegana || pescetariana => {vegetariana, vegana, pescetariana}..remove(this),
        embarazo1 || embarazo2 || embarazo3 || lactancia =>
          {embarazo1, embarazo2, embarazo3, lactancia}..remove(this),
        pocoApetito => {quedaConHambre},
        quedaConHambre => {pocoApetito},
        _ => const {},
      };
}

/// Suma o saca [n], sacando las que no van con ella.
Set<Necesidad> alternarNecesidad(Set<Necesidad> actuales, Necesidad n) =>
    actuales.contains(n) ? ({...actuales}..remove(n)) : ({...actuales, n}..removeAll(n.excluye));
