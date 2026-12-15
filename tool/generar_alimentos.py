"""Genera assets/alimentos.json a partir de USDA SR28 (dominio público).

Uso: python3 tool/generar_alimentos.py <carpeta con food_des.tsv, nut_data.tsv>
Los TSV salen del volcado SQL de SR28 (tablas food_des y nut_data).
"""
import json, sys, os

# Nutriente -> número USDA (NUTR_NO). Valores cada 100 g.
NUTRIENTES = {
    'energia': '208', 'proteina': '203', 'carbohidratos': '205', 'fibra': '291', 'azucares': '269',
    'grasa': '204', 'saturadas': '606', 'monoinsaturadas': '645', 'poliinsaturadas': '646',
    'trans': '605', 'colesterol': '601', 'omega3Ala': '851', 'epa': '629', 'dha': '621', 'omega6La': '618',
    'vitA': '320', 'vitC': '401', 'vitD': '328', 'vitE': '323', 'vitK': '430', 'b1': '404', 'b2': '405',
    'b3': '406', 'b5': '410', 'b6': '415', 'folato': '435', 'b12': '418', 'colina': '421',
    'calcio': '301', 'hierro': '303', 'magnesio': '304', 'fosforo': '305', 'potasio': '306', 'sodio': '307',
    'zinc': '309', 'cobre': '312', 'manganeso': '315', 'selenio': '317',
    'triptofano': '501', 'treonina': '502', 'isoleucina': '503', 'leucina': '504', 'lisina': '505',
    'metionina': '506', 'cisteina': '507', 'fenilalanina': '508', 'tirosina': '509', 'valina': '510',
    'histidina': '512',
}

