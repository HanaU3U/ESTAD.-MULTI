# Entrega final. Ejecutar desde esta carpeta o mediante Informe_Final.Rmd.
# Los ajustes no reciben el impago como predictor, componente ni factor.
paquetes <- c("ggplot2", "dplyr", "tidyr", "knitr", "psych", "MASS", "jsonlite", "ragg")
faltan <- paquetes[!vapply(paquetes, requireNamespace, logical(1), quietly = TRUE)]
if (length(faltan)) stop("Faltan paquetes: ", paste(faltan, collapse = ", "))
library(ggplot2)
library(dplyr)
library(tidyr)
options(scipen = 6)
if (.Platform$OS.type == "windows") grDevices::windowsFonts(Arial = grDevices::windowsFont("Arial"))
fmt <- function(x, dig = 1) formatC(x, format = "f", digits = dig,
                                  big.mark = ".", decimal.mark = ",")
fp <- function(x) ifelse(x < .001, "< 0,001", fmt(x, 3))
tabla <- function(x, caption = NULL, digits = 2) {
  knitr::kable(x, format = "html", row.names = FALSE, caption = caption,
               digits = digits, format.args = list(decimal.mark = ",", big.mark = "."))
}
paleta <- c("#176B87", "#D45D35", "#2E8B70", "#8056A5", "#555555")
theme_set(theme_minimal(base_size = 13, base_family = "Arial") +
            theme(legend.position = "bottom", panel.grid.minor = element_blank(),
                  plot.title = element_text(face = "bold", color = "#173B52"),
                  plot.margin = margin(12, 16, 12, 12)))
buscar_raiz <- function(p = getwd()) {
  p <- normalizePath(p, winslash = "/", mustWork = TRUE)
  repeat {
    if (file.exists(file.path(p, "DATASET", "datos_credit.csv"))) return(p)
    padre <- dirname(p)
    if (identical(p, padre)) stop("No se encuentra la carpeta DATASET.")
    p <- padre
  }
}
raiz <- buscar_raiz()
salida <- file.path(raiz, "Entregables", "Tercer Corte")
dir.create(file.path(salida, "resultados"), showWarnings = FALSE)
dir.create(file.path(salida, "figuras"), showWarnings = FALSE)
base <- read.csv(file.path(raiz, "DATASET", "datos_credit.csv"),
                 check.names = FALSE, fileEncoding = "UTF-8")
facturas <- paste0("BILL_AMT", 1:6)
pagos <- paste0("PAY_AMT", 1:6)
estados <- c("PAY_0", paste0("PAY_", 2:6))
continuas <- c("LIMIT_BAL", "AGE", facturas, pagos)
explicativas <- c("LIMIT_BAL", "SEX", "EDUCATION", "MARRIAGE", "AGE", estados, facturas, pagos)
respuesta <- "default payment next month"
stopifnot(all(c(explicativas, respuesta) %in% names(base)))
validas <- apply(as.matrix(base[c(explicativas, respuesta)]), 1, function(x) all(is.finite(x)))
datos <- base[validas, explicativas]
fila_csv <- which(validas)
n <- nrow(datos)
impago <- base[[respuesta]][validas] == 1
stopifnot(all(base[[respuesta]][validas] %in% 0:1), all(datos$LIMIT_BAL > 0),
          all(as.matrix(datos[pagos]) >= 0))
duplicadas <- sum(duplicated(datos))
educ_corregida <- sum(datos$EDUCATION %in% c(0, 5, 6))
mar_corregido <- sum(datos$MARRIAGE == 0)
datos$EDUCATION[datos$EDUCATION %in% c(0, 5, 6)] <- 4
datos$MARRIAGE[datos$MARRIAGE == 0] <- 3
atraso <- datos$PAY_0 >= 2
meses_atraso <- rowSums(datos[estados] >= 1)
uso_cupo <- datos$BILL_AMT1 / datos$LIMIT_BAL

# Mahalanobis: misma transformación del segundo corte, sin eliminar extremos.
M <- as.matrix(datos[continuas])
Mt <- M
Mt[, "LIMIT_BAL"] <- log(M[, "LIMIT_BAL"])
Mt[, facturas] <- sign(M[, facturas]) * log1p(abs(M[, facturas]))
Mt[, pagos] <- log1p(M[, pagos])
d2_crudo <- mahalanobis(M, colMeans(M), cov(M))
d2 <- mahalanobis(Mt, colMeans(Mt), cov(Mt))
corte_d2 <- qchisq(.99, ncol(Mt))
atipico <- d2 > corte_d2
extremo_uni <- apply(abs(scale(Mt)) > 3, 1, any)

