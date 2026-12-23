;; -*- mode: lisp-data; -*-

lilypond-mode lilypond-ts-mode lv-lilypond-ts-mode

(ly-version
 "\\version \"2.26.0\"" n)

(ly-header
 "\\header {" n
 " title = \"" p "\"" n
 " composer = \"" p "\"" n
 "}" n)

(ly-relative
 "\\relative c' {" n
 " " p n
 "}" n)

(ly-score
 "\\score {" n
 " \\new Staff {" n
 " " p n
 " }" n
 " \\layout { }" n
 "}" n)

(ly-lyrics
 "\\lyricmode {" n
 " " p n
 "}" n)

(ly-key
 "\\key " p " \\major")

(ly-time
 "\\time " p)

(ly-break
 "\\break" n)

(ly-cadenza
 "\\cadenzaOn" n)


;; --- SATB: standard meter, bar lines and tempo ---

(ly-satb
 "\\version \"2.26.0\"" n
 "\\language \"english\"" n n

 "\\include \"includes/satb-layout.ily\"" n n

 "\\header {" n
 "  title = \"" (p "Title") "\"" n
 "  composer = \"" (p "Composer") "\"" n
 "  tagline = ##f" n
 "}" n n

 "global = {" n
 "  \\key " (p "g") " \\major" n
 "  \\time " (p "4/4") n
 "  \\tempo 4 = " (p "80") n
 "}" n n

 "soprano = \\relative c'' {" n
 "  \\global" n
 "  " (p "c4 d e f") n
 "}" n n

 "alto = \\relative g' {" n
 "  \\global" n
 "  " (p "g4 a b c") n
 "}" n n

 "tenor = \\relative c' {" n
 "  \\global" n
 "  " (p "c4 d e f") n
 "}" n n

 "bass = \\relative c {" n
 "  \\global" n
 "  " (p "c4 d e f") n
 "}" n n

 "sopranoLyrics = \\lyricmode {" n
 "  " (p "La la la la") n
 "}" n n

 "altoLyrics = \\lyricmode {" n
 "  " (p "La la la la") n
 "}" n n

 "tenorLyrics = \\lyricmode {" n
 "  " (p "La la la la") n
 "}" n n

 "bassLyrics = \\lyricmode {" n
 "  " (p "La la la la") n
 "}" n n

 "\\score {" n
 "  \\new ChoirStaff <<" n

 "    \\new Staff = \"soprano\" \\with {" n
 "      instrumentName = \"Soprano\"" n
 "      shortInstrumentName = \"S\"" n
 "    } {" n
 "      \\new Voice = \"sopranoVoice\" {" n
 "        \\clef treble" n
 "        \\soprano" n
 "      }" n
 "    }" n
 "    \\new Lyrics \\lyricsto \"sopranoVoice\" {" n
 "      \\sopranoLyrics" n
 "    }" n

 "    \\new Staff = \"alto\" \\with {" n
 "      instrumentName = \"Alto\"" n
 "      shortInstrumentName = \"A\"" n
 "    } {" n
 "      \\new Voice = \"altoVoice\" {" n
 "        \\clef treble" n
 "        \\alto" n
 "      }" n
 "    }" n
 "    \\new Lyrics \\lyricsto \"altoVoice\" {" n
 "      \\altoLyrics" n
 "    }" n

 "    \\new Staff = \"tenor\" \\with {" n
 "      instrumentName = \"Tenor\"" n
 "      shortInstrumentName = \"T\"" n
 "    } {" n
 "      \\new Voice = \"tenorVoice\" {" n
 "        \\clef \"treble_8\"" n
 "        \\tenor" n
 "      }" n
 "    }" n
 "    \\new Lyrics \\lyricsto \"tenorVoice\" {" n
 "      \\tenorLyrics" n
 "    }" n

 "    \\new Staff = \"bass\" \\with {" n
 "      instrumentName = \"Bass\"" n
 "      shortInstrumentName = \"B\"" n
 "    } {" n
 "      \\new Voice = \"bassVoice\" {" n
 "        \\clef bass" n
 "        \\bass" n
 "      }" n
 "    }" n
 "    \\new Lyrics \\lyricsto \"bassVoice\" {" n
 "      \\bassLyrics" n
 "    }" n

 "  >>" n
 "  \\layout { }" n
 "}" n)


;; --- SATB: free rhythm, no automatic bar lines ---

