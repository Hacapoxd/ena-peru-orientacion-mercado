# Estado al 4 dic 2026: Paso 4.2 CERRADO

**Complemento de `CONTEXTO_PROYECTO_ENA.md`. Prevalece sobre sus Secciones 0, 10 (punto 4.2) y 10.2.**

## Revisión de `INFORME_PASO4_2C.md` (solo lectura; cifras según el informe)
| Control | Resultado |
|---|---|
| 79 columnas × 10 años, no nulos CSV vs `ena_raw` | 790 celdas, 0 diferencias |
| 14 columnas con `ausente_en` | No existen en ese CSV; nada quedó fuera |
| 80 vs 79 columnas | Fuera `P104_UM`, `P105`, `P105_N`; dentro `P1206_SUP_1/2` |
| Solo 27 columnas en el 4.2 | `v5b` era un diagnóstico enfocado en `C09` |
| Normalización de `UA` | 13 llaves fusionadas (4 en 2016, 9 en 2021); 0 con cultivos en 2+ variantes |
| Integridad | Sin commits ni cambios; HEAD `85ad837` |

**Veredicto: 4.2 ✅.**

**Límites:** se compararon conteos de no nulos, no valor por valor. Que las 13 fusiones sean la misma UA es una inferencia razonable, no una prueba.

## Siguiente
- **4.3 `11_armonizar` + `sql/`** (15 correcciones, un test cada una). Requiere aprobación (sí/no).
- Antes del prompt: leer DECISIONES v1.1.1 y confirmar la columna de peso de 2025 (`FACTOR` no existe en ese CSV).
- En 4.3: revisar las 13 UA fusionadas al unir módulos (sin filas ni titulares duplicados).
- Pendiente en la PC: copiar a `docs/` el contexto actualizado y este complemento.
