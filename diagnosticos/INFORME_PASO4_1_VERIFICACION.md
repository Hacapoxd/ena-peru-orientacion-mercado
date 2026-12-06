# Informe de Verificación Final — Paso 4.1 (`config/` y `R/utils_*.R`)

- **Proyecto:** Ciencia de Datos – Encuesta Nacional Agropecuaria (ENA Perú 2015–2025)
- **Fecha de ejecución:** `2026-12-02`
- **Herramientas utilizadas:** R `4.6.1` (`Rscript --vanilla`, solo lectura) y `git` (cero Python)
- **Resultado global:** **DETENIDO — 1 punto `NO CUMPLE` (Punto 6: `P208`). NO se corrigió ningún archivo y NO se creó el commit.**

> **Convención de rigor:** Cada afirmación se etiqueta explícitamente como **`HECHO`** (respaldada por salida literal de R o `git`) o **`INTERPRETACIÓN`** (causa técnica o análisis derivado).

---

## 1. PARTE A — Verificación de los 7 Puntos (Solo Lectura, Salida Real de R)

### Punto 1 — `config/variables.yml`, entrada `P1104_A`: `valores_validos` (15 a 100)
- **Estado:** **CUMPLE**
- **`HECHO`** Cita literal (`config/variables.yml`, líneas 190–196):
  ```yaml
  190:   - nombre: "P1104_A"
  191:     bloque: "ex_ante"
  192:     nivel: "Titular"
  193:     tipo: "entera"
  194:     valores_validos: {min: 15, max: 100}
  195:     na_estructural: []
  196:     decision: "DEC §4.1-#19"
  ```

### Punto 2 — `P111_1`: campo `nivel` (`UA`)
- **Estado:** **CUMPLE**
- **`HECHO`** Cita literal (`config/variables.yml`, líneas 62–68):
  ```yaml
   62:   - nombre: "P111_1"
   63:     bloque: "ex_ante"
   64:     nivel: "UA"
   65:     tipo: "binaria"
   66:     valores_validos: [0, 1]
   67:     na_estructural: []
   68:     decision: "DEC §4.1-#3"
  ```

### Punto 3 — `P213`: `valores_validos` (0 a 8)
- **Estado:** **CUMPLE**
- **`HECHO`** Cita literal (`config/variables.yml`, líneas 94–100):
  ```yaml
   94:   - nombre: "P213"
   95:     bloque: "ex_ante"
   96:     nivel: "Cultivo"
   97:     tipo: "categorica"
   98:     valores_validos: [0, 1, 2, 3, 4, 5, 6, 7, 8]
   99:     na_estructural: []
  100:     decision: "DEC §4.1-#7"
  ```

### Punto 4 — `na_estructural` de `P901`, `P905`, `P1106` (`2021`) y `P101` (`2018`, `2021`)
- **Estado:** **CUMPLE**
- **`HECHO`** Cita literal (`config/variables.yml`, líneas 166–180 y 206–220):
  ```yaml
  166:   - nombre: "P901"
  167:     bloque: "ex_ante"
  168:     nivel: "UA"
  169:     tipo: "binaria"
  170:     valores_validos: [1, 2]
  171:     na_estructural: [2021]
  172:     decision: "DEC §4.1-#16"

  174:   - nombre: "P905"
  175:     bloque: "ex_ante"
  176:     nivel: "UA"
  177:     tipo: "binaria"
  178:     valores_validos: [1, 2]
  179:     na_estructural: [2021]
  180:     decision: "DEC §4.1-#17"

  206:   - nombre: "P1106"
  207:     bloque: "ex_ante"
  208:     nivel: "Titular"
  209:     tipo: "categorica"
  210:     valores_validos: [1, 2, 3, 4, 5, 6, 7]
  211:     na_estructural: [2021]
  212:     decision: "DEC §4.1-#21"

  214:   - nombre: "P101"
  215:     bloque: "ex_ante"
  216:     nivel: "UA"
  217:     tipo: "entera"
  218:     valores_validos: {min: 0, max: 89}
  219:     na_estructural: [2018, 2021]
  220:     decision: "DEC §4.1-#22"
  ```

