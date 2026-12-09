# Dashboard Interactivo Shiny — ENA Perú 2015–2025

Aplicación Shiny autocontenida (`< 5 MB`) que visualiza los resultados del estudio *Predicción Ex-Ante e Interpretabilidad de la Orientación al Mercado Agrícola en el Perú (ENA 2015–2025)* e incluye un simulador *ex-ante* en vivo con `LightGBM` + recalibración Platt + `TreeSHAP`.

## Ejecutar en local (R / Positron)

```r
shiny::runApp("app")
```

## Publicar gratis en Posit Connect Cloud (desde GitHub)

1. Subir el repositorio completo a GitHub (`git push`).
2. Iniciar sesión con GitHub en [connect.posit.cloud](https://connect.posit.cloud).
3. Clic en **Publish → Shiny → seleccionar repositorio → `app/app.R`** (usa automáticamente `app/manifest.json` y `app/data/`).

## Actualizar `app/data/` tras cambios en el pipeline

```r
Rscript R/70_preparar_datos_shiny.R
Rscript -e "rsconnect::writeManifest(appDir = 'app', appPrimaryDoc = 'app.R')"
```
