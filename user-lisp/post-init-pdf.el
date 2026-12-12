;;; post-init-pdf.el --- PDF viewing and annotations -*- lexical-binding: t; -*-
;;;
;;; LV-Emacs --- PDF Viewing & Annotation Configuration
;;;
;;; Commentary:
;; Configuration for reading PDFs with `pdf-tools' (with `doc-view' as a
;; built-in fallback) and vim-like navigation/annotation keybindings.

;;; Code:

;; --- Built-in Document Viewer Fallback ---
(use-package doc-view
  :ensure nil
  :defer t
  :custom
  ;; High DPI resolution for crisp rendering when falling back to doc-view
  (doc-view-resolution 400))

;; --- PDF Tools ---
(use-package pdf-tools
  :ensure t
  :magic ("%PDF" . pdf-view-mode)
  :custom
  (pdf-view-display-size 'fit-page)
  (pdf-view-use-scaling t)
  (pdf-view-use-imagemagick nil)
  :config
  ;; Initialize pdf-tools (compiles/loads epdfinfo if needed without prompting)
  (pdf-tools-install :no-query)
  :bind
  (:map pdf-view-mode-map
        ;; Page navigation & scrolling
        ("<s-spc>" . pdf-view-scroll-down-or-next-page)
        ("g"       . pdf-view-first-page)
        ("G"       . pdf-view-last-page)
        ("l"       . image-forward-hscroll)
        ("h"       . image-backward-hscroll)
        ("j"       . pdf-view-next-page)
        ("k"       . pdf-view-previous-page)
        ("e"       . pdf-view-goto-page)
        ("u"       . pdf-view-revert-buffer)
        ;; Annotations
        ("al"      . pdf-annot-list-annotations)
        ("ad"      . pdf-annot-delete)
        ("aa"      . pdf-annot-attachment-dired)
        ("am"      . pdf-annot-add-markup-annotation)
        ("at"      . pdf-annot-add-text-annotation)
        ;; Text extraction, info, search & cropping
        ("y"       . pdf-view-kill-ring-save)
        ("i"       . pdf-misc-display-metadata)
        ("s"       . pdf-occur)
        ("b"       . pdf-view-set-slice-from-bounding-box)
        ("r"       . pdf-view-reset-slice)))

(provide 'post-init-pdf)
;;; post-init-pdf.el ends here
