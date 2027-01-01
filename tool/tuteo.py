"""Pasa un texto de vos a tú, para los países donde no se vosea.

Se escribe en rioplatense y esto lo convierte palabra por palabra. Una forma
de vos que no esté en la tabla corta el script: hay que agregarla (o sumarla a
_NO_SON si no es un verbo).
"""
import re

_VERBOS = """
abrí abre|abrila ábrela|activalo actívalo|activá activa|actualizala actualízala|agregá agrega|almorzás almuerzas
amasá amasa|andá ve|anotás anotas|anotá anota|armá arma|bajás bajas|buscala búscala|buscá busca|caminás caminas
cargá carga|cenás cenas|cociná cocina|compartí comparte|completá completa|comprás compras|comprá compra
comés comes|congelá congela|contanos cuéntanos|cortá corta|cubrís cubres|dale dale|dejá deja|desayunás desayunas
disolvela disuélvela|elegís eliges|elegí elige|enfriá enfría|entrenás entrenas|entrá entra|escribí escribe
escurrila escúrrela|esperá espera|freezá congela|gastás gastas|guardás guardas|guardá guarda|hacés haces
hacé haz|leé lee|hervilo hiérvelo|hidratá hidrata|incorporala incorpórala|licuá licúa|llevá lleva|marcala márcala
marcalas márcalas|marcá marca|merendás meriendas|mezclá mezcla|mirá mira|necesitás necesitas|pagás pagas
pasás pasas|pedí pide|pegala pégala|permití permite|pesés peses|podés puedes|ponele ponle|poné pon|prendé activa
preparás preparas|probá prueba|quedás quedas|querés quieres|repartí reparte|revisá revisa|revolvé revuelve
revolvés revuelves|sabés sabes|serví sirve|sos eres|subís subes|sumá suma|tenés tienes|tildá marca|tocá toca
copiá copia|copialo cópialo|cargalo cárgalo|fijate fíjate|cocinás cocinas
apuntá apunta|acercá acerca|comparalo compáralo|comparalos compáralos|completalos complétalos
buscás buscas|cambiás cambias|condimentá condimenta|dejás dejas|movés mueves|seguí sigue|usá usa|usás usas|venís vienes|volvés vuelves|volvé vuelve
"""
VERBOS = dict(par.rsplit(" ", 1) for par in re.split(r"[|\n]", _VERBOS) if par.strip())

# Terminan como una forma de vos, pero no lo son.
_NO_SON = set("""
más sé está así acá allá ahí qué país además después demás límite comí estás olvidé esté maní puré ají té bebé fainá
açaí ananá marroquí paté maracuyá glasé francés chajá chipá goiás paraná ceará fubá anís café mí sí día dé será
habrá va podrá porqué inglés aquí detrás atrás jamás quizás mburucuyá pororó kuratú papá mamá acarajé tupí japonés
toné baião holandés portugués través interés revés estrés irá tendrá
bogotá panamá pasapurés
panqué ajonjolí
""".split())

_VOSEO = re.compile(r"\b[^\W\d_]*(?:[áéí]s|[áéí])\b")


def _como(original, nueva):
    return nueva[0].upper() + nueva[1:] if original[0].isupper() else nueva


def a_tu(texto):
    def verbo(m):
        nueva = VERBOS.get(m[0].lower())
        return _como(m[0], nueva) if nueva else m[0]

    for m in _VOSEO.finditer(texto):
        if m[0].lower() not in VERBOS and m[0].lower() not in _NO_SON:
            raise SystemExit(f"¿Es voseo? Agregar a tool/tuteo.py: {m[0]!r} en {texto!r}")
    texto = re.sub(r"[^\W\d_]+", verbo, texto)
    texto = re.sub(r"\b([Cc]on) vos\b", r"\1tigo", texto)
    texto = re.sub(r"\b([Pp]ara|[Pp]or|[Aa]|[Dd]e) vos\b", r"\1 ti", texto)
    return re.sub(r"\b[Vv]os\b", lambda m: _como(m[0], "tú"), texto)
