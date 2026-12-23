\paper {
  indent = 0\mm
  ragged-right = ##f

  system-system-spacing.basic-distance = #20

  markup-system-spacing =
    #'((basic-distance . 14)
       (minimum-distance . 10)
       (padding . 3)
       (stretchability . 5))
}

\layout {
  \context {
    \Score
    autoBeaming = ##f
  }

  \context {
    \Lyrics
    \override LyricText.font-size = #-1
    \override VerticalAxisGroup.nonstaff-relatedstaff-spacing.padding = #2
  }
}
