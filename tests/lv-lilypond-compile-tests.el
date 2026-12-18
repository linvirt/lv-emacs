;;; lv-lilypond-compile-tests.el --- Tests for LilyPond compilation -*- lexical-binding: t; -*-

;;; Commentary:
;; ERT tests for LilyPond command generation and compilation startup.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'lv-lilypond-compile)

(ert-deftest lv-lilypond-compile-test-command ()
  "Test basic LilyPond command generation."
  (let ((lv-lilypond-compile-program "lilypond")
        (lv-lilypond-compile-options nil))
    (should
     (equal
      (lv-lilypond-compile--command "/tmp/score.ly")
      "lilypond score.ly"))))

(ert-deftest lv-lilypond-compile-test-shell-quoting ()
  "Test shell quoting of file names and compiler options."
  (let ((lv-lilypond-compile-program "lilypond")
        (lv-lilypond-compile-options
         '("--pdf" "--output=My Scores")))
    (should
     (equal
      (lv-lilypond-compile--command
       "/tmp/My Score.ly")
      (mapconcat
       #'shell-quote-argument
       '("lilypond"
         "--pdf"
         "--output=My Scores"
         "My Score.ly")
       " ")))))

(ert-deftest lv-lilypond-compile-test-start ()
  "Test compilation command, directory, and buffer name."
  (let ((file (expand-file-name "score.ly" temporary-file-directory))
        (captured-command nil)
        (captured-directory nil)
        (captured-mode nil)
        (captured-buffer-name nil)
        (saved nil)
        (lv-lilypond-compile-program "lilypond")
        (lv-lilypond-compile-options nil))
    (with-temp-buffer
      (setq buffer-file-name file)

      (cl-letf (((symbol-function 'executable-find)
                 (lambda (_program) "/usr/bin/lilypond"))
                ((symbol-function 'save-buffer)
                 (lambda (&rest _) (setq saved t)))
                ((symbol-function 'compilation-start)
                 (lambda (cmd compilation-mode name-function &rest _)
                   (setq captured-command cmd)
                   (setq captured-directory default-directory)
                   (setq captured-mode compilation-mode)
                   (setq captured-buffer-name
                         (funcall name-function "unused"))
                   (current-buffer))))

        (lv-lilypond-compile))

      (should saved)
      (should (equal captured-command "lilypond score.ly"))
      (should
       (equal captured-directory
              (file-name-as-directory
               (file-name-directory file))))
      (should (eq captured-mode 'compilation-mode))
      (should
       (equal captured-buffer-name
              "*LilyPond Compilation*")))))

(provide 'lv-lilypond-compile-tests)

;;; lv-lilypond-compile-tests.el ends here
