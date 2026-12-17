lilypond-mode lilypond-ts-mode

(ly-version
 "\\version \"2.24.3\"" n)

(ly-header
 "\\header {" n
 "  title = \"" p "\"" n
 "  composer = \"" p "\"" n
 "}" n)

(ly-relative
 "\\relative c' {" n
 "  " p n
 "}" n)

(ly-score
 "\\score {" n
 "  \\new Staff {" n
 "    " p n
 "  }" n
 "  \\layout { }" n
 "}" n)

(ly-lyrics
 "\\lyricmode {" n
 "  " p n
 "}" n)

(ly-key
 "\\key " p " \\major")

(ly-time
 "\\time " p)

(ly-break
 "\\break" n)

(ly-cadenza
 "\\cadenzaOn" n)
