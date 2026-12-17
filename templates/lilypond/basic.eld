;; -*- mode: lisp-data; -*-

fundamental-mode

(ly-version
 "\\version \"2.24.3\"")

(ly-header
 "\\header {" n
 "  title = \"" p "\"" n
 "  composer = \"" p "\"" n
 "}" n)

(ly-relative
 "\\relative " (p "c'") " {" n
 "  " q n
 "}" n)

(ly-score
 "\\score {" n
 "  \\relative c' {" n
 "    " q n
 "  }" n
 "  \\layout { }" n
 "}" n)
