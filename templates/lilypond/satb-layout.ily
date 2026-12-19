\paper {
  #(set-paper-size "a4")

  top-margin = 15\mm
  bottom-margin = 15\mm
  left-margin = 20\mm
  right-margin = 20\mm

  indent = 15\mm
  short-indent = 8\mm

  ragged-right = ##f
  ragged-bottom = ##f

  system-system-spacing.basic-distance = #18
  system-system-spacing.minimum-distance = #14
  system-system-spacing.padding = #3
  system-system-spacing.stretchability = #20

  markup-system-spacing.basic-distance = #12
  score-markup-spacing.basic-distance = #14
}

\layout {
  \context {
    \Score
    autoBeaming = ##f
  }

  \context {
    \Lyrics
    \override LyricText.font-size = #1
    \override LyricHyphen.minimum-distance = #1
  }
}
