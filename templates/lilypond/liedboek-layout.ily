\paper {
  indent = 0\mm
  ragged-right = ##f

  system-system-spacing.basic-distance = #20
}

\layout {
  \context {
    \Score
    autoBeaming = ##f
  }

  \context {
    \Staff
    \override TimeSignature.denominator-style = #'note
  }

  \context {
    \Lyrics
    \override LyricText.font-size = #3
    \override LyricHyphen.minimum-distance = #1
  }
}
