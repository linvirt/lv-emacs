;;; lv-lilypond-doc-tests.el --- Tests for LilyPond docs -*- lexical-binding: t; -*-

;;; Commentary:
;; ERT tests for lv-lilypond-doc.

;;; Code:

(require 'ert)
(require 'lv-lilypond-doc)

(ert-deftest lv-lilypond-doc-test-commands ()
  "Test that the Info index provides LilyPond commands."
  (let ((commands (lv-lilypond-doc-commands)))
    (should (listp commands))
    (should (member "\\relative" commands))
    (should (member "\\score" commands))))

(ert-deftest lv-lilypond-doc-test-lookup ()
  "Test that documentation locations can be found."
  (let ((locations (lv-lilypond-doc-lookup "\\relative")))
    (should locations)
    (should
     (member "Relative octave entry"
             (mapcar (lambda (location)
                       (plist-get location :node))
                     locations)))))

(ert-deftest lv-lilypond-doc-test-description ()
  "Test that Eldoc retrieves a function description."
  (let ((description
         (lv-lilypond-doc--eldoc-description "\\relative")))
    (should (stringp description))
    (should (string-match-p "relative" description))
    (should (string-match-p "pitch" (downcase description)))))

;;; Grob-property Eldoc tests

(ert-deftest lv-lilypond-doc-test-grob-property-eldoc ()
  "Test Eldoc documentation for a LilyPond grob property."
  (with-temp-buffer
    (lv-lilypond-ts-mode)
    (insert "\\override Staff.TimeSignature.denominator-style")

    (let ((documentation nil)
          (result nil))

      (setq result
            (lv-lilypond-doc-eldoc
             (lambda (text &rest _)
               (setq documentation text))))

      (should result)
      (should (stringp documentation))
      (should (string-match-p
               "TimeSignature.denominator-style"
               documentation))
      (should (string-match-p
               "Type: symbol"
               documentation))
      (should (string-match-p
               "Default:"
               documentation))
      (should (string-match-p
               "The style of denominators"
               documentation)))))


(ert-deftest lv-lilypond-doc-test-command-eldoc ()
  "Test that existing command Eldoc still works."
  (with-temp-buffer
    (lv-lilypond-ts-mode)
    (insert "\\relative")

    (let ((documentation nil)
          (result nil))

      (setq result
            (lv-lilypond-doc-eldoc
             (lambda (text &rest _)
               (setq documentation text))))

      (should result)
      (should (stringp documentation))
      (should (string-match-p
               "relative"
               (downcase documentation))))))


(ert-deftest lv-lilypond-doc-test-unknown-property ()
  "Test that unknown grob properties do not produce Eldoc."
  (with-temp-buffer
    (lv-lilypond-ts-mode)
    (insert "\\override Staff.TimeSignature.nonexistent-property")

    (let ((documentation nil)
          (result
           (lv-lilypond-doc-eldoc
            (lambda (text &rest _)
              (setq documentation text)))))

      (should-not result)
      (should-not documentation))))

(ert-deftest lv-lilypond-doc-test-eldoc-inside-property ()
  "Test Eldoc when point is inside a grob property name."
  (with-temp-buffer
    (lv-lilypond-ts-mode)
    (insert "\\override Staff.TimeSignature.denominator-style")

    (goto-char (point-min))
    (search-forward "denominator")
    (backward-char 3)

    (let ((documentation nil)
          (original-point (point)))

      (should
       (lv-lilypond-doc-eldoc
        (lambda (text &rest _)
          (setq documentation text))))

      (should (= (point) original-point))
      (should (stringp documentation))
      (should (string-match-p
               "TimeSignature.denominator-style"
               documentation))
      (should (string-match-p
               "Type: symbol"
               documentation)))))

(ert-deftest lv-lilypond-doc-test-eldoc-after-assignment ()
  "Test Eldoc after a grob property assignment."
  (with-temp-buffer
    (lv-lilypond-ts-mode)
    (insert
     "\\override Staff.TimeSignature.denominator-style = #'note")

    (goto-char (point-max))

    (let ((documentation nil)
          (original-point (point)))

      (should
       (lv-lilypond-doc-eldoc
        (lambda (text &rest _)
          (setq documentation text))))

      (should (= (point) original-point))
      (should (stringp documentation))
      (should (string-match-p
               "TimeSignature.denominator-style"
               documentation))
      (should (string-match-p
               "The style of denominators"
               documentation)))))

(ert-deftest lv-lilypond-doc-test-eldoc-revert ()
  "Test Eldoc for a reverted grob property."
  (with-temp-buffer
    (lv-lilypond-ts-mode)
    (insert
     "\\revert Staff.TimeSignature.denominator-style")

    (let ((documentation nil)
          (original-point (point)))

      (should
       (lv-lilypond-doc-eldoc
        (lambda (text &rest _)
          (setq documentation text))))

      (should (= (point) original-point))
      (should (stringp documentation))
      (should (string-match-p
               "TimeSignature.denominator-style"
               documentation))
      (should (string-match-p
               "Type: symbol"
               documentation)))))

(ert-deftest lv-lilypond-doc-test-subproperty-eldoc ()
  "Test Eldoc documentation for a nested grob property."
  (with-temp-buffer
    (lv-lilypond-ts-mode)
    (insert "\\override Stem.details.beamed-lengths")

    (let ((documentation nil)
          (original-point (point)))

      (should
       (lv-lilypond-doc-eldoc
        (lambda (text &rest _)
          (setq documentation text))))

      (should (= (point) original-point))
      (should (stringp documentation))
      (should
       (string-match-p
        "Stem.details.beamed-lengths"
        documentation))
      (should
       (string-match-p
        "List of stem lengths given beam multiplicity"
        documentation)))))

(provide 'lv-lilypond-doc-tests)

;;; lv-lilypond-doc-tests.el ends here
