# Adaptado de Ejercicios/manova.Rmd, commit e877e60.
ana <- local({
# Buscar la raíz desde la carpeta de tejido, sin depender de una ruta personal.
buscar_raiz <- function(inicio = getwd()) {
  p <- normalizePath(inicio, winslash = "/", mustWork = TRUE)
  repeat {
    if (file.exists(file.path(p, "DATASET", "datos_credit.csv"))) return(p)
    padre <- dirname(p)
    if (identical(padre, p)) stop("No se encuentra DATASET/datos_credit.csv.")
    p <- padre
  }
}
raiz <- buscar_raiz()
archivo <- file.path(raiz, "DATASET", "datos_credit.csv")
base <- read.csv(archivo, check.names = FALSE, fileEncoding = "UTF-8")
necesarias <- c("LIMIT_BAL", "AGE", "PAY_0", paste0("BILL_AMT", 1:6),
               paste0("PAY_AMT", 1:6), "default payment next month")
stopifnot(all(necesarias %in% names(base)))
stopifnot(all(vapply(base[necesarias], is.numeric, logical(1))))
base$fila_csv <- seq_len(nrow(base)) # Fila de datos, excluyendo el encabezado; no es ID original.
stopifnot(all(base$LIMIT_BAL[!is.na(base$LIMIT_BAL)] > 0),
          all(base$PAY_0[!is.na(base$PAY_0)] %in% c(-2:9)),
          all(base[["default payment next month"]][!is.na(base[["default payment next month"]])] %in% 0:1))
stopifnot(all(as.matrix(base[paste0("PAY_AMT", 1:6)]) >= 0, na.rm = TRUE))

# Los cuartiles se calculan ANTES de cualquier exclusión, como en correspondencias.
cortes <- quantile(base$LIMIT_BAL, 0:4 / 4, na.rm = TRUE, type = 7, names = FALSE)
stopifnot(length(unique(cortes)) == 5L)
niv_cupo <- c("Bajo", "Medio-bajo", "Medio-alto", "Alto")
niv_estado <- c("Sin actividad", "Pago puntual", "Crédito rotativo",
                "1 mes de atraso", "2+ meses de atraso")
base$cupo <- cut(base$LIMIT_BAL, cortes, include.lowest = TRUE,
                 right = TRUE, labels = niv_cupo)
base$estado <- factor(ifelse(base$PAY_0 == -2, niv_estado[1],
                      ifelse(base$PAY_0 == -1, niv_estado[2],
                      ifelse(base$PAY_0 == 0, niv_estado[3],
                      ifelse(base$PAY_0 == 1, niv_estado[4], niv_estado[5])))),
                      levels = niv_estado)

# Contrastar límites y pertenencias con las exportaciones existentes del BI.
ruta_lim <- file.path(raiz, "DATASET", "BI_segundo_corte", "15_limites_categorias.csv")
ruta_cat <- file.path(raiz, "DATASET", "BI_segundo_corte", "02_clientes_categorias.csv")
control_bi <- "No se encontraron exportaciones del BI para contrastar."
if (file.exists(ruta_lim) && file.exists(ruta_cat)) {
  lim_bi <- read.csv(ruta_lim, fileEncoding = "UTF-8")
  lim_bi <- lim_bi[lim_bi$variable == "LIMIT_BAL", ]
  lim_bi <- lim_bi[order(lim_bi$orden), ]
  cat_bi <- read.csv(ruta_cat, fileEncoding = "UTF-8")
  stopifnot(isTRUE(all.equal(cortes, c(lim_bi$limite_inferior[1], lim_bi$limite_superior))))
  # La comparación es por posición de la exportación, comprobando PAY_0 y ambos grupos.
  stopifnot(nrow(base) == nrow(cat_bi),
            identical(as.numeric(base$PAY_0), as.numeric(cat_bi$PAY_0_original)),
            identical(as.integer(base$cupo), as.integer(cat_bi$orden_grupo_limite)),
            identical(as.integer(base$estado), as.integer(cat_bi$orden_estado_pago)))
  control_bi <- "Los límites y las pertenencias de los dos grupos coinciden fila a fila con el BI; solo cambian las etiquetas."
}
variables_modelo <- c("LIMIT_BAL", "PAY_0", paste0("BILL_AMT", 1:6), paste0("PAY_AMT", 1:6))
valida <- apply(as.matrix(base[variables_modelo]), 1, function(x) all(is.finite(x)))
d <- base[valida, ]
n_excluidos <- sum(!valida)
stopifnot(all(table(d$cupo) > 5), all(table(d$estado) > 5))
X <- data.frame(
  factura_previa = rowMeans(d[paste0("BILL_AMT", 2:6)]),
  factura_sep = d$BILL_AMT1,
  abono_previo = rowMeans(d[paste0("PAY_AMT", 2:6)]),
  abono_sep = d$PAY_AMT1
)
etiquetas <- c(factura_previa = "Factura media\nabril–agosto",
               factura_sep = "Factura\nseptiembre",
               abono_previo = "Abono medio\nabril–agosto",
               abono_sep = "Abono\nseptiembre")
etiquetas_tabla <- gsub("\n", " ", etiquetas)
transformar <- function(x) {
  out <- x
  out[1:2] <- lapply(x[1:2], function(v) sign(v) * log1p(abs(v)))
  out[3:4] <- lapply(x[3:4], log1p)
  as.matrix(out)
}
L <- transformar(X)
Z <- scale(L)
nivel <- rowMeans(Z)
P <- sweep(Z, 1, nivel, "-")
# Las cuatro columnas centradas suman cero: se usan tres contrastes independientes.
stopifnot(max(abs(rowSums(P))) < 1e-10, qr(P)$rank == 3L)

# División común a los dos análisis; preserva aproximadamente cada cruce de grupos.
# Los cuartiles definen segmentos descriptivos fijos de esta cartera, no un modelo nuevo.
set.seed(20261203)
estratos <- interaction(d$cupo, d$estado, drop = TRUE)
entrena <- sort(unlist(lapply(split(seq_len(nrow(d)), estratos),
                             function(i) sample(i, floor(0.70 * length(i))))))
prueba <- setdiff(seq_len(nrow(d)), entrena)
centro_entrena <- colMeans(L[entrena, , drop = FALSE])
sd_entrena <- apply(L[entrena, , drop = FALSE], 2, sd)
Z_entrena <- scale(L[entrena, ], center = centro_entrena, scale = sd_entrena)
Z_prueba <- scale(L[prueba, ], center = centro_entrena, scale = sd_entrena)
eta <- function(y, grupo) {
  y <- as.matrix(y)
  ajuste <- lm(y ~ grupo)
  total <- sum(scale(y, center = TRUE, scale = FALSE)^2)
  1 - sum(residuals(ajuste)^2) / total
}
extraer <- function(y, grupo) {
  ajuste <- manova(as.matrix(y) ~ grupo)
  w <- summary(ajuste, test = "Wilks")$stats[1, ]
  p <- summary(ajuste, test = "Pillai")$stats[1, ]
  list(ajuste = ajuste, wilks = unname(w["Wilks"]), pillai = unname(p["Pillai"]),
       p = unname(p["Pr(>F)"]), pw = unname(w["Pr(>F)"]),
       F = unname(p["approx F"]), gl1 = unname(p["num Df"]), gl2 = unname(p["den Df"]),
       eta = eta(y, grupo))
}
# M de Box con corrección chi-cuadrado (Morrison, 1976; misma aproximación que biotools).
# Se implementa aquí para no instalar paquetes durante el tejido.
box_m <- function(y, grupo) {
  lista <- split(seq_len(nrow(y)), grupo)
  ns <- lengths(lista); p <- ncol(y); k <- length(lista); N <- sum(ns)
  covs <- lapply(lista, function(i) cov(y[i, , drop = FALSE]))
  stopifnot(all(vapply(covs, function(s) min(eigen(s, symmetric = TRUE)$values) > 0, logical(1))))
  pooled <- Reduce(`+`, Map(function(s, n) (n - 1) * s, covs, ns)) / (N - k)
  ld <- function(s) as.numeric(determinant(s, logarithm = TRUE)$modulus)
  M <- (N - k) * ld(pooled) - sum((ns - 1) * vapply(covs, ld, numeric(1)))
  c1 <- (sum(1 / (ns - 1)) - 1 / (N - k)) * (2 * p^2 + 3 * p - 1) /
    (6 * (p + 1) * (k - 1))
  chi <- M * (1 - c1); gl <- (k - 1) * p * (p + 1) / 2
  list(M = M, chi = chi, gl = gl, p = pchisq(chi, gl, lower.tail = FALSE))
}
# Comprobación adicional de igualdad de medias con covarianzas distintas por grupo.
# Wald asintótico: C compara cada media con la del último grupo; V contiene S_g/n_g.
# Requiere observaciones independientes y tamaños grandes; no es una prueba exacta.
wald_grupos <- function(y, grupo) {
  ids <- split(seq_len(nrow(y)), grupo); p <- ncol(y); k <- length(ids)
  medias <- unlist(lapply(ids, function(i) colMeans(y[i, , drop = FALSE])), use.names = FALSE)
  V <- matrix(0, k * p, k * p)
  for (j in seq_len(k)) {
    pos <- ((j - 1) * p + 1):(j * p)
    V[pos, pos] <- cov(y[ids[[j]], , drop = FALSE]) / length(ids[[j]])
  }
  C <- kronecker(cbind(diag(k - 1), -rep(1, k - 1)), diag(p))
  delta <- C %*% medias
  W <- as.numeric(crossprod(delta, solve(C %*% V %*% t(C), delta)))
  gl <- p * (k - 1)
  list(W = W, gl = gl, p = pchisq(W, gl, lower.tail = FALSE))
}
analizar <- function(grupo) {
  g <- droplevels(grupo)
  a <- extraer(Z, g)
  a$perfil <- extraer(P[, 1:3], g)
  a$eta_perfil <- eta(P, g) # Las cuatro columnas cuentan para describir la variación.
  a$eta_nivel <- eta(nivel, g)
  a$eta_variable <- vapply(seq_len(ncol(Z)), function(j) eta(Z[, j], g), numeric(1))
  a$crudo <- extraer(scale(X), g)
  a$box <- box_m(Z, g)
  a$wald <- wald_grupos(Z, g)
  a$wald_perfil <- wald_grupos(P[, 1:3], g)
  modelo <- MASS::lda(x = Z_entrena, grouping = g[entrena])
  pred <- predict(modelo, Z_prueba)$class
  a$confusion <- table(Real = g[prueba], Asignado = factor(pred, levels = levels(g)))
  a$recall <- diag(a$confusion) / rowSums(a$confusion)
  mayor <- names(which.max(table(g[entrena])))
  a$mayor <- mayor
  a$acierto <- mean(pred == g[prueba])
  a$base <- mean(g[prueba] == mayor)
  a$balanceado <- mean(a$recall)
  a$grupo <- g
  a
}
res <- list(cupo = analizar(d$cupo), estado = analizar(d$estado))
# Holm protege la familia de los dos MANOVA principales; perfiles forman otra familia.
p_holm <- p.adjust(vapply(res, function(a) a$p, numeric(1)), method = "holm")
p_perfil_holm <- p.adjust(vapply(res, function(a) a$perfil$p, numeric(1)), method = "holm")

imprimir_analisis <- function(a, clave, titulo) {
  g <- a$grupo
  colores <- setNames(paleta[seq_along(levels(g))], levels(g))
  cat("\n\n## Promedios: qué cambia\n\n")
  medias <- as.data.frame(X) %>% mutate(Grupo = g) %>%
    group_by(Grupo) %>% summarise(across(everything(), mean), .groups = "drop")
  names(medias)[-1] <- etiquetas_tabla
  tabla(medias, "Promedios en NT$. Un promedio no representa a todos los clientes.", 0)
  largo <- data.frame(Z, Grupo = g, check.names = FALSE) %>%
    pivot_longer(-Grupo, names_to = "Variable", values_to = "Valor") %>%
    group_by(Grupo, Variable) %>% summarise(Media = mean(Valor), .groups = "drop") %>%
    mutate(Variable = factor(Variable, levels = names(etiquetas), labels = etiquetas))
  print(ggplot(largo, aes(Variable, Media, color = Grupo, group = Grupo, shape = Grupo)) +
          geom_hline(yintercept = 0, color = "grey65", linetype = 2) +
          geom_line(linewidth = 0.8) + geom_point(size = 3) +
          scale_color_manual(values = colores) +
          labs(title = paste("Promedios según", titulo),
               subtitle = "Escala transformada y estandarizada · 0 = promedio de toda la muestra",
               x = NULL, y = "Promedio estandarizado") +
          guides(color = guide_legend(nrow = 2), shape = guide_legend(nrow = 2)))
  medias_z <- aggregate(Z, list(Grupo = g), mean)
  rango <- vapply(medias_z[-1], function(x) diff(range(x)), numeric(1))
  j <- which.max(rango)
  valores <- medias_z[[j + 1]]
  cat("\n\n**Qué veo:** la mayor distancia entre promedios aparece en **", etiquetas_tabla[j],
      "**: ", fmt(rango[j], 2), " desviaciones estándar; **", as.character(medias_z$Grupo[which.max(valores)]),
      "** tiene el promedio mayor y **", as.character(medias_z$Grupo[which.min(valores)]), "** el menor. ",
      "**Qué significa:** los grupos tienen distinto volumen relativo en esa medida. ",
      "**Qué decide el banco:** usar el perfil como contexto para el análisis de riesgo, sin enviar o excluir a una persona solo por el promedio de su grupo.\n\n", sep = "")

  cat("\n\n## ¿Hay diferencias y qué tan grandes son?\n\n")
  tabla(data.frame(Prueba = c("Pillai (principal)", "Wilks (referencia)"),
                   `Estadístico` = c(a$pillai, a$wilks),
                   `Valor p` = fp(c(a$p, a$pw)), check.names = FALSE), digits = 4)
  cat("Pillai: F aproximada = **", fmt(a$F, 2), "**, con ", fmt(a$gl1, 0), " y ",
      fmt(a$gl2, 0), " grados de libertad. Valor p de Pillai ajustado por Holm para los dos análisis: **",
      fp(p_holm[clave]), "**.\n\n", sep = "")
  tabla(data.frame(Medida = c("Variación estandarizada entre grupos (%)",
                              "Variación del nivel entre grupos (%)", "Índice 1 − Wilks (escala 0–1)"),
                   Resultado = c(fmt(100 * a$eta, 1), fmt(100 * a$eta_nivel, 1), fmt(1 - a$wilks, 4))),
        "El porcentaje de variación y el índice de Wilks son medidas distintas.")
  efectos <- data.frame(Variable = factor(etiquetas, levels = rev(etiquetas)),
                        Porcentaje = 100 * a$eta_variable)
  print(ggplot(efectos, aes(Porcentaje, Variable)) + geom_col(fill = "#0072B2", width = 0.6) +
          geom_text(aes(label = paste0(fmt(Porcentaje), " %")), hjust = -0.15, size = 4) +
          scale_x_continuous(limits = c(0, max(efectos$Porcentaje) * 1.25),
                             labels = function(x) paste0(fmt(x, 0), " %")) +
          labs(title = "Cuánto varía entre grupos cada medida", subtitle = "El resto varía dentro de los grupos",
               x = "Porcentaje de variación estandarizada entre grupos", y = NULL))
  cat("\n\n**Qué veo:** ", if (p_holm[clave] < .05) "hay evidencia de diferencias conjuntas" else "no hay evidencia suficiente de diferencias conjuntas",
      "; el grupo se asocia con **", fmt(100 * a$eta), " %** de la variación estandarizada. ",
      "El **", fmt(100 * (1 - a$eta)), " %** queda dentro de los grupos. ",
      "**Qué significa:** un valor p pequeño no indica que todos los grupos sean distintos entre sí ni que estén separados. ",
      "**Qué decide el banco:** no convertir una diferencia estadística en una regla de revisión; primero debe contrastarla con los impagos y las omisiones de la sección 8.\n\n", sep = "")

  cat("\n\n## ¿Cambia el nivel o también el perfil?\n\n")
  perfil <- data.frame(P, Grupo = g, check.names = FALSE) %>%
    pivot_longer(-Grupo, names_to = "Variable", values_to = "Valor") %>%
    group_by(Grupo, Variable) %>% summarise(Media = mean(Valor), .groups = "drop") %>%
    mutate(Variable = factor(Variable, levels = names(etiquetas), labels = etiquetas))
  print(ggplot(perfil, aes(Variable, Media, color = Grupo, shape = Grupo, group = Grupo)) +
          geom_hline(yintercept = 0, color = "grey60", linetype = 2) +
          geom_line(linewidth = 0.8) + geom_point(size = 3) + scale_color_manual(values = colores) +
          labs(title = "Perfil: qué destaca dentro de cada cliente",
               subtitle = "Se resta a cada persona su propio nivel; se promedia después por grupo",
               x = NULL, y = "Desvío respecto al nivel propio") +
          guides(color = guide_legend(nrow = 2), shape = guide_legend(nrow = 2)))
  tabla(data.frame(`Pillai del perfil` = a$perfil$pillai,
                   `p ajustado del perfil` = fp(p_perfil_holm[clave]),
                   `Variación del perfil entre grupos (%)` = 100 * a$eta_perfil,
                   `1 − Wilks del perfil` = 1 - a$perfil$wilks, check.names = FALSE), digits = 4)
  medias_p <- aggregate(P, list(Grupo = g), mean)
  rango_p <- vapply(medias_p[-1], function(x) diff(range(x)), numeric(1))
  jp <- which.max(rango_p)
  vp <- medias_p[[jp + 1]]
  cat("**Qué veo:** ", if (p_perfil_holm[clave] < .05) "también cambia el perfil" else "no se detecta una diferencia de perfil",
      "; el **", fmt(100 * a$eta_perfil), " %** de su variación está entre grupos. ",
      "El mayor contraste del perfil está en **", etiquetas_tabla[jp], "**: ",
      fmt(max(vp), 2), " en ", as.character(medias_p$Grupo[which.max(vp)]), " y ",
      fmt(min(vp), 2), " en ", as.character(medias_p$Grupo[which.min(vp)]), ". ",
      "**Qué significa:** se comparan pesos relativos de facturación y abonos, no una tasa de pago. ",
      "**Qué decide el banco:** distinguir el volumen general de la composición de cada cliente; ",
      "estos porcentajes tienen denominadores distintos y no se suman.\n\n", sep = "")

  cat("\n\n## ¿Separa a las personas?\n\n")
  cat("Se ajusta un clasificador lineal (LDA) con **", fmt(length(entrena), 0),
      " clientes** y se evalúa en **", fmt(length(prueba), 0), " distintos**, reservados desde el inicio. ",
      "La estandarización del clasificador se aprende solo con el conjunto de ajuste. ",
      "Se intenta reconocer el grupo, **no predecir impago**.\n\n", sep = "")
  tabla(data.frame(Regla = c("LDA con las cuatro medidas", paste0("Decir siempre: ", a$mayor)),
                   `Acierto en prueba (%)` = 100 * c(a$acierto, a$base), check.names = FALSE))
  conf <- as.data.frame(prop.table(a$confusion, 1))
  names(conf)[3] <- "Proporcion"
  conf$Etiqueta <- paste0(fmt(100 * conf$Proporcion, 1), " %")
  print(ggplot(conf, aes(Asignado, Real, fill = Proporcion)) +
          geom_tile(color = "white", linewidth = 1) +
          geom_text(aes(label = Etiqueta, color = Proporcion > .55), size = 4) +
          scale_color_manual(values = c("FALSE" = "#243447", "TRUE" = "white"), guide = "none") +
          scale_fill_gradient(low = "#f1f6fa", high = "#005487", limits = c(0, 1), guide = "none") +
          scale_x_discrete(labels = envolver) + scale_y_discrete(labels = envolver, limits = rev(levels(g))) +
          labs(title = "Dónde acierta y dónde se confunde",
               subtitle = "Cada fila suma 100 % · los aciertos están donde coinciden los nombres",
               x = "Grupo asignado por LDA", y = "Grupo real"))
  tabla(data.frame(Grupo = levels(g), `Clientes en prueba` = as.integer(rowSums(a$confusion)),
                   `Acierto dentro del grupo (%)` = 100 * a$recall, check.names = FALSE))
  cat("**Qué veo:** LDA acierta **", fmt(100 * a$acierto), " %**, frente a **", fmt(100 * a$base),
      " %** de la regla mayoritaria: una diferencia de **", fmt(100 * (a$acierto - a$base)),
      " puntos porcentuales**. El promedio de aciertos dando el mismo peso a cada grupo es **",
      fmt(100 * a$balanceado), " %** (la regla mayoritaria tendría ", fmt(100 / nlevels(g)),
      " %). **Qué significa:** la separación debe evaluarse también en los grupos pequeños. ",
      "**Qué decide el banco:** consultar el estado de pago registrado al priorizar la revisión; estos aciertos no indican qué tan bien se predice el impago.\n\n", sep = "")
  peor <- which.min(a$recall)
  cat("El grupo más difícil es **", names(a$recall)[peor], "**: solo se reconoce correctamente al **",
      fmt(100 * a$recall[peor]), " %** de sus clientes.\n\n", sep = "")
  print(ggplot(data.frame(Nivel = nivel, Grupo = g), aes(Nivel, color = Grupo, fill = Grupo)) +
          geom_density(alpha = 0.10, linewidth = 0.9) + scale_color_manual(values = colores) +
          scale_fill_manual(values = colores) +
          labs(title = "Los grupos comparten muchos niveles de actividad",
               subtitle = "Las curvas muestran distribuciones completas; cada una tiene área 1",
               x = "Nivel relativo de facturación y abonos (no es riesgo)", y = "Densidad") +
          guides(color = guide_legend(nrow = 2), fill = guide_legend(nrow = 2)))
  cat("\n\nLas zonas donde se superponen las curvas muestran niveles compartidos por varios grupos. ",
      "Este dibujo resume una dimensión; la evaluación LDA anterior usa las cuatro.\n\n")
}
impago <- d[["default payment next month"]] == 1
reglas <- list(`Cupo bajo` = d$cupo == "Bajo", `2+ meses de atraso` = d$PAY_0 >= 2)
evaluar_regla <- function(sel, nombre) {
  ok <- !is.na(impago) & !is.na(sel)
  s <- sel[ok]; y <- impago[ok]
  data.frame(Regla = nombre, Evaluables = sum(ok), Seleccionados = sum(s),
             `Seleccionados con impago` = sum(s & y),
             `Seleccionados sin impago` = sum(s & !y),
             `Impagos fuera de revisión` = sum(!s & y),
             `Impagos capturados (%)` = 100 * sum(s & y) / sum(y),
             `Impago entre seleccionados (%)` = 100 * mean(y[s]), check.names = FALSE)
}
decision <- bind_rows(Map(evaluar_regla, reglas, names(reglas)))
tasas_estado <- data.frame(Estado = d$estado, Impago = impago) %>%
  filter(!is.na(Impago)) %>% group_by(Estado) %>%
  summarise(Clientes = n(), Impagos = sum(Impago),
            `Impago observado (%)` = 100 * mean(Impago), .groups = "drop")
un_mes <- tasas_estado[tasas_estado$Estado == "1 mes de atraso", ]
revision_atraso <- evaluar_regla(d$PAY_0 >= 1, "Al menos 1 mes de atraso")
list(d=d, X=X, Z=Z, P=P, nivel=nivel, res=res, decision=decision, tasas_estado=tasas_estado, revision_atraso=revision_atraso, cortes=cortes, entrena=entrena, prueba=prueba, p_holm=p_holm)
})