# id, nombre, grupo, unidad, densidad (g por ml; 1 si es g), NDB_No de USDA
ALIMENTOS = [
    ('pechuga-pollo', 'Pechuga de pollo', 'proteina-principal', 'g', 1, '05062'),
    ('pechuga-pavo', 'Pechuga de pavo', 'proteina-principal', 'g', 1, '05710'),
    ('merluza', 'Merluza', 'proteina-principal', 'g', 1, '15132'),
    ('bacalao', 'Bacalao fresco', 'proteina-principal', 'g', 1, '15015'),
    ('salmon', 'Salmón', 'proteina-principal', 'g', 1, '15236'),
    ('atun-al-agua', 'Atún al agua', 'proteina-principal', 'g', 1, '15121'),
    ('carne-picada-magra', 'Carne picada magra (90/10)', 'proteina-principal', 'g', 1, '23562'),
    ('tofu-firme', 'Tofu firme', 'proteina-principal', 'g', 1, '16426'),
    ('tempeh', 'Tempeh', 'proteina-principal', 'g', 1, '16114'),
    ('arroz-integral', 'Arroz integral (crudo)', 'cereal', 'g', 1, '20036'),
    ('arroz-blanco', 'Arroz blanco (crudo)', 'cereal', 'g', 1, '20044'),
    ('quinoa', 'Quinoa (cruda)', 'cereal', 'g', 1, '20035'),
    ('fideos-integrales', 'Fideos integrales (crudos)', 'cereal', 'g', 1, '20124'),
    ('cuscus', 'Cuscús (crudo)', 'cereal', 'g', 1, '20028'),
    ('lentejas', 'Lentejas (secas)', 'legumbre', 'g', 1, '16069'),
    ('garbanzos', 'Garbanzos (secos)', 'legumbre', 'g', 1, '16056'),
    ('porotos-negros', 'Porotos negros (secos)', 'legumbre', 'g', 1, '16014'),
    ('porotos-soja', 'Porotos de soja (secos)', 'legumbre', 'g', 1, '16108'),
    ('papa', 'Papa', 'tuberculo', 'g', 1, '11352'),
    ('boniato', 'Boniato', 'tuberculo', 'g', 1, '11507'),
    ('zapallo', 'Zapallo', 'tuberculo', 'g', 1, '11422'),
    ('brocoli', 'Brócoli', 'verdura-acompanamiento', 'g', 1, '11090'),
    ('coliflor', 'Coliflor', 'verdura-acompanamiento', 'g', 1, '11135'),
    ('zapallito', 'Zapallito', 'verdura-acompanamiento', 'g', 1, '11477'),
    ('chauchas', 'Chauchas', 'verdura-acompanamiento', 'g', 1, '11052'),
    ('zanahoria', 'Zanahoria', 'verdura-acompanamiento', 'g', 1, '11124'),
    ('morron-rojo', 'Morrón rojo', 'verdura-acompanamiento', 'g', 1, '11821'),
    ('champinones', 'Champiñones', 'verdura-acompanamiento', 'g', 1, '11260'),
    ('tomate', 'Tomate', 'verdura-cruda', 'g', 1, '11529'),
    ('cebolla', 'Cebolla', 'verdura-cruda', 'g', 1, '11282'),
    ('espinaca', 'Espinaca', 'hoja-verde', 'g', 1, '11457'),
    ('acelga', 'Acelga', 'hoja-verde', 'g', 1, '11147'),
    ('rucula', 'Rúcula', 'hoja-verde', 'g', 1, '11959'),
    ('lechuga', 'Lechuga', 'hoja-verde', 'g', 1, '11251'),
    ('aceite-oliva', 'Aceite de oliva', 'aceite', 'ml', 0.92, '04053'),
    ('aceite-girasol', 'Aceite de girasol', 'aceite', 'ml', 0.92, '04506'),
    ('aceite-canola', 'Aceite de canola', 'aceite', 'ml', 0.92, '04582'),
    ('avena', 'Avena arrollada', 'copos-desayuno', 'g', 1, '08120'),
    ('salvado-avena', 'Salvado de avena', 'copos-desayuno', 'g', 1, '20033'),
    ('leche-descremada', 'Leche descremada', 'leche', 'ml', 1.03, '01085'),
    ('leche-sin-lactosa', 'Leche descremada sin lactosa', 'leche', 'ml', 1.03, '01085'),
    ('leche-semidescremada', 'Leche semidescremada', 'leche', 'ml', 1.03, '01082'),
    ('leche-entera', 'Leche entera', 'leche', 'ml', 1.03, '01077'),
    ('bebida-soja', 'Bebida de soja sin azúcar', 'leche', 'ml', 1.01, '16222'),
    ('bebida-almendras', 'Bebida de almendras sin azúcar', 'leche', 'ml', 1.0, '14091'),
    ('banana', 'Banana', 'fruta', 'g', 1, '09040'),
    ('manzana', 'Manzana', 'fruta', 'g', 1, '09003'),
    ('pera', 'Pera', 'fruta', 'g', 1, '09252'),
    ('naranja', 'Naranja', 'fruta', 'g', 1, '09200'),
    ('frutillas', 'Frutillas', 'fruta', 'g', 1, '09316'),
    ('arandanos', 'Arándanos', 'fruta', 'g', 1, '09050'),
    ('durazno', 'Durazno', 'fruta', 'g', 1, '09236'),
    ('palta', 'Palta', 'palta', 'g', 1, '09037'),
    ('mantequilla-mani', 'Mantequilla de maní', 'untable', 'g', 1, '16398'),
    ('mantequilla-almendras', 'Mantequilla de almendras', 'untable', 'g', 1, '12195'),
    ('tahini', 'Tahini (pasta de sésamo)', 'untable', 'g', 1, '12698'),
    ('almendras', 'Almendras', 'fruto-seco', 'g', 1, '12061'),
    ('nueces', 'Nueces', 'fruto-seco', 'g', 1, '12155'),
    ('semillas-chia', 'Semillas de chía', 'semillas', 'g', 1, '12006'),
    ('semillas-lino', 'Semillas de lino', 'semillas', 'g', 1, '12220'),
    ('huevos', 'Huevos', 'huevo', 'g', 1, '01123'),
    ('claras', 'Claras de huevo', 'huevo', 'g', 1, '01124'),
    ('queso-magro', 'Queso magro', 'queso', 'g', 1, '01028'),
    ('ricota-magra', 'Ricota magra', 'queso', 'g', 1, '01037'),
    ('queso-cabra', 'Queso de cabra fresco', 'queso', 'g', 1, '01159'),
    ('pan-integral', 'Pan integral', 'pan', 'g', 1, '18075'),
    ('pan-centeno', 'Pan de centeno', 'pan', 'g', 1, '18060'),
    ('galletas-arroz', 'Galletas de arroz', 'pan', 'g', 1, '19816'),
    ('yogur-descremado', 'Yogur natural descremado', 'yogur', 'g', 1, '01118'),
    ('yogur-griego', 'Yogur griego natural', 'yogur', 'g', 1, '01287'),
    ('yogur-soja', 'Yogur de soja natural', 'yogur', 'g', 1, '43476'),
    ('granola', 'Granola', 'crocante', 'g', 1, '08037'),
    ('copos-maiz', 'Copos de maíz', 'crocante', 'g', 1, '08020'),
    ('muesli', 'Muesli', 'crocante', 'g', 1, '08286'),
    ('miel', 'Miel', 'endulzante', 'g', 1, '19296'),
    ('jarabe-arce', 'Jarabe de arce', 'endulzante', 'g', 1, '19353'),
    ('mermelada-light', 'Mermelada light', 'endulzante', 'g', 1, '43344'),
    ('proteina-whey', 'Proteína de suero (whey) en polvo', 'proteina-en-polvo', 'g', 1, '14058'),
    ('proteina-soja', 'Proteína aislada de soja en polvo', 'proteina-en-polvo', 'g', 1, '16122'),
    ('harina-soja', 'Harina de soja', 'harina-proteica', 'g', 1, '16115'),
    ('proteina-soja-50', 'Proteína de soja (50 %)', 'harina-proteica', 'g', 1, '16117'),
    ('leche-polvo-descremada', 'Leche en polvo descremada', 'leche-en-polvo', 'g', 1, '01154'),
    ('leche-polvo-entera', 'Leche en polvo entera', 'leche-en-polvo', 'g', 1, '01090'),
    ('maicena', 'Maicena', 'espesante', 'g', 1, '20027'),
    ('gelatina-sin-sabor', 'Gelatina sin sabor', 'gelificante', 'g', 1, '19177'),
    ('esencia-vainilla', 'Esencia de vainilla', 'saborizante', 'ml', 0.88, '02050'),
    ('agua', 'Agua', 'agua', 'ml', 1, '14411'),
    ('cacao-amargo', 'Cacao amargo en polvo', 'cacao', 'g', 1, '19165'),
    # Comunes y baratos en Uruguay (pedido de j, 2026-12-15).
    ('soja-texturizada', 'Soja texturizada (seca)', 'proteina-principal', 'g', 1, '16117'),
    ('gluten-trigo', 'Gluten de trigo (para seitán)', 'proteina-principal', 'g', 1, '48052'),
    ('muslo-pollo', 'Muslo de pollo sin piel', 'proteina-principal', 'g', 1, '05096'),
    ('pollo-entero', 'Pollo entero con piel', 'proteina-principal', 'g', 1, '05006'),
    ('carne-picada-comun', 'Carne picada común (80/20)', 'proteina-principal', 'g', 1, '23572'),
    ('lomo-cerdo', 'Lomo de cerdo', 'proteina-principal', 'g', 1, '10024'),
    ('arroz-parboiled', 'Arroz parboiled (crudo)', 'cereal', 'g', 1, '20046'),
    ('fideos-secos', 'Fideos secos comunes (crudos)', 'cereal', 'g', 1, '20120'),
    ('polenta', 'Polenta (harina de maíz)', 'cereal', 'g', 1, '20022'),
    ('porotos-colorados', 'Porotos colorados (secos)', 'legumbre', 'g', 1, '16027'),
    ('porotos-alubia', 'Porotos alubia (secos)', 'legumbre', 'g', 1, '16024'),
    ('arvejas-partidas', 'Arvejas partidas (secas)', 'legumbre', 'g', 1, '16085'),
    ('harina-trigo', 'Harina de trigo 0000', 'harina', 'g', 1, '20581'),
    ('harina-integral', 'Harina integral', 'harina', 'g', 1, '20080'),
    ('repollo', 'Repollo', 'verdura-acompanamiento', 'g', 1, '11109'),
    ('choclo', 'Choclo', 'verdura-acompanamiento', 'g', 1, '11167'),
    ('remolacha', 'Remolacha', 'verdura-acompanamiento', 'g', 1, '11080'),
    ('mandarina', 'Mandarina', 'fruta', 'g', 1, '09218'),
    ('mani', 'Maní tostado sin sal', 'fruto-seco', 'g', 1, '16390'),
    ('pan-blanco', 'Pan blanco (flauta)', 'pan', 'g', 1, '18069'),
    ('requeson', 'Requesón', 'queso', 'g', 1, '01016'),
    ('pan-rallado', 'Pan rallado', 'pan', 'g', 1, '18079'),
]

