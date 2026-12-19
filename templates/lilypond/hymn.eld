;; -*- mode: lisp-data; -*-

fundamental-mode

(ly-hymn
 "\\version \"2.24.3\"" n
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
