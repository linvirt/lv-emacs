;; -*- mode: lisp-data; -*-

fundamental-mode

(ly-hymn
 "\\version \"2.26.0\"" n
 "\\language \"english\"" n n

 "\\include \"includes/fragment-layout.ily\"" n
 "\\include \"includes/free-rhythm.ily\"" n n

 "\\header {" n
 "  title = \"" (p "Title") "\"" n
 "  tagline = ##f" n
 "}" n n

 "melody = \\relative c' {" n
 "  \\key g \\major" n
 "  \\freeRhythmStart" n n
 "  " (p "c4 d e f") n
 "  \\freeRhythmEnd" n
 "}" n n

 "hymnlyrics = \\lyricmode {" n
 "  \\set stanza = \"1\"" n n
 "  " (p "La la la la") n
 "}" n n

 "\\score {" n
 "  <<" n
 "    \\new Staff {" n
 "      \\melody" n
 "    }" n
 "    \\addlyrics {" n
 "      \\hymnlyrics" n
 "    }" n
 "  >>" n
 "  \\layout {" n
 "    \\context {" n
 "      \\Staff" n
 "      \\override TimeSignature.denominator-style = #'note" n
 "    }" n
 "  }" n
 "}" n)

;; --- Hymn fragment: standard meter and bar lines ---

(ly-hymn-metered
 "\\version \"2.24.3\"" n
 "\\language \"english\"" n n

 "\\include \"includes/fragment-layout.ily\"" n n

 "\\header {" n
 " title = \"" (p "Title") "\"" n
 " composer = \"" (p "Composer") "\"" n
 " tagline = ##f" n
 "}" n n

 "global = {" n
 " \\key " (p "g") " \\major" n
 " \\time " (p "4/4") n
 "}" n n

 "hymnMusic = \\relative c' {" n
 " \\global" n
 " " (p "c4 d e f |") n
 " " (p "g4 a b c |") n
 " \\bar \"|.\"" n
 "}" n n

 "hymnlyrics = \\lyricmode {" n
 " \\set stanza = \"1.\"" n
 " " (p "La la la la la la la la") n
 "}" n n

 "\\score {" n
 " \\new Staff <<" n
 " \\new Voice = \"hymnVoice\" {" n
 " \\clef treble" n
 " \\hymnMusic" n
 " }" n
 " \\new Lyrics \\lyricsto \"hymnVoice\" {" n
 " \\hymnlyrics" n
 " }" n
 " >>" n
 " \\layout { }" n
 "}")


