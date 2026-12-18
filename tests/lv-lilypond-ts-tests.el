;;; lv-lilypond-ts-tests.el --- ERT tests for LilyPond TS -*- lexical-binding: t; -*-

;;; Commentary:
;; Integration tests for the LilyPond Tree-sitter major mode.
;; Requires the installed LilyPond Tree-sitter grammar.

;;; Code:

(require 'ert)
(require 'treesit)
(require 'lv-lilypond-ts)

(ert-deftest lv-lilypond-ts-test-parser ()
  "Check that the LilyPond parser recognizes a complete buffer."
  (should (treesit-language-available-p 'lilypond))
  (with-temp-buffer
    (insert "\\relative c' { g2 fis4 }\n")
    (lv-lilypond-ts-mode)
    (let ((root (treesit-buffer-root-node 'lilypond)))
      (should root)
      (should (equal (treesit-node-type root) "lilypond_program"))
      (should (= (treesit-node-start root) (point-min)))
      (should (= (treesit-node-end root) (point-max)))
      (should-not (treesit-node-check root 'has-error)))))

(ert-deftest lv-lilypond-ts-test-notes ()
  "Recognize Dutch note names but not ordinary variable names."
  (with-temp-buffer
    (insert "melodie = \\relative c' { g4 fis4 gis4 }\n")
    (lv-lilypond-ts-mode)
    (dolist (name '("g4" "fis4" "gis4"))
      (goto-char (point-min))
      (should (search-forward name nil t))
      (goto-char (match-beginning 0))
      (should (lv-lilypond-ts--note-p
               (treesit-node-at (point) 'lilypond))))
    (goto-char (point-min))
    (should (looking-at "melodie"))
    (should-not (lv-lilypond-ts--note-p
                 (treesit-node-at (point) 'lilypond)))))

(ert-deftest lv-lilypond-ts-test-indentation ()
  "Indent nested score blocks using Tree-sitter rules."
  (with-temp-buffer
    (insert "\\score {\n\\relative c' {\nc4 d e f\n}\n}\n")
    (lv-lilypond-ts-mode)
    (indent-region (point-min) (point-max))
    (should
     (equal (buffer-string)
            "\\score {\n  \\relative c' {\n    c4 d e f\n  }\n}\n"))))

(ert-deftest lv-lilypond-ts-test-major-mode ()
  "Activate the LilyPond major mode and its indentation engine."
  (with-temp-buffer
    (lv-lilypond-ts-mode)
    (should (eq major-mode 'lv-lilypond-ts-mode))
    (should (eq indent-line-function #'treesit-indent))
    (should (treesit-parser-list nil 'lilypond))))

(provide 'lv-lilypond-ts-tests)

;;; lv-lilypond-ts-tests.el ends here
