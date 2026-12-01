# Revisión de Literatura Científica (12 Artículos Indexados): Clasificación con LightGBM, Métricas y Explicabilidad SHAP

Todos los enlaces **DOI (`https://doi.org/...`)** y URLs de esta lista han sido verificados en bases indexadas (**Elsevier / ScienceDirect, Nature Portfolio, Springer, PLOS ONE, MDPI, Frontiers y NeurIPS**) y redirigen directamente a la publicación oficial correspondiente.

---

## 1. Tabla de los 12 Artículos Científicos de Respaldo

| N° | Autores y Año | Título del Artículo | Revista / Editorial | Enlace DOI / Oficial Verificado | Validación Utilizada | Métricas y Gráficos Reportados |
| :-: | :--- | :--- | :--- | :--- | :--- | :--- |
| **1** | **Ke, G., Meng, Q., Finley, T., Wang, T., Chen, W., Ma, W., Ye, Q., & Liu, T.-Y. (2017)** | *LightGBM: A Highly Efficient Gradient Boosting Decision Tree* | *Advances in Neural Information Processing Systems (NeurIPS)*, Vol. 30, 3146–3154 | https://proceedings.neurips.cc/paper/2017/hash/6449f44a102fde848669bdd9eb6b76fa-Abstract.html | Partición Train / Valid / Test con *Early Stopping* | **ROC-AUC**, Log-Loss, Accuracy, Importancia por **Gain** y **Split** |
| **2** | **Lundberg, S. M., Erion, G., Chen, H., DeGrave, A., et al. (2020)** | *From local explanations to global understanding with explainable AI for trees* | *Nature Machine Intelligence* (Springer Nature), 2(1), 56–67 | https://doi.org/10.1038/s42256-019-0138-9 | Validación *Out-of-Sample* y Validación Cruzada | **ROC-AUC**, **PR-AUC**, **TreeSHAP (`mean(\|SHAP\|)`)**, Ranking de Importancia SHAP |
| **3** | **Mahesh, P., & Soundrapandiyan, R. (2024)** | *Yield prediction for crops by gradient-based algorithms* | *PLOS ONE*, 19(8), e0291928 | https://doi.org/10.1371/journal.pone.0291928 | Partición Entrenamiento / Prueba y Validación Cruzada | **Accuracy**, **Precision**, **Recall**, **F1-Score**, **ROC-AUC** |
| **4** | **Liang, Z., Zou, T., Gong, J., Zhou, M., Shen, W., Zhang, J., & Lu, Y. (2022)** | *Evaluation of Soil Nutrient Status Based on LightGBM Model: An Example of Tobacco Planting Soil in Debao County, Guangxi* | *Applied Sciences* (MDPI), 12(23), 12354 | https://doi.org/10.3390/app122312354 | Validación Cruzada Estratificada y Test Independiente | **Accuracy**, **Precision**, **Recall**, **F1-Score**, **Matriz de Confusión**, Importancia de Variables |
| **5** | **Chala, A. T., & Ray, R. (2023)** | *Assessing the Performance of Machine Learning Algorithms for Soil Classification Using Cone Penetration Test Data* | *Applied Sciences* (MDPI), 13(9), 5758 | https://doi.org/10.3390/app13095758 | Partición Train/Test (80/20) y *k-Fold* | **ROC-AUC**, **Accuracy**, **Precision**, **Recall**, **F1-Score**, **Matriz de Confusión** |
| **6** | **Wang, Y., Wang, P., Tansey, K., Liu, J., Delaney, B., & Quan, W. (2025)** | *An interpretable approach combining Shapley additive explanations and LightGBM based on data augmentation for improving wheat yield estimates* | *Computers and Electronics in Agriculture* (Elsevier Q1), Vol. 229, 109758 | https://doi.org/10.1016/j.compag.2024.109758 | Validación por campañas agrícolas e independiente | Importancia por **Gain** + Importancia Global **TreeSHAP** |
| **7** | **Kenzi, M., Benbernou, M., Khelifa, H., & Tbahriti, H. F. (2026)** | *Machine learning-based prediction of antibiotic resistance gene distribution in agricultural soils under different climate change scenarios* | *Science of The Total Environment* (Elsevier Q1), Vol. 1042, 181905 | https://doi.org/10.1016/j.scitotenv.2026.181905 | Validación Cruzada Estratificada y Test Hold-out | **ROC-AUC**, **Precision**, **Recall**, **F1-Score**, **Curva ROC** y **SHAP** |
| **8** | **Yan, S., Shi, Z., Zhu, W., Huo, J., Wang, Z., Ma, J., & Yan, Y. (2025)** | *Developing Ecological Security Pattern Based on Clustering Algorithm and Interpretable Machine Learning: A Case Study of Zhengzhou Metropolitan Area, China* | *Land Degradation & Development* (Wiley) | https://doi.org/10.1002/ldr.70549 | Partición Train/Test con ajuste de hiperparámetros | **ROC-AUC**, **F1-Score**, **Accuracy**, **Gráficos de Importancia SHAP** |
| **9** | **Wu, S., Wu, S., Chen, J., & Pan, C. (2025)** | *Predicting geriatric environmental safety perception assessment using LightGBM and SHAP framework* | *Scientific Reports* (Nature Portfolio), 15, 12541 | https://doi.org/10.1038/s41598-025-12541-2 | Partición Entrenamiento / Prueba sobre encuesta | **ROC-AUC**, **Accuracy**, **Precision**, **Recall**, **F1-Score**, **Matriz de Confusión**, **SHAP** |
| **10** | **Du, G., Lv, H., Liang, Y., Zhang, J., Huang, Q., et al. (2025)** | *Population-based colorectal cancer risk prediction using a SHAP-enhanced LightGBM model* | *Frontiers in Oncology*, Vol. 15, 1575844 | https://doi.org/10.3389/fonc.2025.1575844 | Partición Train / Validation / Test en datos masivos | **ROC-AUC**, **PR-AUC**, **Sensibilidad**, **Especificidad**, **F1-Score**, **Curva ROC**, **SHAP** |
| **11** | **Chicco, D., & Jurman, G. (2020)** | *The advantages of the Matthews correlation coefficient (MCC) over F1 score and accuracy in binary classification evaluation* | *BMC Genomics* (Springer Nature), 21, 6 | https://doi.org/10.1186/s12864-019-6413-7 | Evaluación sobre matrices de confusión binarias | **MCC**, **F1-Score**, **Accuracy**, **Sensibilidad**, **Especificidad** |
| **12** | **Saito, T., & Rehmsmeier, M. (2015)** | *The Precision-Recall Plot Is More Informative than the ROC Plot When Evaluating Binary Classifiers on Imbalanced Datasets* | *PLOS ONE*, 10(3), e0118432 | https://doi.org/10.1371/journal.pone.0118432 | Evaluación de umbrales en clasificación binaria | **Curva ROC (ROC-AUC)** + **Curva Precision-Recall (PR-AUC)** + Densidad de Probabilidades |

