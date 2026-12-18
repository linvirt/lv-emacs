;;; lv-lilypond-compile.el --- Compile LilyPond files -*- lexical-binding: t; -*-

;;; Commentary:
;; Compile LilyPond files using Emacs compilation-mode.

;;; Code:

(require 'compile)
(require 'subr-x)

(defgroup lv-lilypond-compile nil
  "Compile LilyPond files from Emacs."
  :group 'lv-lilypond
  :prefix "lv-lilypond-compile-")

(defcustom lv-lilypond-compile-program "lilypond"
  "Executable used to compile LilyPond files."
  :type 'string
  :group 'lv-lilypond-compile)

(defcustom lv-lilypond-compile-options '()
  "Additional command-line options passed to LilyPond."
  :type '(repeat string)
  :group 'lv-lilypond-compile)

(defun lv-lilypond-compile--command (file)
  "Build the LilyPond compilation command for FILE."
  (mapconcat
   #'shell-quote-argument
   (append
    (list lv-lilypond-compile-program)
    lv-lilypond-compile-options
    (list (file-name-nondirectory file)))
   " "))

;;;###autoload
(defun lv-lilypond-compile ()
  "Compile the current LilyPond file."
  (interactive)
  (unless buffer-file-name
    (user-error "Current buffer is not visiting a file"))
  (unless (executable-find lv-lilypond-compile-program)
    (user-error "LilyPond executable not found: %s"
                lv-lilypond-compile-program))

  (save-buffer)

  (let* ((file buffer-file-name)
         (default-directory (file-name-directory file))
         (command (lv-lilypond-compile--command file)))
    (compilation-start
     command
     'compilation-mode
     (lambda (_) "*LilyPond Compilation*"))))

(provide 'lv-lilypond-compile)

;;; lv-lilypond-compile.el ends here