### Punto 5 — `config/config.yml`: partición (`Train 2015-2019 y 2021-2023`, `Valid 2024`, `Test 2025`) y umbral de `50 ha`
- **Estado:** **CUMPLE**
- **`HECHO`** Cita literal (`config/config.yml`, líneas 44–60):
  ```yaml
   44: particion:
   45:   principal:
   46:     train: [2015, 2016, 2017, 2018, 2019, 2021, 2022, 2023]
   47:     valid: [2024]
   48:     test: [2025]
   49:   sensibilidad:
   50:     train: [2023]
   51:     valid: [2024]
   52:     test: [2025]
   ...
   55: poblacion:
   56:   resfin_valido: 1
   57:   codigo_persona_natural: 1
   58:   p204_tipo_validos: [1, 2, 3]
   59:   umbral_superficie_ha: 50.0
   60:   variable_corte: "C09"
  ```

### Punto 6 — `P208`: `decision` y descripción (debe decir conducción espacial, no riego)
- **Estado:** **NO CUMPLE**
- **`HECHO`** Cita literal (`config/variables.yml`, líneas 78–84):
  ```yaml
   78:   - nombre: "P208"
   79:     bloque: "ex_ante"
   80:     nivel: "Cultivo"
   81:     tipo: "categorica"
   82:     valores_validos: [1, 2, 3, 4]
   83:     na_estructural: []
   84:     decision: "DEC §4.1-#5"
  ```
- **`HECHO`** El campo `decision` sí es `"DEC §4.1-#5"` (línea 84), pero **no existe ningún campo `descripcion` (ni texto aclaratorio)** en la entrada `P208` de `config/variables.yml` que indique que es conducción espacial del cultivo y no riego.
- **`INTERPRETACIÓN`** En la creación inicial de `config/variables.yml`, las 28 predictoras solo incluyeron los 7 campos solicitados (`nombre`, `bloque`, `nivel`, `tipo`, `valores_validos`, `na_estructural`, `decision`), omitiendo `descripcion`. Agregar el campo `descripcion` (al menos en `P208`, o de manera homogénea en las 28 predictoras) resolvería este hallazgo y reforzaría la corrección de diccionario (`CORR-15` / `DEC §4.1-#5`).

### Punto 7 — `P212`: predictora Ex-Ante
- **Estado:** **CUMPLE**
- **`HECHO`** Cita literal (`config/variables.yml`, líneas 86–92):
  ```yaml
   86:   - nombre: "P212"
   87:     bloque: "ex_ante"
   88:     nivel: "Cultivo"
   89:     tipo: "categorica"
   90:     valores_validos: [1, 2, 3, 4, 5, 6, 7]
   91:     na_estructural: []
   92:     decision: "DEC §4.1-#6"
  ```

---

## 2. PARTE B — Decisión y Estado Git

- **`HECHO`** Al resultar el **Punto 6 = `NO CUMPLE`**, se detuvo el flujo según la regla de Parte B: **no se modificó ningún archivo y no se realizó ningún commit**.
- **`HECHO`** Salida literal de `git log --oneline -n 3`:
  ```text
  cc8f2e9 docs: actualizar contexto (Paso 3 cerrado)
  6be8249 chore: crear estructura del proyecto v2 (Paso 3c)
  48b11d2 build(renv): reparar entorno e instalar paquetes (Paso 3b-3)
  ```
- **`HECHO`** **Hash del commit del Paso 4.1:** `NO CREADO` (último commit vigente en `HEAD`: `cc8f2e9`).
- **`HECHO`** Salida literal de `git status --short` (previa a la escritura de este informe):
  ```text
  ?? INFORME_PASO4_1.md
  ?? R/utils_io.R
  ?? R/utils_validacion.R
  ?? config/config.yml
  ?? config/variables.yml
  ?? tests/testthat/test-utils_io.R
  ?? tests/testthat/test-utils_validacion.R
  ```

---

## 3. Checklist Final

- [x] Verificación ejecutada únicamente con R (`Rscript --vanilla`) en modo solo lectura, sin Python.
- [x] Los 7 puntos evaluados con cita literal de archivo y línea (`6 CUMPLE`, `1 NO CUMPLE`).
- [x] Se respetó la regla de parada ante `NO CUMPLE`: no se modificó `config/variables.yml` ni ningún otro archivo del proyecto.
- [x] No se ejecutó `git commit` (`HEAD` verificado en `cc8f2e9` con `git log --oneline -n 3`).
- [x] No se instalaron paquetes ni se tocaron `docs/`, `legacy/`, `data/` ni `renv.lock`.
- [x] Informe [INFORME_PASO4_1_VERIFICACION.md](file:///c:/Users/pc/Downloads/data_science/Data_Science_/INFORME_PASO4_1_VERIFICACION.md) generado con `HECHO` vs `INTERPRETACIÓN`.