# PCA numérico: referencia idéntica al segundo corte, sin transformar los montos.
pca_num <- prcomp(M, center = TRUE, scale. = TRUE)
pct_num <- 100 * pca_num$sdev^2 / sum(pca_num$sdev^2)
k80_num <- which(cumsum(pct_num) > 80)[1]

# PCA mixto: conserva los 26 campos de la entrega anterior, sin respuesta ni fila.
X <- cbind(M,
  EDUCATION = unname(c("1" = 3, "2" = 2, "3" = 1, "4" = 0)[as.character(datos$EDUCATION)]),
  pmax(as.matrix(datos[estados]), 0),
  SEX_Hombre = as.numeric(datos$SEX == 1), SEX_Mujer = as.numeric(datos$SEX == 2),
  MARRIAGE_Casado = as.numeric(datos$MARRIAGE == 1),
  MARRIAGE_Soltero = as.numeric(datos$MARRIAGE == 2),
  MARRIAGE_Otros = as.numeric(datos$MARRIAGE == 3))
X <- X[, apply(X, 2, sd) > 0, drop = FALSE]
pca <- prcomp(X, center = TRUE, scale. = TRUE)
bloque <- function(v) colSums(pca$rotation[v, , drop = FALSE]^2)[1:4]
k_fact <- which.max(bloque(facturas))
orden_atr <- order(bloque(estados), decreasing = TRUE)
k_atr <- if (orden_atr[1] != k_fact) orden_atr[1] else orden_atr[2]
for (k in seq_len(ncol(pca$rotation))) {
  ancla <- if (k == k_fact) sum(pca$rotation[facturas, k]) else
    if (k == k_atr) sum(pca$rotation[estados, k]) else
      pca$rotation[which.max(abs(pca$rotation[, k])), k]
  if (ancla < 0) {
    pca$rotation[, k] <- -pca$rotation[, k]
    pca$x[, k] <- -pca$x[, k]
  }
}
lambda <- pca$sdev^2
pct <- 100 * lambda / sum(lambda)
acum <- cumsum(pct)
k80 <- which(acum > 80)[1]
Z_pca <- scale(X)
stopifnot(abs(sum(lambda) - ncol(X)) < 1e-8,
          max(abs(Z_pca - pca$x %*% t(pca$rotation))) < 1e-8)
reparto <- data.frame(Componente = seq_along(pct), Autovalor = lambda,
                      Porcentaje = pct, Acumulado = acum)
# Presupuesto común: exactamente el 20 %, desempate reproducible por fila del CSV.
top20 <- function(s) rank(-s, ties.method = "first") <= ceiling(.20 * length(s))
solo_c1 <- top20(pca$x[, 1])
costo_pca <- data.frame(
  Criterio = c("20 % superior de C1", "PAY_0 de 2 o más meses"),
  Seleccionados = c(sum(solo_c1), sum(atraso)),
  Con_atraso_2mas = c(sum(solo_c1 & atraso), sum(atraso)),
  Atraso_2mas_fuera = c(sum(!solo_c1 & atraso), 0))
# Cortes del mapa orientados a la pregunta del banco: p80 de facturación y atraso.
Cf <- pca$x[, k_fact]; Ca <- pca$x[, k_atr]
umbral_fact <- unname(quantile(Cf, .80))
umbral_atr <- unname(quantile(Ca, .80))

# Factorial: mismas nueve variables elegidas en el aporte del 2 de diciembre.
vars_fa <- c("LIMIT_BAL", "AGE", facturas, "PAY_AMT6")
Y <- as.matrix(datos[vars_fa]); Z_fa <- scale(Y); R_fa <- cor(Y)
kmo14 <- psych::KMO(cor(M)); kmo9 <- psych::KMO(R_fa)
kmo_tabla <- data.frame(Variable = continuas, MSA_14 = unname(kmo14$MSAi),
                        MSA_9 = unname(kmo9$MSAi[match(continuas, vars_fa)]))
pcfa <- psych::principal(Y, nfactors = 1, rotate = "none", scores = FALSE)
pf <- psych::fa(Y, nfactors = 1, fm = "pa", rotate = "none", scores = "regression",
                max.iter = 10000, min.err = 1e-8)
