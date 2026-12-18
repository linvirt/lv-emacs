;;; lv-lilypond-context-tests.el --- LilyPond context tests -*- lexical-binding: t; -*-

;;; Commentary:
;; ERT tests for LilyPond grob and property context detection.

;;; Code:

(require 'ert)
(require 'lv-lilypond-context)

(defun lv-lilypond-context-test--scheme-boundaries
    (input grob property)
  "Test Scheme value boundaries in INPUT for GROB and PROPERTY."
  (with-temp-buffer
    (lv-lilypond-ts-mode)
    (insert input)

    (let* ((root (treesit-buffer-root-node 'lilypond))
           (scheme
            (cl-labels
                ((find-scheme (node)
                   (if (string=
                        (treesit-node-type node)
                        "embedded_scheme")
                       node
                     (cl-loop
                      for i below (treesit-node-child-count node)
                      thereis
                      (find-scheme
                       (treesit-node-child node i))))))
              (find-scheme root))))

      (should scheme)

      ;; 1. Inside the Scheme value.
      (goto-char
       (min (1- (treesit-node-end scheme))
            (1+ (treesit-node-start scheme))))

      (let ((context (lv-lilypond-context-property-at-point)))
        (should context)
        (should (equal (plist-get context :grob) grob))
        (should (equal (plist-get context :property) property)))

      ;; 2. Immediately after the Scheme value.
      (goto-char (treesit-node-end scheme))

      (let ((context (lv-lilypond-context-property-at-point)))
        (should context)
        (should (equal (plist-get context :grob) grob))
        (should (equal (plist-get context :property) property)))

      ;; 3. After the following music note.
      (goto-char (point-max))

      (should-not
       (lv-lilypond-context-property-at-point)))))


(defun lv-lilypond-context-test--parse (input)
  "Return completion context for LilyPond INPUT."
  (with-temp-buffer
    (insert input)
    (lv-lilypond-context-at-point)))


(ert-deftest lv-lilypond-context-test-grob ()
  "Recognize a grob without an explicit context."
  (let ((result
         (lv-lilypond-context-test--parse
          "\\override Tim")))

    (should (eq (plist-get result :kind) 'grob))
    (should (equal (plist-get result :command) "override"))
    (should-not (plist-get result :context))
    (should-not (plist-get result :grob))
    (should (equal (plist-get result :prefix) "Tim"))))


(ert-deftest lv-lilypond-context-test-context-grob ()
  "Recognize a grob with an explicit LilyPond context."
  (let ((result
         (lv-lilypond-context-test--parse
          "\\override Staff.Tim")))

    (should (eq (plist-get result :kind) 'grob))
    (should (equal (plist-get result :context) "Staff"))
    (should-not (plist-get result :grob))
    (should (equal (plist-get result :prefix) "Tim"))))


(ert-deftest lv-lilypond-context-test-context-property ()
  "Recognize a grob property with an explicit context."
  (let ((result
         (lv-lilypond-context-test--parse
          "\\override Staff.TimeSignature.den")))

    (should (eq (plist-get result :kind) 'grob-property))
    (should (equal (plist-get result :context) "Staff"))
    (should (equal (plist-get result :grob) "TimeSignature"))
    (should (equal (plist-get result :prefix) "den"))))


(ert-deftest lv-lilypond-context-test-unsupported-command ()
  "Do not recognize unsupported LilyPond commands."
  (should-not
   (lv-lilypond-context-test--parse
    "\\set Staff."))

  (should-not
   (lv-lilypond-context-test--parse
    "\\relative c'")))


(ert-deftest lv-lilypond-context-test-boundaries ()
  "Preserve point and return correct completion boundaries."
  (with-temp-buffer
    (insert "\\override Staff.TimeSignature.den")

    (let* ((original-point (point))
           (result (lv-lilypond-context-at-point))
           (start (plist-get result :start))
           (end (plist-get result :end)))

      (should result)
      (should (= (point) original-point))
      (should (= end original-point))
      (should (< start end))

      (should
       (equal
        (buffer-substring-no-properties start end)
        "den")))))

(ert-deftest lv-lilypond-context-test-property ()
  "Recognize a grob property without an explicit context."
  (let ((result
         (lv-lilypond-context-test--parse
          "\\override TimeSignature.den")))

    (should (eq (plist-get result :kind) 'grob-property))
    (should-not (plist-get result :context))
    (should (equal (plist-get result :grob) "TimeSignature"))
    (should (equal (plist-get result :prefix) "den"))))


(ert-deftest lv-lilypond-context-test-revert ()
  "Recognize grob properties following the revert command."
  (let ((result
         (lv-lilypond-context-test--parse
          "\\revert Staff.TimeSignature.den")))

    (should (eq (plist-get result :kind) 'grob-property))
    (should (equal (plist-get result :command) "revert"))
    (should (equal (plist-get result :context) "Staff"))
    (should (equal (plist-get result :grob) "TimeSignature"))
    (should (equal (plist-get result :prefix) "den"))))

(ert-deftest lv-lilypond-context-test-dynamic-context ()
  "Recognize a context discovered dynamically from GNU Info."
  (let ((result
         (lv-lilypond-context-test--parse
          "\\override ChoirStaff.Tim")))

    (should (member "ChoirStaff"
                    (lv-lilypond-internals-contexts)))

    (should (eq (plist-get result :kind) 'grob))
    (should (equal (plist-get result :command) "override"))
    (should (equal (plist-get result :context) "ChoirStaff"))
    (should-not (plist-get result :grob))
    (should (equal (plist-get result :prefix) "Tim"))))

(ert-deftest lv-lilypond-context-test-property-boundary ()
  "Do not extend property context into following music."
  (with-temp-buffer
    (lv-lilypond-ts-mode)
    (insert
     "\\override Staff.TimeSignature.denominator-style = #'note c4 d4 e4")

    (goto-char (point-max))

    (should-not
     (lv-lilypond-context-property-at-point))))

(ert-deftest lv-lilypond-context-test-multiple-overrides ()
  "Recognize separate overrides on the same line."
  (with-temp-buffer
    (lv-lilypond-ts-mode)
    (insert
     "\\override Staff.TimeSignature.denominator-style = #'note \\override Staff.Clef.color = #red")

    ;; Check the first override.
    (goto-char (point-min))
    (search-forward "denominator")
    (backward-char 3)

    (let ((context (lv-lilypond-context-property-at-point)))
      (should (equal (plist-get context :command) "override"))
      (should (equal (plist-get context :context) "Staff"))
      (should (equal (plist-get context :grob) "TimeSignature"))
      (should (equal (plist-get context :property)
                     "denominator-style")))

    ;; Check the second override.
    (goto-char (point-max))

    (let ((context (lv-lilypond-context-property-at-point)))
      (should (equal (plist-get context :command) "override"))
      (should (equal (plist-get context :context) "Staff"))
      (should (equal (plist-get context :grob) "Clef"))
      (should (equal (plist-get context :property) "color")))))

(ert-deftest lv-lilypond-context-test-scheme-list ()
  "Test property context boundaries for a Scheme list."
  (lv-lilypond-context-test--scheme-boundaries
   "\\override Stem.details.beamed-lengths = #'(4 4 3) c4"
   "Stem"
   "details.beamed-lengths"))

(ert-deftest lv-lilypond-context-test-scheme-nested-list ()
  "Test property context boundaries for a nested Scheme list."
  (lv-lilypond-context-test--scheme-boundaries
   "\\override StaffGrouper.staff-staff-spacing = #'((basic-distance . 7) (padding . 0)) c4"
   "StaffGrouper"
   "staff-staff-spacing"))

(ert-deftest lv-lilypond-context-test-scheme-call ()
  "Test property context boundaries for a Scheme function call."
  (lv-lilypond-context-test--scheme-boundaries
   "\\override NoteHead.color = #(rgb-color 1 0 0) c4"
   "NoteHead"
   "color"))

(provide 'lv-lilypond-context-tests)

;;; lv-lilypond-context-tests.el ends here
