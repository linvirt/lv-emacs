;; -*- mode: lisp-data; -*-

fundamental-mode

(ly-liedboek
 "\\version \"2.24.3\"" n
 "\\language \"nederlands\"" n
 n
 "\\include \"includes/liedboek-layout.ily\"" n
 "\\include \"includes/liedboek-muziek.ily\"" n
 n
 "\\header {" n
 "  title = \"" (p "Titel: ") "\"" n
 "  tagline = ##f" n
 "}" n
 n
 "melodie = \\relative c' {" n
 "  \\key g \\major" n
 "  \\liedboekStart" n
 n
 "  " p n
 "  \\liedboekEinde" n
 "}" n
 n
 "tekst = \\lyricmode {" n
 "  \\set stanza = \"1\"" n
 n
 "  " p n
 "}" n
 n
 "\\score {" n
 "  <<" n
 "    \\new Staff {" n
 "      \\melodie" n
 "    }" n
 "    \\addlyrics {" n
 "      \\tekst" n
 "    }" n
 "  >>" n
 "}" n)
