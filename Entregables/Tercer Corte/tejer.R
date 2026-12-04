# Desde la raíz del repositorio:
# Rscript "Entregables/Tercer Corte/tejer.R"
buscar <- function(p=getwd()) {
  repeat {
    if(file.exists(file.path(p,"DATASET","datos_credit.csv"))) return(p)
    q<-dirname(p); if(identical(q,p)) stop("No se encuentra DATASET."); p<-q
  }
}
raiz <- buscar(normalizePath(getwd(),winslash="/"))
if (!requireNamespace("rmarkdown",quietly=TRUE)) stop("Falta rmarkdown.")
# Ruta habitual de Pandoc incluido en RStudio para Windows, si no está en PATH.
if (!rmarkdown::pandoc_available()) {
  candidato <- "C:/Program Files/RStudio/resources/app/bin/quarto/bin/tools"
  if(file.exists(file.path(candidato,"pandoc.exe"))) Sys.setenv(RSTUDIO_PANDOC=candidato)
}
if (!rmarkdown::pandoc_available()) stop("Instale Pandoc o configure RSTUDIO_PANDOC.")
rmarkdown::render(file.path(raiz,"Entregables","Tercer Corte","Informe_Final.Rmd"),
                  encoding="UTF-8", envir=new.env(parent=globalenv()), quiet=FALSE)
