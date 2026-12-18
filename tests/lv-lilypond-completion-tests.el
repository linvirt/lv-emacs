;;; lv-lilypond-completion-tests.el --- Completion tests -*- lexical-binding: t; -*-

;;; Commentary:
;; ERT tests for LilyPond completion-at-point.

;;; Code:

(require 'ert)
(require 'lv-lilypond-ts)
(require 'lv-lilypond-doc)
(require 'lv-lilypond-completion)

(ert-deftest lv-lilypond-completion-test-capf ()
  "Test that a LilyPond command produces CAPF data."
  (with-temp-buffer
    (lv-lilypond-ts-mode)
    (insert "\\rel")
    (goto-char (point-max))

    (let ((capf (lv-lilypond-completion-at-point)))
      (should capf)
      (should (= (nth 0 capf) 1))
      (should (= (nth 1 capf) 5)))))

(ert-deftest lv-lilypond-completion-test-candidates ()
  "Test that completion includes the relative command."
  (with-temp-buffer
    (lv-lilypond-ts-mode)
    (insert "\\rel")
    (goto-char (point-max))

    (let* ((capf (lv-lilypond-completion-at-point))
           (table (nth 2 capf))
           (candidates (all-completions "\\rel" table)))

      (should (member "\\relative" candidates)))))

(ert-deftest lv-lilypond-completion-test-comment ()
  "Test that completion is disabled inside comments."
  (with-temp-buffer
    (lv-lilypond-ts-mode)
    (insert "% \\rel")
    (goto-char (point-max))

    (should-not
     (lv-lilypond-completion-at-point))))

(ert-deftest lv-lilypond-completion-test-command-integration ()
  "Test that command completion still works."
  (with-temp-buffer
    (lv-lilypond-ts-mode)
    (insert "\\rel")
    (let* ((capf (lv-lilypond-completion-at-point))
           (table (nth 2 capf)))
      (should capf)
      (should (member "\\relative"
                      (all-completions "\\rel" table))))))


(ert-deftest lv-lilypond-completion-test-grob-integration ()
  "Test completion of LilyPond grob names."
  (with-temp-buffer
    (lv-lilypond-ts-mode)
    (insert "\\override Tim")
    (let* ((capf (lv-lilypond-completion-at-point))
           (table (nth 2 capf)))
      (should capf)
      (should (member "TimeSignature"
                      (all-completions "Tim" table))))))


(ert-deftest lv-lilypond-completion-test-property-integration ()
  "Test completion of LilyPond grob properties."
  (with-temp-buffer
    (lv-lilypond-ts-mode)
    (insert "\\override Staff.TimeSignature.den")
    (let* ((capf (lv-lilypond-completion-at-point))
           (table (nth 2 capf)))
      (should capf)
      (should (member "denominator-style"
                      (all-completions "den" table))))))

(ert-deftest lv-lilypond-completion-test-subproperty ()
  "Test completion of nested LilyPond grob properties."
  (with-temp-buffer
    (lv-lilypond-ts-mode)
    (insert "\\override Stem.details.bea")

    (let* ((original-point (point))
           (capf (lv-lilypond-completion-at-point))
           (start (nth 0 capf))
           (end (nth 1 capf))
           (table (nth 2 capf))
           (candidates (all-completions "bea" table)))

      (should capf)
      (should (= (point) original-point))
      (should (equal
               (buffer-substring-no-properties start end)
               "bea"))
      (should (member "beamed-lengths" candidates))
      (should (member "beamed-minimum-free-lengths" candidates))
      (should (member "beamed-extreme-minimum-free-lengths"
                      candidates)))))

(provide 'lv-lilypond-completion-tests)

;;; lv-lilypond-completion-tests.el ends here