ml <- factanal(Y, factors = 1, rotation = "none")
orientar <- function(L) if (L["BILL_AMT4"] < 0) -L else L
L_pc <- orientar(pcfa$loadings[, 1])
L_pf <- orientar(pf$loadings[, 1])
L_ml <- orientar(ml$loadings[, 1])
stopifnot(all(L_pf^2 >= 0), all(L_pf^2 <= 1))
score_pc <- as.numeric(Z_fa %*% (L_pc / sqrt(sum(L_pc^2))))
score_pf <- as.numeric(Z_fa %*% solve(R_fa, L_pf))
score_ml <- as.numeric(Z_fa %*% solve(R_fa, L_ml))
sel_pc <- top20(score_pc); sel_pf <- top20(score_pf)
sel_ml <- top20(score_ml)
evaluar_L <- function(L, nombre, sel) {
  E <- R_fa - tcrossprod(L)
  e <- E[upper.tri(E)]
  data.frame(Metodo = nombre, Comun_media_pct = 100 * mean(L^2),
             RMSR = sqrt(mean(e^2)), Error_maximo = max(abs(e)),
             Seleccionados = sum(sel), Salen_respecto_PF = sum(sel_pf & !sel),
             Entran_respecto_PF = sum(!sel_pf & sel),
             Impago_top_pct = 100 * mean(impago[sel]))
}
comparacion_fa <- rbind(evaluar_L(L_pc, "PCFA", sel_pc),
                        evaluar_L(L_pf, "PF", sel_pf), evaluar_L(L_ml, "ML (contraste)", sel_ml))
cargas <- data.frame(Variable = vars_fa, Carga_PCFA = L_pc, Carga_PF = L_pf,
                     Comun_PCFA_pct = 100 * L_pc^2, Comun_PF_pct = 100 * L_pf^2,
                     Propia_PCFA_pct = 100 * (1 - L_pc^2), Propia_PF_pct = 100 * (1 - L_pf^2))
cargas_largas <- cargas %>% select(Variable, Comun_PCFA_pct, Comun_PF_pct) %>%
  pivot_longer(-Variable, names_to = "Metodo", values_to = "Comun") %>%
  mutate(Metodo = ifelse(Metodo == "Comun_PCFA_pct", "PCFA", "PF"),
         Variable = factor(Variable, levels = rev(vars_fa)))
residuales <- R_fa - tcrossprod(L_pf)
ind <- which(upper.tri(residuales), arr.ind = TRUE)
pares <- data.frame(Variable_1 = vars_fa[ind[, 1]], Variable_2 = vars_fa[ind[, 2]],
                    Observada = R_fa[ind], Reproducida_PF = tcrossprod(L_pf)[ind],
                    Residual_PF = residuales[ind])
pares <- pares[order(abs(pares$Residual_PF), decreasing = TRUE), ]
# Dos factores: sensibilidad al número de dimensiones, no segunda etiqueta firme.
pc2 <- psych::principal(Y, nfactors = 2, rotate = "oblimin", scores = FALSE)
pf2_advertencias <- character()
pf2 <- withCallingHandlers(
  psych::fa(Y, nfactors = 2, fm = "pa", rotate = "oblimin", scores = "none",
            max.iter = 10000, min.err = 1e-8),
  warning = function(w) {
    pf2_advertencias <<- c(pf2_advertencias, conditionMessage(w))
    invokeRestart("muffleWarning")
  })
pf2_comun_max <- max(pf2$communality)
pf2_valido <- pf2_comun_max <= 1 && !length(pf2_advertencias)
alinear2 <- function(modelo) {
  L <- unclass(modelo$loadings)
  ord <- order(-colSums(abs(L[facturas, , drop = FALSE])))
  L <- L[, ord, drop = FALSE]
  for (j in 1:2) {
    a <- if (j == 1) "BILL_AMT4" else rownames(L)[which.max(abs(L[, j]))]
    if (L[a, j] < 0) L[, j] <- -L[, j]
  }
  L
}
L_pc2 <- alinear2(pc2); L_pf2 <- alinear2(pf2)
sensibilidad2 <- data.frame(Variable = vars_fa, PCFA_1 = L_pc2[, 1], PCFA_2 = L_pc2[, 2],
                            PF_1 = L_pf2[, 1], PF_2 = L_pf2[, 2])

# MANOVA: cálculo de Ana conservado y aislado para no pisar objetos PCA/factorial.
source(file.path(salida, "manova_integrado.R"), local = TRUE, encoding = "UTF-8")
stopifnot(nrow(ana$d) == n, identical(ana$d$fila_csv, fila_csv),
          isTRUE(all.equal(as.matrix(ana$d[continuas]), M, check.attributes = FALSE)))
