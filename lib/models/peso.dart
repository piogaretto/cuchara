import 'diario.dart';

/// Una pesada: el día y los kilos. [origen] es la app que la anotó en
/// Health Connect (una balanza, Samsung Health…); null si la anotó la
/// persona en Cuchara.
class RegistroPeso {
  const RegistroPeso({required this.fecha, required this.kg, this.origen});

  /// Solo el día, sin la hora.
  final DateTime fecha;
  final double kg;
  final String? origen;

  bool get aMano => origen == null;

  factory RegistroPeso.fromJson(Map<String, dynamic> json) => RegistroPeso(
        fecha: fechaDeClave(json['fecha'] as String),
        kg: (json['kg'] as num).toDouble(),
      );

  Map<String, dynamic> toJson() => {'fecha': claveFecha(fecha), 'kg': kg};
}

/// Si la meta se corrige sola según cómo va el peso, y cuándo se miró por
/// última vez (se corrige una vez por semana).
class AjustePeso {
  const AjustePeso({this.activo = true, this.revisado, this.healthConnect = false, this.aviso = 0});

  final bool activo;

  /// `aaaa-mm-dd` de la última revisión; null si nunca se revisó.
  final String? revisado;

  /// Traer el peso de Health Connect (balanzas, Samsung Health…).
  final bool healthConnect;

  /// Cuánto cambió la meta (kcal por día) desde que la persona cerró el
  /// último aviso; 0 si no hay nada que contarle.
  final double aviso;

  AjustePeso copiar({bool? activo, String? revisado, bool? healthConnect, double? aviso}) => AjustePeso(
        activo: activo ?? this.activo,
        revisado: revisado ?? this.revisado,
        healthConnect: healthConnect ?? this.healthConnect,
        aviso: aviso ?? this.aviso,
      );

  factory AjustePeso.fromJson(Map<String, dynamic> json) => AjustePeso(
        activo: json['activo'] as bool? ?? true,
        revisado: json['revisado'] as String?,
        healthConnect: json['healthConnect'] as bool? ?? false,
        aviso: (json['aviso'] as num?)?.toDouble() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'activo': activo,
        if (revisado != null) 'revisado': revisado,
        'healthConnect': healthConnect,
        if (aviso != 0) 'aviso': aviso,
      };
}