(ly-satb-free
 "\\version \"2.26.0\"" n
 "\\language \"english\"" n n

 "\\include \"includes/satb-layout.ily\"" n
 "\\include \"includes/free-rhythm.ily\"" n n

 "\\header {" n
 "  title = \"" (p "Title") "\"" n
 "  composer = \"" (p "Composer") "\"" n
 "  tagline = ##f" n
 "}" n n

 "global = {" n
 "  \\key " (p "g") " \\major" n
 "  \\freeRhythmStart" n
 "}" n n

 "soprano = \\relative c'' {" n
 "  \\global" n
 "  " (p "c4 d e f") n
 "  \\freeRhythmEnd" n
 "}" n n

 "alto = \\relative g' {" n
 "  \\global" n
 "  " (p "g4 a b c") n
 "  \\freeRhythmEnd" n
 "}" n n

 "tenor = \\relative c' {" n
 "  \\global" n
 "  " (p "c4 d e f") n
 "  \\freeRhythmEnd" n
 "}" n n

 "bass = \\relative c {" n
 "  \\global" n
 "  " (p "c4 d e f") n
 "  \\freeRhythmEnd" n
 "}" n n

 "sopranoLyrics = \\lyricmode {" n
 "  " (p "La la la la") n
 "}" n n

 "altoLyrics = \\lyricmode {" n
 "  " (p "La la la la") n
 "}" n n

 "tenorLyrics = \\lyricmode {" n
 "  " (p "La la la la") n
 "}" n n

 "bassLyrics = \\lyricmode {" n
 "  " (p "La la la la") n
 "}" n n

 "\\score {" n
 "  \\new ChoirStaff <<" n

 "    \\new Staff = \"soprano\" \\with {" n
 "      instrumentName = \"Soprano\"" n
 "      shortInstrumentName = \"S\"" n
 "    } {" n
 "      \\new Voice = \"sopranoVoice\" {" n
 "        \\clef treble" n
 "        \\soprano" n
 "      }" n
 "    }" n
 "    \\new Lyrics \\lyricsto \"sopranoVoice\" {" n
 "      \\sopranoLyrics" n
 "    }" n

 "    \\new Staff = \"alto\" \\with {" n
 "      instrumentName = \"Alto\"" n
 "      shortInstrumentName = \"A\"" n
 "    } {" n
 "      \\new Voice = \"altoVoice\" {" n
 "        \\clef treble" n
 "        \\alto" n
 "      }" n
 "    }" n
 "    \\new Lyrics \\lyricsto \"altoVoice\" {" n
 "      \\altoLyrics" n
 "    }" n

 "    \\new Staff = \"tenor\" \\with {" n
 "      instrumentName = \"Tenor\"" n
 "      shortInstrumentName = \"T\"" n
 "    } {" n
 "      \\new Voice = \"tenorVoice\" {" n
 "        \\clef \"treble_8\"" n
 "        \\tenor" n
 "      }" n
 "    }" n
 "    \\new Lyrics \\lyricsto \"tenorVoice\" {" n
 "      \\tenorLyrics" n
 "    }" n

 "    \\new Staff = \"bass\" \\with {" n
 "      instrumentName = \"Bass\"" n
 "      shortInstrumentName = \"B\"" n
 "    } {" n
 "      \\new Voice = \"bassVoice\" {" n
 "        \\clef bass" n
 "        \\bass" n
 "      }" n
 "    }" n
 "    \\new Lyrics \\lyricsto \"bassVoice\" {" n
 "      \\bassLyrics" n
 "    }" n

 "  >>" n
 "  \\layout {" n
 "    \\context {" n
 "      \\Staff" n
 "      \\override TimeSignature.denominator-style = #'note" n
 "    }" n
 "  }" n
 "}" n)

;; --- SATB: compact two-staff score with additional verses ---

(ly-satb-compact
 "\\version \"2.26.0\"" n
 "\\language \"english\"" n n

 "\\include \"includes/satb-compact-layout.ily\"" n n

 "\\header {" n
 " title = \"" (p "Title") "\"" n
 " composer = \"" (p "Composer") "\"" n
 " tagline = ##f" n
 "}" n n

 "global = {" n
 " \\key " (p "g") " \\major" n
 " \\time " (p "4/4") n
 " \\tempo 4 = " (p "80") n
 "}" n n

 "soprano = \\relative c'' {" n
 " \\global" n
 " " (p "c4 d e f") n
 " \\bar \"|.\"" n
 "}" n n

 "alto = \\relative g' {" n
 " \\global" n
 " " (p "g4 a b c") n
 "}" n n

 "tenor = \\relative c' {" n
 " \\global" n
 " " (p "c4 d e f") n
 "}" n n

 "bass = \\relative c {" n
 " \\global" n
 " " (p "c4 d e f") n
 "}" n n

 "sopranoLyrics = \\lyricmode {" n
 " \\set stanza = \"1.\"" n
 " " (p "La la la la") n
 "}" n n

 "\\score {" n
 " \\new ChoirStaff <<" n

 " \\new Staff = \"upper\" \\with {" n
 " instrumentName = \"S/A\"" n
 " shortInstrumentName = \"S/A\"" n
 " } <<" n
 " \\clef treble" n

 " \\new Voice = \"sopranoVoice\" {" n
 " \\voiceOne" n
 " \\soprano" n
 " }" n

 " \\new Voice = \"altoVoice\" {" n
 " \\voiceTwo" n
 " \\alto" n
 " }" n
 " >>" n

 " \\new Lyrics \\with {" n
 " alignBelowContext = \"upper\"" n
 " } \\lyricsto \"sopranoVoice\" {" n
 " \\sopranoLyrics" n
 " }" n

 " \\new Staff = \"lower\" \\with {" n
 " instrumentName = \"T/B\"" n
 " shortInstrumentName = \"T/B\"" n
 " } <<" n
 " \\clef bass" n

 " \\new Voice = \"tenorVoice\" {" n
 " \\voiceOne" n
 " \\tenor" n
 " }" n

 " \\new Voice = \"bassVoice\" {" n
 " \\voiceTwo" n
 " \\bass" n
 " }" n
 " >>" n

 " >>" n
 " \\layout { }" n
 "}" n n

 "%% Additional verses below the score" n
 "\\markup {" n
 " \\vspace #2" n
 " \\fill-line {" n
 " \\null" n
 " \\column {" n

 " \\line {" n
 " \\bold \"2.\"" n
 " \\hspace #1" n
 " \"" (p "Second verse, first line") "\"" n
 " }" n

 " \\line {" n
 " \\hspace #3" n
 " \"" (p "Second verse, second line") "\"" n
 " }" n

 " \\vspace #1" n

 " \\line {" n
 " \\bold \"3.\"" n
 " \\hspace #1" n
 " \"" (p "Third verse, first line") "\"" n
 " }" n

 " \\line {" n
 " \\hspace #3" n
 " \"" (p "Third verse, second line") "\"" n
 " }" n

 " }" n
 " \\null" n
 " }" n
 "}" n)