manova_tabla <- do.call(rbind, lapply(names(ana$res), function(k) {
  a <- ana$res[[k]]
  data.frame(Grupo = k, Pillai = a$pillai, Wilks = a$wilks,
    p_Holm = ana$p_holm[k], Variacion_entre_pct = 100 * a$eta,
    Variacion_nivel_pct = 100 * a$eta_nivel, Variacion_perfil_pct = 100 * a$eta_perfil,
    Acierto_LDA_pct = 100 * a$acierto, Base_mayoritaria_pct = 100 * a$base,
    Acierto_balanceado_pct = 100 * a$balanceado, p_Box = a$box$p, p_Wald = a$wald$p)
}))
acompanantes <- datos %>% mutate(Cupo = ana$d$cupo, Estado = ana$d$estado,
                                Atraso = atraso) %>% group_by(Cupo) %>%
  summarise(Clientes = n(), Edad_mediana = median(AGE),
             Atraso_2mas_pct = 100 * mean(Atraso), .groups = "drop")
medias_estado <- data.frame(ana$Z, Estado = ana$d$estado) %>%
  pivot_longer(-Estado, names_to = "Variable", values_to = "Valor") %>%
  group_by(Estado, Variable) %>% summarise(Media = mean(Valor), .groups = "drop")

# Tres ejemplos informativos: selección sin mirar el impago.
representante <- function(cond) {
  ids <- which(cond)
  if (!length(ids)) stop("No hay caso que satisfaga el criterio.")
  # Cercano a la mediana del puntaje PF dentro del conjunto elegible.
  ids[which.min(abs(score_pf[ids] - median(score_pf[ids])))]
}
idx_casos <- c(representante(atraso & !solo_c1 & !sel_pf),
               representante(sel_pc != sel_pf),
               representante(sel_pf & !atraso & sel_pc == sel_pf))
stopifnot(!anyDuplicated(idx_casos))
motivos <- c("A: atraso que el resumen de facturación deja fuera",
             "B: cambia de selección al pasar de PCFA a PF",
             "C: facturación alta compartida sin atraso de 2+ meses")
casos <- data.frame(Caso = LETTERS[1:3], Fila_CSV = fila_csv[idx_casos],
  Motivo = motivos, Cupo_NT = datos$LIMIT_BAL[idx_casos], PAY_0 = datos$PAY_0[idx_casos],
  Factura_sep_NT = datos$BILL_AMT1[idx_casos], Abono_sep_NT = datos$PAY_AMT1[idx_casos],
  Impago_observado = ifelse(impago[idx_casos], "Sí", "No"),
  D2 = d2[idx_casos], Atipico = atipico[idx_casos],
  C1 = pca$x[idx_casos, 1], C_facturacion = Cf[idx_casos], C_atraso = Ca[idx_casos],
  Seleccion_C1 = solo_c1[idx_casos], Puntaje_PCFA = score_pc[idx_casos],
  Puntaje_PF = score_pf[idx_casos], Seleccion_PCFA = sel_pc[idx_casos],
  Seleccion_PF = sel_pf[idx_casos], Grupo_cupo = ana$d$cupo[idx_casos],
  Grupo_estado = ana$d$estado[idx_casos], Nivel_MANOVA = ana$nivel[idx_casos])
corregidas_numericas <- 0L
decisiones_datos <- data.frame(
  Tema = c("Filas y finitos", "Identificador", "Filas idénticas", "Educación", "Estado civil",
           "Historial", "Facturas negativas", "Pagos cero", "Atípicos", "Valores numéricos", "Respuesta"),
  Conteo = c(n, n, duplicadas, educ_corregida, mar_corregido,
             sum(as.matrix(base[validas, estados]) <= 0), sum(rowSums(M[, facturas] < 0) > 0),
             sum(rowSums(M[, pagos] == 0) > 0), sum(atipico), corregidas_numericas, n),
  Decision = c(paste(sum(!validas), "filas excluidas por faltantes/no finitos"),
    "Fila del CSV, excluye encabezado; no equivale a ID original",
    "Conservar: igualdad de campos no demuestra error ni repetición de persona",
    "0, 5 y 6 a Otros (4), agrupación operativa; no corregir al valor verdadero",
    "0 a Otros (3), conservando incertidumbre de origen",
    "Agrupar -2, -1 y 0 solo para el eje de atraso; MANOVA conserva los códigos",
    "Conservar y usar logaritmo con signo en distancias y MANOVA",
    "Conservar; un abono nulo no demuestra impago",
    "Revisar, conservar; referencia chi-cuadrado aproximada al 99 %",
    "No hay errores de montos verificados; no borrar ni winsorizar",
    "Fuera de ajustes y elección de casos; solo contraste retrospectivo"))

