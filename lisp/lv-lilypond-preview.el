;;; lv-lilypond-preview.el --- Preview LilyPond PDFs -*- lexical-binding: t; -*-

;;; Commentary:
;; Preview LilyPond-generated PDF scores using Emacs DocView.

;;; Code:

(require 'doc-view)
(require 'subr-x)

(defgroup lv-lilypond-preview nil
  "Preview LilyPond-generated PDF scores."
  :group 'lv-lilypond
  :prefix "lv-lilypond-preview-")

;;;###autoload
(defun lv-lilypond-preview ()
  "Preview the PDF generated from the current LilyPond file."
  (interactive)
  (unless buffer-file-name
    (user-error "Current buffer is not visiting a file"))

  (let ((pdf (concat (file-name-sans-extension buffer-file-name)
                     ".pdf")))
    (unless (file-exists-p pdf)
      (user-error "LilyPond PDF not found: %s" pdf))

    (let ((buffer (find-file-noselect pdf)))
      (with-current-buffer buffer
        (unless (derived-mode-p 'doc-view-mode)
          (doc-view-mode)))
      (pop-to-buffer buffer))))

(provide 'lv-lilypond-preview)

;;; lv-lilypond-preview.el ends here