def main(carpeta):
    datos = {}
    for linea in open(os.path.join(carpeta, 'nut_data.tsv'), encoding='utf-8'):
        p = linea.split('\t')
        datos.setdefault(p[0], {})[p[1]] = float(p[2])
    salida = []
    for (id_, nombre, grupo, unidad, densidad, ndb) in ALIMENTOS:
        d = datos[ndb]
        nut = {}
        for clave, nro in NUTRIENTES.items():
            # ALA: si no está el dato n-3 específico, el 18:3 sin diferenciar (casi todo es ALA).
            nros = [nro] + (['619'] if clave == 'omega3Ala' else [])
            valor = next((d[n] for n in nros if n in d), None)
            if valor is not None:
                nut[clave] = round(valor * densidad, 4)
        salida.append({
            'id': id_, 'nombre': nombre, 'grupo': grupo, 'unidad': unidad, 'usda': ndb,
            'kcalPor100': round(d['208'] * densidad, 1),
            'proteinaPor100': round(d.get('203', 0) * densidad, 2),
            'carbohidratosPor100': round(d.get('205', 0) * densidad, 2),
            'grasaPor100': round(d.get('204', 0) * densidad, 2),
            'nutrientes': nut,
        })
    with open('assets/alimentos.json', 'w', encoding='utf-8') as f:
        f.write('[\n' + ',\n'.join('  ' + json.dumps(a, ensure_ascii=False) for a in salida) + '\n]\n')
    faltan = {k: sum(1 for a in salida if k not in a['nutrientes']) for k in NUTRIENTES}
    print(len(salida), 'alimentos. Sin dato:', {k: v for k, v in faltan.items() if v})

if __name__ == '__main__':
    main(sys.argv[1])