# Figuras compartidas por informe y presentación.
g_varianza <- ggplot(reparto, aes(Componente, Porcentaje)) +
  geom_col(fill = paleta[1]) + geom_line(aes(y = Acumulado), color = paleta[2]) +
  geom_point(aes(y = Acumulado), color = paleta[2]) +
  geom_hline(yintercept = 80, linetype = 2, color = "grey50") +
  scale_x_continuous(breaks = seq_len(ncol(X))) +
  labs(title = "Una componente deja gran parte del perfil fuera",
       subtitle = "PCA mixto: barras individuales y línea acumulada", y = "Varianza (%)", x = "Componente")
set.seed(20261203)
ii <- sample(n, min(n, 5000))
mapa <- data.frame(Cf = Cf, Ca = Ca, Atraso = ifelse(atraso, "2+ meses en septiembre", "Resto"))
mapa_casos <- data.frame(Cf = Cf[idx_casos], Ca = Ca[idx_casos], Caso = LETTERS[1:3])
g_mapa <- ggplot(mapa[ii, ], aes(Cf, Ca, color = Atraso)) +
  geom_point(alpha = .25, size = .7) +
  geom_vline(xintercept = umbral_fact, linetype = 2, color = "grey35") +
  geom_hline(yintercept = umbral_atr, linetype = 2, color = "grey35") +
  geom_point(data = mapa_casos, aes(Cf, Ca), inherit.aes = FALSE, color = "black", size = 3, shape = 21, fill = "#FFDC73") +
  geom_text(data = mapa_casos, aes(Cf, Ca, label = Caso), inherit.aes = FALSE,
            nudge_y = .5, color = "black", fontface = "bold", size = 5) +
  scale_color_manual(values = c("2+ meses en septiembre" = paleta[2], "Resto" = paleta[1])) +
  coord_cartesian(xlim = range(c(quantile(Cf, c(.005, .995)), Cf[idx_casos])),
                  ylim = range(c(quantile(Ca, c(.005, .995)), Ca[idx_casos]))) +
  labs(title = "Facturación y atraso describen dimensiones diferentes",
       subtitle = "5.000 filas para dibujar; cortes p80 calculados con toda la base; A, B y C son las filas seguidas",
       x = paste0("C", k_fact, ": facturación (", fmt(pct[k_fact]), " %)"),
       y = paste0("C", k_atr, ": atraso (", fmt(pct[k_atr]), " %)"), color = NULL)
g_comun <- ggplot(cargas_largas, aes(Comun, Variable, fill = Metodo)) +
  geom_col(position = "dodge", width = .7) +
  scale_fill_manual(values = c(PCFA = paleta[2], PF = paleta[1])) +
  scale_x_continuous(limits = c(0, 100)) +
  labs(title = "PCFA atribuye más varianza al componente compartido",
       subtitle = "Un factor, nueve variables estandarizadas; parte propia = 100 % menos la barra",
       x = "Parte común (%)", y = NULL, fill = NULL)
g_puntajes <- ggplot(data.frame(PCFA = score_pc, PF = score_pf, Cambio = sel_pc != sel_pf),
                      aes(PCFA, PF, color = Cambio)) +
  geom_point(alpha = .3, size = .7) +
  scale_color_manual(values = c(`FALSE` = "#A9BBC5", `TRUE` = paleta[2])) +
  labs(title = "El método cambia algunos clientes del quintil superior",
       subtitle = paste(sum(sel_pf & !sel_pc), "salen y", sum(sel_pc & !sel_pf), "entran al pasar de PCFA a PF"),
       x = "Puntaje de componente PCFA", y = "Puntaje factorial PF", color = "Cambia")
g_manova <- ggplot(medias_estado, aes(Variable, Media, color = Estado, group = Estado)) +
  geom_hline(yintercept = 0, linetype = 2, color = "grey60") +
  geom_line(linewidth = .8) + geom_point(size = 2.5) +
  scale_color_manual(values = paleta) +
  scale_x_discrete(labels = c(factura_previa = "Factura media\nabril-agosto", factura_sep = "Factura\nseptiembre",
                             abono_previo = "Abono medio\nabril-agosto", abono_sep = "Abono\nseptiembre")) +
  labs(title = "El estado de pago acompaña perfiles distintos de montos",
       subtitle = "Promedios transformados y estandarizados; cero es la media global", x = NULL, y = "Media (z)", color = NULL)