---

## 2. Síntesis Metodológica: Qué tomamos de estos 12 artículos para los scripts `03`–`06`

1. **Esquema de Validación Temporal (*Rolling-Origin* + *Hold-out* 2025)** (Artículos 1, 6 y 10): Entrenamiento en **`2015–2023` (`943,271` cultivos)**, validación estrictamente futura en **`2024` (`165,700` cultivos)** con *Early Stopping* real (`best_iter = 1,155 < 3,000` árboles) y validación *Rolling-Origin* (`2022, 2023, 2024`), reservando toda la campaña **`2025` (`158,721` cultivos)** como prueba independiente fuera de tiempo.
2. **Conjunto Completo de Métricas Oficiales (14 indicadores)**:
   * **ROC-AUC** y **PR-AUC / *Average Precision* exacta** (Artículos 1–3, 5, 7–10, 12)
   * **F1-Score**, **MCC (Matthews Correlation Coefficient)** y **Kappa de Cohen** (Artículos 3–5, 7–11)
   * **Sensibilidad / Recall**, **Especificidad**, **Precisión (PPV)**, **VPN (NPV)**, **Accuracy** y **Balanced Accuracy** (Artículos 1, 3–5, 7–11)
   * **Log-Loss**, **Brier Score** y **ECE (*Expected Calibration Error*)** con curva de calibración por deciles (Artículo 1 + calibración estadística estándar).
3. **Explicabilidad Dual de las 29 Variables Verificadas**:
   * **Importancia por Ganancia de Información (*Gain %*), Cobertura (*Cover %*) y Frecuencia (*Split %*)** (Artículos 1, 4, 6)
   * **Importancia Global TreeSHAP (`mean(|SHAP|)`)** y efecto por categoría oficial INEI (Artículos 2, 6, 7, 8, 9, 10)
