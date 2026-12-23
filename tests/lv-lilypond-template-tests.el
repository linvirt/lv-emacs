;;; lv-lilypond-template-tests.el --- Tests for LilyPond Tempel templates -*- lexical-binding: t; -*-

;;; Commentary:
;; Regression tests for LilyPond Tempel templates.
;; Tests template structure without running LilyPond.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'subr-x)

(defvar lv-lilypond-template-test-directory
  (expand-file-name "templates/lilypond" user-emacs-directory)
  "Directory containing the LilyPond Tempel template files.")

(defun lv-lilypond-template-test--read (file name)
  "Read template NAME from Tempel FILE."
  (let ((path (expand-file-name
               file lv-lilypond-template-test-directory)))
    (unless (file-readable-p path)
      (error "Template file not readable: %s" path))
    (with-temp-buffer
      (insert-file-contents path)
      (goto-char (point-min))
      (catch 'found
        (while (not (eobp))
          (condition-case nil
              (let ((form (read (current-buffer))))
                (when (and (consp form)
                           (eq (car form) name))
                  (throw 'found form)))
            (end-of-file (goto-char (point-max)))))
        (error "Template %s not found in %s" name file)))))

(defun lv-lilypond-template-test--text (form)
  "Concatenate literal strings from template FORM."
  (mapconcat #'identity
             (cl-remove-if-not #'stringp (cdr form))
             "\n"))

(defun lv-lilypond-template-test--contains (text pattern)
  "Assert that TEXT contains literal PATTERN."
  (should (string-search pattern text)))

(defun lv-lilypond-template-test--count (text pattern)
  "Count non-overlapping literal occurrences of PATTERN in TEXT."
  (let ((start 0)
        (count 0))
    (while (setq start (string-search pattern text start))
      (setq count (1+ count)
            start (+ start (length pattern))))
    count))

;;; Hymn tests

(ert-deftest lv-lilypond-template-test-hymn-includes ()
  "Check hymn template include paths and free-rhythm helpers."
  (let ((text (lv-lilypond-template-test--text
               (lv-lilypond-template-test--read
                "hymn.eld" 'ly-hymn))))
    (lv-lilypond-template-test--contains
     text "includes/fragment-layout.ily")
    (lv-lilypond-template-test--contains
     text "includes/free-rhythm.ily")
    (lv-lilypond-template-test--contains
     text "\\freeRhythmStart")
    (lv-lilypond-template-test--contains
     text "\\freeRhythmEnd")))

(ert-deftest lv-lilypond-template-test-hymn-lyrics ()
  "Check hymn lyrics and example placeholders."
  (let* ((form (lv-lilypond-template-test--read
                "hymn.eld" 'ly-hymn))
         (text (lv-lilypond-template-test--text form)))
    (lv-lilypond-template-test--contains
     text "hymnlyrics = \\lyricmode")
    (lv-lilypond-template-test--contains
     text "\\hymnlyrics")
    (should-not
     (string-match-p "\\(?:^\\|\n\\)lyrics = " text))
    (should (member '(p "c4 d e f") form))
    (should (member '(p "La la la la") form))))

;;; SATB tests

(ert-deftest lv-lilypond-template-test-satb-standard ()
  "Check standard SATB meter, tempo, and layout."
  (let ((text (lv-lilypond-template-test--text
               (lv-lilypond-template-test--read
                "lilypond.eld" 'ly-satb))))
    (lv-lilypond-template-test--contains
     text "includes/satb-layout.ily")
    (lv-lilypond-template-test--contains
     text "\\tempo 4 = ")
    (lv-lilypond-template-test--contains
     text "\\time ")
    (should-not (string-search "\\freeRhythmStart" text))
    (should-not (string-search "\\cadenzaOn" text))))

(ert-deftest lv-lilypond-template-test-satb-free ()
  "Check free-rhythm SATB helpers and special time signature."
  (let ((text (lv-lilypond-template-test--text
               (lv-lilypond-template-test--read
                "lilypond.eld" 'ly-satb-free))))
    (lv-lilypond-template-test--contains
     text "includes/satb-layout.ily")
    (lv-lilypond-template-test--contains
     text "includes/free-rhythm.ily")
    (lv-lilypond-template-test--contains
     text "\\freeRhythmStart")
    (lv-lilypond-template-test--contains
     text "\\freeRhythmEnd")
    (lv-lilypond-template-test--contains
     text "TimeSignature.denominator-style")))

(ert-deftest lv-lilypond-template-test-satb-voices ()
  "Check four named voices in both standard SATB templates."
  (dolist (name '(ly-satb ly-satb-free))
    (let ((text (lv-lilypond-template-test--text
                 (lv-lilypond-template-test--read
                  "lilypond.eld" name))))
      (dolist (voice '("soprano" "alto" "tenor" "bass"))
        (lv-lilypond-template-test--contains
         text (format "%s = \\relative" voice))
        (lv-lilypond-template-test--contains
         text (format "Voice = \"%sVoice\"" voice)))
      (lv-lilypond-template-test--contains
       text "\\new ChoirStaff")
      (lv-lilypond-template-test--contains
       text "\\clef \"treble_8\""))))

(ert-deftest lv-lilypond-template-test-satb-lyrics ()
  "Check lyric definitions and voice associations."
  (dolist (name '(ly-satb ly-satb-free))
    (let* ((form (lv-lilypond-template-test--read
                  "lilypond.eld" name))
           (text (lv-lilypond-template-test--text form)))
      (dolist (voice '("soprano" "alto" "tenor" "bass"))
        (lv-lilypond-template-test--contains
         text (format "%sLyrics = \\lyricmode" voice))
        (lv-lilypond-template-test--contains
         text (format "\\lyricsto \"%sVoice\"" voice))
        (lv-lilypond-template-test--contains
         text (format "\\%sLyrics" voice)))
      (should (= 4
                 (cl-count '(p "La la la la")
                           form :test #'equal))))))

;;; Compact SATB tests

(ert-deftest lv-lilypond-template-test-satb-compact ()
  "Check compact SATB staves, voices, lyrics, and additional verses."
  (let* ((form (lv-lilypond-template-test--read
                "lilypond.eld" 'ly-satb-compact))
         (text (lv-lilypond-template-test--text form)))

    ;; Correct layout and standard meter.
    (lv-lilypond-template-test--contains
     text "includes/satb-compact-layout.ily")
    (lv-lilypond-template-test--contains
     text "\\new ChoirStaff")
    (lv-lilypond-template-test--contains
     text "\\time ")
    (lv-lilypond-template-test--contains
     text "\\tempo 4 = ")

    ;; Exactly two staves.
    (should (= 2
               (lv-lilypond-template-test--count
                text "\\new Staff =")))

    ;; Upper and lower staff.
    (lv-lilypond-template-test--contains
     text "\\new Staff = \"upper\"")
    (lv-lilypond-template-test--contains
     text "\\new Staff = \"lower\"")

    ;; Staff labels and clefs.
    (lv-lilypond-template-test--contains
     text "instrumentName = \"S/A\"")
    (lv-lilypond-template-test--contains
     text "instrumentName = \"T/B\"")
    (lv-lilypond-template-test--contains
     text "\\clef treble")
    (lv-lilypond-template-test--contains
     text "\\clef bass")

    ;; Four music definitions and four named voices.
    (dolist (voice '("soprano" "alto" "tenor" "bass"))
      (lv-lilypond-template-test--contains
       text (format "%s = \\relative" voice))
      (lv-lilypond-template-test--contains
       text (format "\\new Voice = \"%sVoice\"" voice))
      (lv-lilypond-template-test--contains
       text (format "\\%s" voice)))

    ;; Two upper voices and two lower voices.
    (should (= 2
               (lv-lilypond-template-test--count
                text "\\voiceOne")))
    (should (= 2
               (lv-lilypond-template-test--count
                text "\\voiceTwo")))

    ;; One sung verse, attached to the soprano.
    (lv-lilypond-template-test--contains
     text "sopranoLyrics = \\lyricmode")
    (lv-lilypond-template-test--contains
     text "\\set stanza = \"1.\"")
    (lv-lilypond-template-test--contains
     text "alignBelowContext = \"upper\"")
    (lv-lilypond-template-test--contains
     text "\\lyricsto \"sopranoVoice\"")
    (lv-lilypond-template-test--contains
     text "\\sopranoLyrics")

    ;; No separate alto, tenor, or bass lyrics.
    (dolist (voice '("alto" "tenor" "bass"))
      (should-not
       (string-search
        (format "%sLyrics = \\lyricmode" voice)
        text)))

    ;; Additional verses as plain text below the score.
    (lv-lilypond-template-test--contains
     text "\\markup {")
    (lv-lilypond-template-test--contains
     text "\\fill-line {")
    (lv-lilypond-template-test--contains
     text "\\column {")
    (lv-lilypond-template-test--contains
     text "\\bold \"2.\"")
    (lv-lilypond-template-test--contains
     text "\\bold \"3.\"")

    ;; Example placeholders for additional verses.
    (dolist (placeholder
             '("Second verse, first line"
               "Second verse, second line"
               "Third verse, first line"
               "Third verse, second line"))
      (should
       (member (list 'p placeholder) form)))))

(ert-deftest lv-lilypond-template-test-hymn-metered ()
  "Check metered hymn fragment with regular bar lines."
  (let* ((form (lv-lilypond-template-test--read
                "hymn.eld" 'ly-hymn-metered))
         (text (lv-lilypond-template-test--text form)))
    (dolist (pattern
             '("includes/fragment-layout.ily"
               "\\time "
               "hymnMusic = \\relative"
               "hymnlyrics = \\lyricmode"
               "\\new Voice = \"hymnVoice\""
               "\\lyricsto \"hymnVoice\""
               "\\bar \"|.\""))
      (lv-lilypond-template-test--contains text pattern))
    (should-not (string-search "\\freeRhythmStart" text))
    (should-not (string-search "\\cadenzaOn" text))
    (should (member '(p "c4 d e f |") form))
    (should (member '(p "La la la la la la la la") form))))

(provide 'lv-lilypond-template-tests)

;;; lv-lilypond-template-tests.el ends here
