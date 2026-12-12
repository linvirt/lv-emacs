;;; post-init-complete.el --- Completion frameworks -*- lexical-binding: t; -*-
;;;
;;; LV-Emacs --- Completion, Help, Diagnostics & Templates
;;;
;;; Commentary:
;; Configuration for completion UI, CAPFs, Eglot, Flymake, Eldoc, Helpful,
;; and Tempel snippets.

;;; Code:

;; --- Better Help Buffers ---
(use-package helpful
  :ensure t
  :bind (([remap describe-function] . helpful-callable)
         ([remap describe-variable] . helpful-variable)
         ([remap describe-key]      . helpful-key)
         ([remap describe-command]  . helpful-command)
         ("C-c C-d"                 . helpful-at-point)))

;; --- Inline Completion Preview ---
(use-package completion-preview
  :ensure nil
  :hook ((prog-mode text-mode comint-mode) . completion-preview-mode)
  :bind (:map completion-preview-active-mode-map
              ("TAB" . completion-preview-complete)
              ("M-n" . completion-preview-next-candidate)
              ("M-p" . completion-preview-prev-candidate)
              ("C-e" . completion-preview-insert)
              ("M-i" . completion-preview-insert-word))
  :custom
  (completion-preview-minimum-symbol-length 2)
  (completion-preview-idle-delay 0.1)
  (completion-preview-exact-match-only nil))

;; --- Minibuffer & Built-in Completion ---
(use-package minibuffer
  :ensure nil
  :custom
  (tab-always-indent 'complete)
  (completion-auto-help 'always)
  (completion-auto-select 'second-tab)
  (completions-max-height 12)
  (completions-format 'one-column)
  (completions-detailed t)
  (completions-sort 'historical)
  :init
  (defun my/setup-builtin-capfs ()
    "Add filename and dabbrev completion to `completion-at-point-functions'."
    (add-hook 'completion-at-point-functions #'comint-filename-completion nil t)
    (add-hook 'completion-at-point-functions #'dabbrev-capf nil t))
  :hook ((prog-mode text-mode) . my/setup-builtin-capfs)
  :config
  ;; Display *Completions* neatly in a fitted bottom window without stealing focus
  (add-to-list 'display-buffer-alist
               '("\\*Completions\\*"
                 (display-buffer-reuse-window display-buffer-at-bottom)
                 (window-height . fit-window-to-buffer)
                 (window-parameters . ((no-other-window . t))))))

(use-package dabbrev
  :ensure nil
  :custom
  (dabbrev-case-fold-search t)
  (dabbrev-upcase-means-case-search t)
  (dabbrev-ignored-buffer-regexps '("\\.\\(?:pdf\\|jpe?g\\|png\\)\\'")))

;; --- LSP (Eglot) + Dabbrev CAPF Integration ---
(declare-function flymake-eldoc-function "flymake" (&rest _args))
(declare-function dabbrev-capf "dabbrev" ())

(defun my/eglot-with-dabbrev-capf ()
  "Combine Eglot and `dabbrev-capf' completion candidates into one table."
  (let ((eglot-data (when (fboundp 'eglot-completion-at-point)
                      (eglot-completion-at-point)))
        (dabbrev-data (when (fboundp 'dabbrev-capf)
                        (dabbrev-capf))))
    (cond
     ((and (consp eglot-data) (consp dabbrev-data))
      (let* ((beg (min (nth 0 eglot-data) (nth 0 dabbrev-data)))
             (end (max (nth 1 eglot-data) (nth 1 dabbrev-data)))
             (merged-table (completion-table-merge (nth 2 eglot-data)
                                                   (nth 2 dabbrev-data)))
             (props (plist-put (copy-sequence (nthcdr 3 eglot-data))
                               :exclusive 'no)))
        `(,beg ,end ,merged-table ,@props)))
     ((consp eglot-data)
      (let ((props (plist-put (copy-sequence (nthcdr 3 eglot-data))
                              :exclusive 'no)))
        `(,(nth 0 eglot-data) ,(nth 1 eglot-data) ,(nth 2 eglot-data) ,@props)))
     ((consp dabbrev-data)
      dabbrev-data))))

(defun my/eglot-merged-capf-setup ()
  "Configure buffer-local CAPFs combining Eglot, dabbrev, filenames, and Tempel."
  (setq-local completion-at-point-functions
              (delq nil
                    (list #'my/eglot-with-dabbrev-capf
                          (when (fboundp 'tempel-expand) #'tempel-expand)
                          #'comint-filename-completion))))

(use-package eglot
  :ensure nil
  :hook (eglot-managed-mode . my/eglot-merged-capf-setup)
  :custom
  (eglot-stay-out-of '(completion-styles)))

;; --- Diagnostics & Documentation (Flymake + Eldoc) ---
(use-package flymake
  :ensure nil
  :hook (flymake-mode . my/flymake-eldoc-setup)
  :custom
  (flymake-no-changes-timeout 0.5)
  :init
  (defun my/flymake-eldoc-setup ()
    "Register `flymake-eldoc-function' as an Eldoc documentation source."
    (add-hook 'eldoc-documentation-functions #'flymake-eldoc-function nil t)))

(use-package eldoc
  :ensure nil
  :bind ("C-h ." . my/toggle-eldoc-window)
  :custom
  (eldoc-documentation-strategy 'eldoc-documentation-compose)
  (eldoc-echo-area-use-multiline-p t)
  (eldoc-echo-area-prefer-doc-buffer t)
  (eldoc-idle-delay 0.2)
  :init
  (defun my/toggle-eldoc-window ()
    "Toggle the *eldoc* side window without losing focus in the current window."
    (interactive)
    (let* ((buf (or (get-buffer "*eldoc*")
                    (save-window-excursion
                      (call-interactively #'eldoc-doc-buffer)
                      (get-buffer "*eldoc*"))))
           (win (and buf (get-buffer-window buf t))))
      (if win
          (delete-window win)
        (when buf
          ;; Refresh documentation for the symbol at point before displaying
          (eldoc-print-current-symbol-info)
          (save-selected-window
            (display-buffer buf))))))
  :config
  (add-to-list 'display-buffer-alist
               '("\\*eldoc\\*"
                 (display-buffer-in-side-window)
                 (side . right)
                 (slot . 0)
                 (window-width . 0.30)
                 (dedicated . t)
                 (window-parameters . ((no-other-window . t)
                                       (no-delete-other-windows . t))))))

;; --- Snippets & Templates (Tempel) ---
(defun lv-emacs--tempel-setup-capf ()
  "Prepend `tempel-expand' to buffer-local `completion-at-point-functions'."
  (setq-local completion-at-point-functions
              (cons #'tempel-expand
                    completion-at-point-functions)))

(use-package tempel
  :ensure t
  :bind (("M-+" . tempel-complete)
         ("M-*" . tempel-insert)
         :map tempel-map
         ("TAB" . tempel-next)
         ("<backtab>" . tempel-previous))
  :hook ((conf-mode prog-mode text-mode) . lv-emacs--tempel-setup-capf)
  :custom
  ;; Default template directory is ~/.emacs.d/templates
  (tempel-path (expand-file-name "templates" user-emacs-directory)))

(use-package tempel-collection
  :ensure t
  :after tempel)

(provide 'post-init-complete)
;;; post-init-complete.el ends here
