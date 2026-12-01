library(animation)
library(ggplot2)
library(matrixStats)

dane <- read.csv("daily_ice_edge.csv")

# --- Konwersja dat (angielskie nazwy miesięcy, np. 26-Oct-1978) ---
Sys.setlocale("LC_TIME", "C")
dane[,1] <- as.Date(trimws(as.character(dane[,1])), format = "%d-%b-%Y")
if (anyNA(dane[,1])) stop("Nie wszystkie daty zostały rozpoznane")

# --- Odtworzenie brakujących dni jako wierszy z NA ---
dane <- dane[order(dane[,1]), ]
pelne_daty <- seq(min(dane[,1]), max(dane[,1]), by = "day")
dane <- dane[match(pelne_daty, dane[,1]), ]   # brakujące daty -> wiersze z NA
dane[,1] <- pelne_daty
rownames(dane) <- NULL

rozmiar_danych <- dim(dane)
liczba_wierszy <- rozmiar_danych[1]
liczba_kolumn <- rozmiar_danych[2]
liczba_kolumn <- liczba_kolumn-1

dane_bezdat <- as.matrix(dane[1:liczba_wierszy,2:liczba_kolumn])

# Uzupełnianie brakujących danych średnią z poprzedniego i następnego dnia
for (j in 1:ncol(dane_bezdat)) {
  for (i in 1:nrow(dane_bezdat)) {
    if (is.na(dane_bezdat[i, j])) {
      
      poprzedni <- if (i > 1) dane_bezdat[i-1, j] else NA
      
      nastepny <- NA
      if (i < nrow(dane_bezdat)) {
        nastepne <- which(!is.na(dane_bezdat[(i+1):nrow(dane_bezdat), j]))
        if (length(nastepne) > 0) {
          nastepny <- dane_bezdat[i + nastepne[1], j]
        }
      }
      
      if (!is.na(poprzedni) && !is.na(nastepny)) {
        dane_bezdat[i, j] <- (poprzedni + nastepny) / 2
      } else if (is.na(poprzedni) && !is.na(nastepny)) {
        dane_bezdat[i, j] <- nastepny
      } else if (!is.na(poprzedni) && is.na(nastepny)) {
        dane_bezdat[i, j] <- poprzedni
      }
    }
  }
}

granica_lodu_min <- colMins(dane_bezdat)

katy <- c(0:359)

granica_lodu_min_dataframe <- data.frame(lon = katy, lat = granica_lodu_min)

ggplot(granica_lodu_min_dataframe, aes(x=lon,y=lat, col='Minimalny zasieg')) + 
  geom_path() + 
  coord_polar() + 
  labs(x='', y='', title='Minimalny zasieg lodu') +
  theme(plot.title = element_text(hjust = 0.5)) +
  scale_x_continuous(breaks = seq(0, 360, 45), labels = c("0°", "45°", "90°", "135°", "180°", "225°", "270°", "315°", "360°")) +
  ylim(-90,-60)

liczba_wierszy <- 500

saveGIF({
  
  i <- 1
  
  prog_bar <- txtProgressBar(min=0,max=liczba_wierszy,style=3)
  stepi <- 0
  id_daty <- 1
  while ( i <= liczba_wierszy) {
    
    granica_lodu <- data.frame(lon = katy, lat = dane_bezdat[i,])
    
    long <- cos( 2 * pi * granica_lodu$lon / 360 )
    latt <- sin( 2 * pi * granica_lodu$lat / 180 )
    
    lm <- lm(granica_lodu$lat~long+latt)
    predict <- predict(lm, newdata = data.frame(granica_lodu$lon))
    granica_lodu$predict <- predict
    granica_lodu_mat <- data.frame(lon = katy, lat = predict)
    
    x <- ggplot(granica_lodu, aes(x=lon,y=lat, col="Rzeczywisty zasieg")) +
      geom_path() + 
      geom_line(data = granica_lodu_mat, aes(x=lon,y=lat,col="Model matematyczny zasieg")) +
      geom_line(data = granica_lodu_min_dataframe, aes(x=lon,y=lat, col="Minimalny zasieg")) +
      coord_polar() +
      labs(x='', y='', title='Minimalny zasieg lodu') +
      scale_x_continuous(breaks = seq(0, 360, 45), labels = c("0°", "45°", "90°", "135°", "180°", "225°", "270°", "315°", "360°")) +
      ylim(-90,-45) +
      ggtitle(as.character(dane[id_daty,1])) +
      labs(color='Wykresy:') 
    print(x)
    i = i+1
    id_daty = id_daty+1
    
    stepi <- stepi+1
    setTxtProgressBar( prog_bar, stepi)
  }
}, interval = 0.01)