g_tasas <- ggplot(ana$tasas_estado, aes(Estado, `Impago observado (%)`)) +
  geom_col(fill = paleta[1], width = .65) +
  geom_text(aes(label = paste0(fmt(`Impago observado (%)`), " %")), vjust = -.6, size = 5) +
  scale_x_discrete(labels = function(x) vapply(x, function(v) paste(strwrap(v, 16), collapse = "\n"), "")) +
  scale_y_continuous(limits = c(0, 80)) +
  labs(title = "El atraso observado orienta la prioridad de revisión",
       subtitle = "Impago de octubre por estado registrado en septiembre de 2005", x = NULL, y = "Impago observado (%)")
for (nm in c("varianza", "mapa", "comun", "puntajes", "manova", "tasas")) {
  ggsave(file.path(salida, "figuras", paste0(nm, ".png")), get(paste0("g_", nm)),
          width = 11, height = 6, dpi = 170, bg = "white")
}

# Auditoría de cifras: tablas completas, filas y controles de correspondencia.
exportar <- function(x, nombre) write.csv(x, file.path(salida, "resultados", paste0(nombre, ".csv")),
                                         row.names = FALSE, fileEncoding = "UTF-8")
exportar(decisiones_datos, "01_decisiones_datos")
exportar(reparto, "02_pca_varianza")
exportar(data.frame(Variable = rownames(pca$rotation), pca$rotation[, 1:k80]), "03_pca_pesos")
exportar(costo_pca, "04_pca_costo_clientes")
exportar(cargas, "05_factorial_cargas_comun_propia")
exportar(comparacion_fa, "06_factorial_comparacion")
exportar(pares, "07_factorial_residuales")
exportar(sensibilidad2, "08_dos_factores")
exportar(manova_tabla, "09_manova")
exportar(acompanantes, "10_acompanantes_cupo")
exportar(ana$decision, "11_reglas_revision")
exportar(ana$tasas_estado, "12_tasas_estado")
exportar(casos, "13_casos_seguidos")
exportar(kmo_tabla, "14_kmo")
exportar(data.frame(Fila_CSV = fila_csv, C1 = pca$x[, 1], C_facturacion = Cf, C_atraso = Ca,
                    PCFA = score_pc, PF = score_pf, Seleccion_PCFA = sel_pc, Seleccion_PF = sel_pf,
                    PAY_0 = datos$PAY_0, D2 = d2, Impago = impago), "15_puntajes_clientes")
exportar(as.data.frame.matrix(ana$res$estado$confusion), "16_confusion_estado")
exportar(as.data.frame.matrix(ana$res$cupo$confusion), "17_confusion_cupo")
writeLines(capture.output(sessionInfo()), file.path(salida, "resultados", "sessionInfo.txt"))
met <- list(n = n, n_original = nrow(base), columnas_csv = ncol(base), excluidas = sum(!validas),
  atipicos = sum(atipico), atipicos_solo_conjunto = sum(atipico & !extremo_uni),
  corte_d2 = corte_d2, pct_c1 = pct[1], pct_plano = sum(pct[c(k_fact, k_atr)]),
  k80 = k80, acum_k80 = acum[k80], k80_num = k80_num,
  atraso_n = sum(atraso), atraso_fuera_c1 = sum(atraso & !solo_c1),
  atraso_fuera_pf = sum(atraso & !sel_pf), cambios_salen = sum(sel_pc & !sel_pf),
  cambios_entran = sum(!sel_pc & sel_pf), kmo14 = kmo14$MSA, kmo9 = kmo9$MSA,
  impago_total = sum(impago), impago_pct = 100 * mean(impago),
  impago_factor = 100 * mean(impago[sel_pf]), impago_resto = 100 * mean(impago[!sel_pf]),
  manova = manova_tabla, factorial = comparacion_fa,
  reglas = ana$decision, tasas = ana$tasas_estado, revision_ampliada = ana$revision_atraso,
  pf2_comun_max = pf2_comun_max, pf2_valido = pf2_valido,
  pf2_advertencias = pf2_advertencias, casos = casos)
jsonlite::write_json(met, file.path(salida, "resultados", "metricas.json"),
                      auto_unbox = TRUE, pretty = TRUE, digits = 12)
message("Análisis completado: ", n, " filas y tres casos enlazados.")
